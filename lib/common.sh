# shellcheck shell=bash disable=SC2034
# Shared settings and helpers for 1-download.sh, 2-format-stick.sh and 3-copy-saru.sh.
# Sourced, not run. Created by Wilson Sumanang.

LLAMAFILE_VERSION="0.10.6"
LLAMAFILE_URL="https://github.com/mozilla-ai/llamafile/releases/download/${LLAMAFILE_VERSION}/llamafile-${LLAMAFILE_VERSION}"
LLAMAFILE_SHA256="d579f61dcd3a306f518e6d90e599d77793ed5f09543023d09c96ad35fcfa63f0"
VENTOY_VERSION="1.1.18"
VENTOY_URL="https://github.com/ventoy/Ventoy/releases/download/v${VENTOY_VERSION}/ventoy-${VENTOY_VERSION}-linux.tar.gz"
VENTOY_SHA256="d86ff9de63d94c8b8f1f6b14d23c55af4b88e8207bf2893890892a6a97b1ad54"
UBUNTU_VERSION="26.04.1"
UBUNTU_ISO="ubuntu-${UBUNTU_VERSION}-desktop-amd64.iso"
UBUNTU_BASE="https://releases.ubuntu.com/26.04"
# Exact sizes of the pinned files, so a stick can be sized before anything is downloaded.
ENGINE_BYTES=368094430
SPARE_BYTES=300000000         # room left for Saru's logs, undo backups and reports
RESCUE_ISO_BYTES=7000000000   # Ubuntu live image plus the boot menu, rounded up

SRC="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
# Where 1-download.sh puts everything; all of it is in .gitignore.
ENGINE="$SRC/media/engine/saru-engine"
RESCUE_FILES="$SRC/media/os"
VENTOY_TAR="$RESCUE_FILES/ventoy-${VENTOY_VERSION}-linux.tar.gz"
OS="$(uname -s)"
DRY=0

TYPE_FILE="SARU-TYPE.txt"   # written on the stick; Saru puts the type in every log and report

die() { echo "error: $*" >&2; exit 1; }

set_type() {  # a|b -> TYPE, MODELS and each brain's URL and checksums, and its exact size on a stick
  # The A/B test: every stick is Saru A or Saru B, and its logs and reports say which.
  # Only this file and PRODUCT.md name the brains: Saru never tells users what it runs on.
  # *_SHA256 checks the download; *_SARU_SHA256 and *_BYTES are the brain after
  # lib/gguf_rename.py has taken its maker's names out, which is what goes on a stick.
  case "$1" in
    a|A)
      TYPE=A
      # Ministral 3 3B and 8B, chosen with bench/brain_bench.py on 21 Nov 2026.
      SMALL_URL="https://huggingface.co/bartowski/mistralai_Ministral-3-3B-Instruct-2512-GGUF/resolve/main/mistralai_Ministral-3-3B-Instruct-2512-Q4_K_M.gguf"
      SMALL_SHA256="fec9d28c7f8dab7c6857d54b56c8264cce57d6f6d9003bd4110f6457f071c65a"
      SMALL_SARU_SHA256="4de5cc88ac29df3a0812c1f1dd395108aa781e87ff26ffb34deb3e02f9044167"
      SMALL_BYTES=2146495200
      LARGE_URL="https://huggingface.co/bartowski/mistralai_Ministral-3-8B-Instruct-2512-GGUF/resolve/main/mistralai_Ministral-3-8B-Instruct-2512-Q4_K_M.gguf"
      LARGE_SHA256="7deb50ecb3afca928f0aa6dccdb87ed4ce4ab3991797e5fc0e0dedb92754802a"
      LARGE_SARU_SHA256="87fbaa077eafbc4faf5bcad9557044493034b5fe6d47dedf0c9aef25fc8cadee"
      LARGE_BYTES=5198384096
      ;;
    b|B)
      TYPE=B
      # Gemma 4 E2B and E4B, benchmarked on 11 Dec 2026: bench/results-gemma4-2026-12-11.json.
      SMALL_URL="https://huggingface.co/google/gemma-4-E2B-it-qat-q4_0-gguf/resolve/main/gemma-4-E2B_q4_0-it.gguf"
      SMALL_SHA256="fa401b55b07ee70a54c6dae3903c783a6e65064312529ea57175cb5f8dec6634"
      SMALL_SARU_SHA256="08165943ad26a9c1ee4ceb104e06dc192632fb10269e28acb564f10e69ce9239"
      SMALL_BYTES=3349515584
      LARGE_URL="https://huggingface.co/google/gemma-4-E4B-it-qat-q4_0-gguf/resolve/main/gemma-4-E4B_q4_0-it.gguf"
      LARGE_SHA256="676c35070db6dbe52f93e9c864ee0fba4eddea94b9c875d9cb10daff453fbaee"
      LARGE_SARU_SHA256="6926a9964bbb4ffe924cf07ba9a230f13759325451778d060e6597e2e4049d33"
      LARGE_BYTES=5154940608
      ;;
    *) die "unknown Saru type '$1' (use a or b)" ;;
  esac
  MODELS="$SRC/media/models/$(echo "$TYPE" | tr AB ab)"
}
say() { echo "==> $*"; }
run() { if (( DRY )); then echo "   [dry-run] $*"; else "$@"; fi }

