#!/usr/bin/env bash
# Step 3 of 3: copy Saru onto a plugged-in USB stick. Runs on a Mac or Linux; Saru
# itself then runs on Linux PCs. Needs no internet: it copies what step 1 downloaded,
# and skips the engine and brains when the stick already has them.
#
#   bash 3-copy-saru.sh /Volumes/MYUSB [small|large|both] [--type a|b] [--share] [--dry-run]     (Mac)
#   bash 3-copy-saru.sh /media/$USER/MYUSB [small|large|both] [--type a|b] [--share] [--dry-run] (Linux)
#
#   With no brain named, it copies the downloaded brains that fit the stick.
#   --type   which Saru this stick is, for the A/B test: a = Saru A (the default), b = Saru B.
#            It is written on the stick in saru/SARU-TYPE.txt and START-HERE.txt, and Saru
#            puts it in every log and report. Changing a stick's type replaces its brains.
#   --share  add the third-party licences (required when giving or selling sticks)
#
# FAT32 sticks can't hold files over 4 GB, so they only get the small brain
# (step 2, 2-format-stick.sh, reformats a stick as exFAT).
#
# Created by Wilson Sumanang.
set -euo pipefail
source "$(dirname "${BASH_SOURCE[0]}")/lib/common.sh"

place() {  # downloaded-file dest: copy a big file to the stick
  local src="$1" dest="$2"
  [[ -s "$src" ]] || { echo "   [dry-run] copy $(basename "$src") (not downloaded yet)"; return; }
  if [[ -s "$dest" && "$(size_of "$dest")" == "$(size_of "$src")" ]]; then
    echo "   have $(basename "$dest") on the stick"; return
  fi
  echo "   copying $(basename "$dest") ($(gb "$(size_of "$src")")); USB sticks can take several minutes"
  # Copy to .part first, so a stopped copy is never mistaken for a finished one.
  run cp "$src" "$dest.part"
  run mv -f "$dest.part" "$dest"
}

