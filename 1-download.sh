#!/usr/bin/env bash
# Step 1 of 3: download Saru's engine and brain(s). Mac or Linux, with internet.
# Nothing is written to a USB stick.
#
#   bash 1-download.sh /Volumes/MYUSB [--type a|b] [--rescue]       pick the brains that fit this stick
#   bash 1-download.sh [small|large|both] [--type a|b] [--rescue]   or name them yourself
#
#   --type    which Saru to build for the A/B test: a = Saru A (the default), b = Saru B
#               Saru A: small brain 2.1 GB, large 5.2 GB.  Saru B: small 3.3 GB, large 5.2 GB.
#   small = small brain (needs ~4 GB free RAM, for older PCs; fits FAT32 sticks)
#   large = large brain (needs ~7 GB free RAM; needs exFAT)
#   both  = Saru picks whichever fits the PC's RAM (the default with no stick named)
#   --rescue  also download the boot menu (Ventoy) and Ubuntu (6 GB) for a rescue stick
#   --dry-run show what would be downloaded
#
# With a stick named, both brains are chosen when they fit, otherwise the small one.
# The stick is only measured, never written to.
#
# Files go into media/engine, media/models/a or media/models/b, and media/os in this folder. Each one is checked
# against a pinned checksum. Each brain's maker's names are then taken out of its metadata
# (lib/gguf_rename.py, needs python3), and the result is checked against a second checksum. Run it again any time: finished files are skipped
# and interrupted downloads resume.
#
# Next: step 2 (only to reformat the stick as exFAT, or for a rescue stick), then step 3.
#
# Created by Wilson Sumanang.
set -euo pipefail
source "$(dirname "${BASH_SOURCE[0]}")/lib/common.sh"

fetch() {  # url dest [sha256]
  local url="$1" dest="$2" sum="${3:-}"
  if [[ -s "$dest" ]]; then
    if sha_ok "$dest" "$sum"; then echo "   have $(basename "$dest") (checksum OK)"; return; fi
    echo "   $(basename "$dest") is damaged; downloading again"
    run rm -f "$dest"
  fi
  echo "   downloading $(basename "$dest")"
  if (( DRY )); then echo "   [dry-run] curl $url -> $dest"; return; fi
  # Partial downloads stay in .part, so running the script again resumes them.
  curl -fL --retry 3 -C - -o "$dest.part" "$url" || die "download failed (run again to resume): $url"
  if ! sha_ok "$dest.part" "$sum"; then
    rm -f "$dest.part"
    die "checksum mismatch for $(basename "$dest"); the download was corrupted or changed. Run again to retry."
  fi
  mv -f "$dest.part" "$dest"
}

brain() {  # url download-sha256 dest name saru-sha256: download a brain, then take its maker's names out
  local url="$1" official="$2" dest="$3" name="$4" sum="$5"
  local orig
  orig="$(dirname "$dest")/.$(basename "$dest" .gguf).download.gguf"
  if [[ -s "$dest" ]]; then
    if sha_ok "$dest" "$sum"; then echo "   have $(basename "$dest") (checksum OK)"; return; fi
    if sha_ok "$dest" "$official"; then
      # Downloaded before brains were renamed: rename this copy instead of downloading it again.
      if (( DRY )); then echo "   [dry-run] take the maker's names out of $(basename "$dest")"; return; fi
      mv -f "$dest" "$orig"
    else
      echo "   $(basename "$dest") is damaged; downloading again"
      run rm -f "$dest"
    fi
  fi
  [[ -s "$orig" ]] || fetch "$url" "$orig" "$official"
  if (( DRY )); then echo "   [dry-run] take the maker's names out of $(basename "$dest")"; return; fi
  echo "   taking the maker's names out of $(basename "$dest")"
  python3 -I "$SRC/lib/gguf_rename.py" "$orig" "$dest.part" "$name" || die "could not rename $(basename "$dest")"
  if ! sha_ok "$dest.part" "$sum"; then
    rm -f "$dest.part"
    die "$(basename "$dest") came out different from the pinned checksum after renaming; lib/gguf_rename.py or the download changed."
  fi
  mv -f "$dest.part" "$dest"
  rm -f "$orig"
}

CHOICE=""
STICK=""
RESCUE=0
KIND=a
while (( $# )); do
  case "$1" in
    --dry-run) DRY=1 ;;
    --rescue) RESCUE=1 ;;
    --type) KIND="${2:-}"; shift ;;
    --type=*) KIND="${1#--type=}" ;;
    -h|--help) usage 0 ;;
    small|large|both) CHOICE="$1" ;;
    -*) die "unknown option '$1'. See: bash 1-download.sh --help" ;;
    *) [[ -d "$1" ]] || die "$1 is not a folder or a brain name (small, large, both). Is the stick plugged in?"
       STICK="${1%/}" ;;
  esac
  shift
done
set_type "$KIND"
say "Saru $TYPE"
NAMED="$CHOICE"
if [[ -n "$STICK" && -z "$CHOICE" ]]; then
  fs=$(stick_fs "$STICK")
  # A stick that isn't exFAT yet gets formatted as exFAT by step 2, so plan for that.
  if (( RESCUE )); then plan=rescue; elif [[ "$fs" == exfat ]]; then plan=keep; else plan=format; fi
  room=$(stick_room "$STICK" "$plan")
  picked=$(pick_brains "$room" "$( [[ "$plan" == keep ]] && echo "$fs" || echo exfat )")
  [[ -n "$picked" ]] || die "$STICK has $(gb "$room") for Saru; it needs at least $(gb $(( ENGINE_BYTES + SMALL_BYTES + SPARE_BYTES )))."
  if [[ "$picked" == "small large" ]]; then CHOICE=both; else CHOICE=small; fi
  if [[ "$plan" == format ]]; then
    say "Stick $STICK: $(fs_label "$fs") now; after step 2 formats it as exFAT, $(gb "$room") for Saru, so downloading: $picked"
  else
    say "Stick $STICK: $(fs_label "$fs"), $(gb "$room") for Saru, so downloading: $picked"
  fi
  if [[ "$CHOICE" == small ]]; then
    echo "   (Both brains need $(gb $(( ENGINE_BYTES + SMALL_BYTES + LARGE_BYTES + SPARE_BYTES ))).)"
  fi