usage() {  # print the calling script's header comment
  awk 'NR > 1 && /^#/ { sub(/^# ?/, ""); print; next } NR > 1 { exit }' "$0"
  exit "${1:-1}"
}

sha256() {  # file; macOS before 15 has shasum but no sha256sum
  if command -v sha256sum >/dev/null; then sha256sum "$1"; else shasum -a 256 "$1"; fi | cut -d' ' -f1
}

sha_ok() {  # file expected-sha256
  [[ -z "$2" ]] && return 0
  [[ "$(sha256 "$1")" == "$2" ]]
}

size_of() { wc -c < "$1" | tr -d ' '; }
gb() { awk -v b="$1" 'BEGIN { printf "%.1f GB", b / 1e9 }'; }

stick_fs() {  # mounted path -> vfat, exfat, ext4, ... or unknown
  local t=""
  if [[ "$OS" == Darwin ]]; then
    local devnode
    devnode=$(df -P "$1" 2>/dev/null | awk 'NR == 2 { print $1 }')
    t=$(diskutil info "$devnode" 2>/dev/null | awk -F': *' '/Type \(Bundle\)/ { print $2; exit }')
    [[ "$t" == msdos ]] && t=vfat
  else
    t=$(findmnt -n -o FSTYPE --target "$1" 2>/dev/null || true)
  fi
  echo "${t:-unknown}"
}

fs_label() {  # vfat -> FAT32, for messages
  case "$1" in vfat) echo FAT32 ;; exfat) echo exFAT ;; *) echo "$1" ;; esac
}

stick_room() {  # mounted path, keep|format|rescue -> bytes Saru can use on the stick
  # format and rescue: step 2 erases the stick, so what counts is its whole size
  # (minus the rescue system for a rescue stick), not what is free on it now.
  local size
  size=$(( $(df -Pk "$1" | awk 'NR == 2 { print $2 }') * 1024 ))
  case "$2" in
    format) echo "$size"; return ;;
    rescue) echo $(( size - RESCUE_ISO_BYTES )); return ;;
  esac
  local room f
  room=$(( $(df -Pk "$1" | awk 'NR == 2 { print $4 }') * 1024 ))
  # Saru's own files already on the stick get replaced, so their space counts too.
  for f in "$1/saru/bin/saru-engine" "$1"/saru/models/*.gguf; do
    [[ -f "$f" ]] && room=$(( room + $(size_of "$f") ))
  done
  echo "$room"
}

pick_brains() {  # room-bytes fstype -> "small large", "small", or nothing if even small won't fit
  local room=$(( $1 - ENGINE_BYTES - SPARE_BYTES ))
  # Large alone is never picked: it fails on PCs with under ~7 GB free RAM, so the
  # small brain always comes along. FAT32 can't hold the large one at all (over 4 GB).
  if [[ "$2" != vfat ]] && (( room >= SMALL_BYTES + LARGE_BYTES )); then
    echo "small large"
  elif (( room >= SMALL_BYTES )); then
    echo small
  fi
}

brains_for() {  # choice -> brain names
  case "$1" in
    small|large) echo "$1" ;;
    both) echo "small large" ;;
    *) die "unknown choice '$1' (use small, large or both)" ;;
  esac
}