write_start_here() {  # stick-path rescue(0|1)
  (( DRY )) && { echo "   [dry-run] write $1/START-HERE.txt"; return; }
  {
    cat <<'TXT'
SARU: OFFLINE AI TROUBLESHOOTER FOR LINUX
Created by Wilson Sumanang
TXT
    echo "Saru $TYPE"
    cat <<'TXT'

ON A LINUX PC THAT STARTS NORMALLY
  On Ubuntu, plugging in the stick asks whether to run its software: choose Run and Saru
  opens in a terminal. If nothing asks (other desktops, or autorun turned off):
  1. Plug in this USB stick and open it in the file manager.
  2. Right-click inside the stick's window and choose "Open in Terminal".
  3. Type:   bash saru/start.sh
  4. Describe your problem in plain words. Type ? for help, /quit to finish.
  5. Eject the stick before unplugging it: Saru saves its logs on it.

  No "Open in Terminal"? Press Ctrl+Alt+T and type one of these:
    bash /media/$USER/*/saru/start.sh        (Ubuntu, Debian, Mint)
    bash /run/media/$USER/*/saru/start.sh    (Fedora, Arch, openSUSE)

THE PC NEEDS
  Linux with Python 3, and about 4 GB of free memory (7 GB for the large brain).
  No internet: everything runs on the PC.
TXT
    if [[ "$2" == 1 ]]; then
      cat <<'TXT'

ON A PC THAT WON'T START (RESCUE MODE, 64-BIT INTEL/AMD PCs)
  1. Plug in this USB stick and turn the PC on.
  2. Press the boot-menu key straight away (often F12, F11, F8 or Esc).
  3. Choose this USB stick, then the Ubuntu entry, then "Try Ubuntu".
     Stopped by a "Verification failed" (Secure Boot) screen? Follow its "Enroll key"
     steps once, or turn Secure Boot off in the PC's settings.
  4. Open a terminal (Ctrl+Alt+T) and type:   bash /media/*/Ventoy/saru/start.sh
  5. Type /rescue and Saru will find the PC's own Linux and read why it failed.
TXT
    fi
    cat <<'TXT'

Saru never runs anything without your approval.
Full guide: saru/guidance.md
TXT
  } > "$1/START-HERE.txt"
}

USB=""
CHOICE=""
SHARE=0
KIND=a
while (( $# )); do
  case "$1" in
    --dry-run) DRY=1 ;;
    --share) SHARE=1 ;;
    --type) KIND="${2:-}"; shift ;;
    --type=*) KIND="${1#--type=}" ;;
    -h|--help) usage 0 ;;
    small|large|both) CHOICE="$1" ;;
    -*) die "unknown option '$1'. See: bash 3-copy-saru.sh --help" ;;
    *) USB="${1%/}" ;;
  esac
  shift
done
[[ -n "$USB" ]] || usage
set_type "$KIND"
[[ -d "$USB" && -w "$USB" ]] || die "$USB is not a writable folder (is the stick plugged in?)"
dest="$USB/saru"
usb_real=$(cd "$USB" && pwd -P); src_real=$(cd "$SRC" && pwd -P)
[[ "$usb_real" != "$src_real" && "$usb_real" != "$src_real"/* ]] || die "$USB is inside this folder, not a USB stick"

# Which brains: the ones named, or those step 1 downloaded that fit the stick.
fstype=$(stick_fs "$USB")
room=$(stick_room "$USB" keep)
echo "   USB filesystem: $(fs_label "$fstype"), $(gb "$room") for Saru"
say "Saru $TYPE"
# A stick holds one type only. Sticks built before the A/B test have no type file and are A.
old_type=""
[[ -f "$dest/$TYPE_FILE" ]] && old_type=$(awk -F': *' '/^Saru type:/ { print $2; exit }' "$dest/$TYPE_FILE")
if [[ -z "$old_type" ]] && ls "$dest"/models/*.gguf >/dev/null 2>&1; then old_type=A; fi
switching=0
if [[ -n "$old_type" && "$old_type" != "$TYPE" ]]; then
  switching=1
  echo "   This stick is Saru $old_type now; its brains will be replaced with Saru $TYPE's."
fi
brains=()
if [[ -n "$CHOICE" ]]; then
  for b in $(brains_for "$CHOICE"); do brains+=("$b"); done
  if [[ "$fstype" == vfat && "$CHOICE" != small ]]; then
    die "FAT32 can't hold files over 4 GB (the large brain). Use 'small', or reformat the stick as
       exFAT first (ERASES it):  bash 2-format-stick.sh $USB"
  fi
else
  fits=" $(pick_brains "$room" "$fstype") "
  for b in small large; do
    [[ -s "$MODELS/saru-$b.gguf" ]] || continue  # downloaded by step 1 for this type
    if [[ "$fits" == *" $b "* ]]; then
      brains+=("$b")
    else
      echo "   note: the $b brain is downloaded but doesn't fit this stick; leaving it out."
    fi
  done
fi
(( ${#brains[@]} )) || die "no type $TYPE brain downloaded yet. Run step 1 first: bash 1-download.sh --type $KIND"

files=("$ENGINE") names=("bin/saru-engine")
for b in "${brains[@]}"; do
  files+=("$MODELS/saru-$b.gguf"); names+=("models/saru-$b.gguf")
done
for f in "${files[@]}"; do
  [[ -s "$f" ]] || (( DRY )) || die "$f is missing. Run step 1 first: bash 1-download.sh ${CHOICE:-small} --type $KIND"
done

# Check free space before copying gigabytes, not halfway through.
need=0
for i in "${!files[@]}"; do
  [[ -s "${files[$i]}" ]] || continue
  if [[ ! -s "$dest/${names[$i]}" || "$(size_of "$dest/${names[$i]}")" != "$(size_of "${files[$i]}")" ]]; then
    need=$(( need + $(size_of "${files[$i]}") ))
  fi
done
avail=$(( $(df -Pk "$USB" | awk 'NR == 2 { print $4 }') * 1024 ))
if (( switching )); then
  for f in "$dest"/models/*.gguf; do [[ -f "$f" ]] && avail=$(( avail + $(size_of "$f") )); done
fi
(( need < avail )) || die "the stick needs $(gb "$need") free for Saru but has $(gb "$avail")."

say "Copying Saru to $dest"
run mkdir -p "$dest/bin" "$dest/models" "$dest/logs"
run cp "$SRC/saru.py" "$SRC/saru_rescue.py" "$SRC/saru_undo.py" "$SRC/saru_knowledge.py" \
       "$SRC/start.sh" "$SRC/guidance.md" "$dest/"
# README.md and BUILD.md stay off the stick: BUILD.md says how sticks are built. guidance.md is the user guide.
run rm -f "$dest/README.md"
# Replace the guides as a whole, so a guide that was moved or removed doesn't linger.
run rm -rf "$dest/knowledge"
run cp -R "$SRC/knowledge" "$dest/knowledge"
if (( switching )); then
  # Remove the other type's brains first: a stick must never mix them, and the room is needed.
  run rm -f "$dest"/models/*.gguf "$dest"/models/*.gguf.part
fi
for i in "${!files[@]}"; do
  place "${files[$i]}" "$dest/${names[$i]}"
done
# Written after the brains, so the label never names brains that aren't there yet.
if (( DRY )); then
  echo "   [dry-run] write $dest/$TYPE_FILE (Saru $TYPE)"
else
  printf 'Saru type: %s\n' "$TYPE" > "$dest/$TYPE_FILE"
fi
if (( SHARE )); then
  say "Adding third-party licences (--share)"
  run mkdir -p "$dest/licenses"
  run cp "$SRC"/licenses/* "$dest/licenses/"
  run cp "$SRC/LICENSE" "$dest/licenses/Saru-MIT-LICENSE.txt"
fi

rescue=0
[[ -e "$USB/$UBUNTU_ISO" ]] && rescue=1
write_start_here "$USB" "$rescue"
run cp "$SRC/autorun.sh" "$USB/autorun.sh"
if [[ "$OS" == Darwin ]]; then
  # A Mac adds a hidden "._name" file next to every file it writes on FAT/exFAT.
  say "Removing the Mac's hidden ._ files from the stick"
  run find "$dest" -name '._*' -delete
  run rm -f "$USB/._saru" "$USB/._START-HERE.txt" "$USB/._autorun.sh"
fi
say "Finishing (writing everything to the stick)"
run sync

echo
if (( DRY )); then echo "Dry run finished; nothing was copied."; exit 0; fi
if (( ${#brains[@]} > 1 )); then which="small and large brains"; else which="${brains[0]} brain"; fi
echo "Done. Saru $TYPE is on the stick with the $which."
echo "To use it, plug the stick into the Linux PC you want to fix and run:"
echo "  bash /media/\$USER/<stick>/saru/start.sh"
(( rescue )) && echo "It is also a rescue stick: see START-HERE.txt on the stick."
exit 0
