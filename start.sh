#!/usr/bin/env bash
# Start Saru from the USB stick: launch the local model server, then the assistant.
# Usage:  bash /path/to/usb/saru/start.sh ["optional problem description"]
# Env overrides: SARU_MODEL=/path/model.gguf  SARU_PORT=8080  SARU_CTX=8192  SARU_THREADS=N
set -euo pipefail

USB_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PORT="${SARU_PORT:-8080}"
CTX="${SARU_CTX:-8192}"
API="http://127.0.0.1:${PORT}/v1/chat/completions"

die() { echo "error: $*" >&2; exit 1; }

command -v python3 >/dev/null || die "python3 is required (it ships with almost every Linux distro)."
[[ -f "$USB_DIR/bin/saru-engine" ]] || die "missing $USB_DIR/bin/saru-engine. This stick is incomplete: ask for it to be rebuilt."

# Pick a model: SARU_MODEL if set, else the largest model that fits in RAM.
MODEL="${SARU_MODEL:-}"
if [[ -z "$MODEL" ]]; then
  mem_kb=$(awk '/MemAvailable/ {print $2}' /proc/meminfo)
  # Leave ~1.5 GB headroom for the context and the system.
  budget=$(( mem_kb * 1024 - 1610612736 ))
  best=""; best_size=0
  for f in "$USB_DIR"/models/*.gguf; do
    [[ -e "$f" ]] || continue
    size=$(stat -c %s "$f")
    if (( size < budget && size > best_size )); then best="$f"; best_size=$size; fi
  done
  if [[ -z "$best" ]]; then
    # Nothing fits comfortably: fall back to the smallest model and hope for swap.
    best=$(ls -1rS "$USB_DIR"/models/*.gguf 2>/dev/null | head -n 1 || true)
    [[ -n "$best" ]] && echo "warning: low free RAM; using the smallest model, it may be slow." >&2
  fi
  MODEL="$best"
fi
[[ -n "$MODEL" && -f "$MODEL" ]] || die "no .gguf model found in $USB_DIR/models"

health() {
  python3 - "$PORT" <<'PY'
import sys, urllib.request
try:
    urllib.request.urlopen("http://127.0.0.1:%s/health" % sys.argv[1], timeout=2)
except Exception:
    sys.exit(1)
PY
}

SERVER_PID=""
cleanup() {
  if [[ -n "$SERVER_PID" ]]; then kill "$SERVER_PID" 2>/dev/null || true; fi
  if [[ -n "${RUN_DIR:-}" ]]; then rm -rf "$RUN_DIR"; fi
}
trap cleanup EXIT

if health; then
  echo "Model server already running on port $PORT, reusing it."
else
  # USB sticks are often mounted noexec, so copy the binary somewhere executable.
  RUNNER=()
  for base in "${XDG_RUNTIME_DIR:-}" /tmp /dev/shm "$HOME/.cache"; do
    [[ -n "$base" && -d "$base" && -w "$base" ]] || continue
    RUN_DIR=$(mktemp -d "$base/saru.XXXXXX")
    cp "$USB_DIR/bin/saru-engine" "$RUN_DIR/saru-engine"
    chmod +x "$RUN_DIR/saru-engine"
    # saru-engine is also a valid Windows .exe. On WSL (and some systems with WINE)
    # a binfmt handler hands it to Windows, which can't see Linux paths.
    # Starting it through `sh` forces the native Linux route.
    if grep -qiE 'microsoft|wsl' /proc/version 2>/dev/null \
       || [[ -e /proc/sys/fs/binfmt_misc/WSLInterop || -e /proc/sys/fs/binfmt_misc/wine ]]; then
      if sh "$RUN_DIR/saru-engine" --version >/dev/null 2>&1; then
        RUNNER=(sh "$RUN_DIR/saru-engine"); break
      fi
    fi
    if "$RUN_DIR/saru-engine" --version >/dev/null 2>&1; then
      RUNNER=("$RUN_DIR/saru-engine"); break
    fi
    if sh "$RUN_DIR/saru-engine" --version >/dev/null 2>&1; then
      RUNNER=(sh "$RUN_DIR/saru-engine"); break
    fi
    rm -rf "$RUN_DIR"; RUN_DIR=""
  done
  (( ${#RUNNER[@]} )) || die "could not run saru-engine on this system. See guidance.md, 'Troubleshooting'."

  THREAD_ARGS=()
  [[ -n "${SARU_THREADS:-}" ]] && THREAD_ARGS=(-t "$SARU_THREADS")

  # Use the graphics card when there is one (5-10x faster replies). SARU_GPU=0 forces CPU.
  GPU_ARGS=(); GPU_NAME=""
  if [[ "${SARU_GPU:-auto}" != "0" ]]; then
    if command -v nvidia-smi >/dev/null 2>&1 && nvidia-smi -L >/dev/null 2>&1; then
      GPU_ARGS=(-ngl 999); GPU_NAME="NVIDIA graphics card"
    elif [[ -e /dev/kfd ]] && ls /sys/class/drm/card*/device/vendor 2>/dev/null \
         | xargs -r cat 2>/dev/null | grep -q 0x1002; then
      GPU_ARGS=(-ngl 999); GPU_NAME="AMD graphics card"
    fi
  fi

  mkdir -p "$USB_DIR/logs" 2>/dev/null || true
  SERVER_LOG="${RUN_DIR}/server.log"
  label=$(basename "$MODEL" .gguf); label=${label#saru-}

  start_engine() {  # $1 = "gpu" or "cpu"
    local extra=(--gpu disable)
    [[ "$1" == "gpu" ]] && extra=(--gpu auto "${GPU_ARGS[@]}")
    # --reasoning off: Saru wants direct answers, not long hidden "thinking".
    "${RUNNER[@]}" --server -m "$MODEL" --host 127.0.0.1 --port "$PORT" --reasoning off \
        -c "$CTX" ${THREAD_ARGS[@]+"${THREAD_ARGS[@]}"} "${extra[@]}" >"$SERVER_LOG" 2>&1 &
    SERVER_PID=$!
    for _ in $(seq 1 300); do
      if health; then return 0; fi
      kill -0 "$SERVER_PID" 2>/dev/null || return 1
      sleep 1
    done
    return 1
  }

  MODE=cpu
  (( ${#GPU_ARGS[@]} )) && MODE=gpu
  if [[ "$MODE" == gpu ]]; then
    echo "Starting Saru (${label} brain, trying the ${GPU_NAME})..."
  else
    echo "Starting Saru (${label} brain, this can take a minute from USB)..."
  fi
  if ! start_engine "$MODE"; then
    if [[ "$MODE" == gpu ]]; then
      kill "$SERVER_PID" 2>/dev/null || true; wait "$SERVER_PID" 2>/dev/null || true
      echo "The graphics card couldn't be used; starting Saru on the CPU instead..."
      MODE=cpu
      start_engine cpu || { tail -n 20 "$SERVER_LOG" >&2; die "Saru's engine could not start (log above)."; }
    else
      tail -n 20 "$SERVER_LOG" >&2
      die "Saru's engine could not start (log above)."
    fi
  fi
  if [[ "$MODE" == gpu ]]; then
    # The engine quietly falls back to the CPU when the card's driver libraries are
    # missing or too old, so check that layers really went to the GPU.
    if grep -qE 'offloaded [1-9][0-9]*/[0-9]+ layers to GPU' "$SERVER_LOG"; then
      echo "Using the ${GPU_NAME}: replies will be fast."
    else
      echo "Found an ${GPU_NAME}, but this system can't use it for Saru (driver libraries"
      echo "missing or too old), so Saru is running on the CPU. Replies will be slower."
    fi
  fi
fi

SARU_BRAIN="${label:-}" PYTHONDONTWRITEBYTECODE=1 python3 "$USB_DIR/saru.py" --api "$API" --log-dir "$USB_DIR/logs" \
  --backup-dir "$USB_DIR/backups" --report-dir "$USB_DIR/reports" "$@"