fi
if [[ -n "$STICK" && -n "$NAMED" && "$NAMED" != small ]] && (( ! RESCUE )) && [[ "$(stick_fs "$STICK")" == vfat ]]; then
  echo "   note: $STICK is FAT32, which can't hold the large brain. Step 2 formats it as exFAT:"
  echo "         bash 2-format-stick.sh $STICK"
fi
CHOICE="${CHOICE:-both}"
command -v curl >/dev/null || die "curl is required"
command -v python3 >/dev/null || die "python3 is required (it takes the makers' names out of the brains)"
# Files downloaded as root can't be updated later without sudo; nothing here needs it.
[[ $EUID -ne 0 ]] || die "run this without sudo"

# Check this computer has room before downloading gigabytes, not halfway through.
need=0
[[ -s "$ENGINE" ]] || need=$(( need + ENGINE_BYTES ))
for b in $(brains_for "$CHOICE"); do
  case "$b" in
    # Twice the size: the download and its renamed copy exist together for a moment.
    small) [[ -s "$MODELS/saru-small.gguf" ]] || need=$(( need + 2 * SMALL_BYTES )) ;;
    large) [[ -s "$MODELS/saru-large.gguf" ]] || need=$(( need + 2 * LARGE_BYTES )) ;;
  esac
done
(( RESCUE )) && { [[ -s "$RESCUE_FILES/$UBUNTU_ISO" ]] || need=$(( need + RESCUE_ISO_BYTES )); }
free=$(( $(df -Pk "$SRC" | awk 'NR == 2 { print $4 }') * 1024 ))
(( need < free )) || die "this computer needs $(gb "$need") free for the downloads but has $(gb "$free") in $SRC."

say "Downloading Saru's engine and brain(s) to $SRC"
run mkdir -p "$(dirname "$ENGINE")" "$MODELS"
fetch "$LLAMAFILE_URL" "$ENGINE" "$LLAMAFILE_SHA256"
for b in $(brains_for "$CHOICE"); do
  case "$b" in
    small) brain "$SMALL_URL" "$SMALL_SHA256" "$MODELS/saru-small.gguf" "Saru small" "$SMALL_SARU_SHA256" ;;
    large) brain "$LARGE_URL" "$LARGE_SHA256" "$MODELS/saru-large.gguf" "Saru large" "$LARGE_SARU_SHA256" ;;
  esac
done

if (( RESCUE )); then
  say "Downloading the rescue system to $RESCUE_FILES"
  run mkdir -p "$RESCUE_FILES"
  fetch "$VENTOY_URL" "$VENTOY_TAR" "$VENTOY_SHA256"
  sum=""
  if (( ! DRY )); then
    sum=$(curl -fsSL "$UBUNTU_BASE/SHA256SUMS" | grep " \*\?${UBUNTU_ISO}\$" | cut -d' ' -f1) \
      || die "could not get Ubuntu's official checksums"
    [[ -n "$sum" ]] || die "Ubuntu ${UBUNTU_VERSION} is not listed in the official checksums"
    # Step 2 runs offline, so it checks the copy on the stick against this saved checksum.
    echo "$sum" > "$RESCUE_FILES/$UBUNTU_ISO.sha256"
  fi
  fetch "$UBUNTU_BASE/$UBUNTU_ISO" "$RESCUE_FILES/$UBUNTU_ISO" "$sum"
fi

echo
if (( DRY )); then echo "Dry run finished; nothing was downloaded."; else echo "Done. Everything is downloaded and checked."; fi
if [[ "$OS" == Darwin ]]; then example=/Volumes/MYUSB; else example="/media/\$USER/MYUSB"; fi
sudo_=""; [[ "$OS" == Linux ]] && sudo_="sudo "
if (( RESCUE )); then
  echo "Next, step 2 on Linux, to make the rescue stick (ERASES it):"
  echo "  sudo bash 2-format-stick.sh ${STICK:-$example} --rescue"
elif [[ -n "$STICK" && "$(stick_fs "$STICK")" == exfat ]]; then
  echo "The stick is already exFAT, so skip step 2. Next, step 3:"
  echo "  bash 3-copy-saru.sh $STICK --type $(echo "$TYPE" | tr AB ab)"
elif [[ -n "$STICK" ]]; then
  echo "The stick is $(fs_label "$(stick_fs "$STICK")"), not exFAT yet. Next:"
  echo "  step 2, ERASES the stick and formats it as exFAT:  ${sudo_}bash 2-format-stick.sh $STICK"
  if [[ "$OS" == Darwin ]]; then formatted=/Volumes/SARU; else formatted="/media/\$USER/SARU"; fi
  echo "  step 3, with the folder step 2 prints at the end:  bash 3-copy-saru.sh $formatted --type $(echo "$TYPE" | tr AB ab)"
  echo "  (Or skip step 2 to keep the stick's files: step 3 then copies only the small brain.)"
else
  echo "Next, with the stick plugged in:"
  echo "  step 2, only if the stick isn't exFAT yet (ERASES it):  ${sudo_}bash 2-format-stick.sh $example"
  echo "  step 3:                                                 bash 3-copy-saru.sh $example --type $(echo "$TYPE" | tr AB ab)"
fi
