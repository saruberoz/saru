#!/usr/bin/env bash
# Step 2 of 3 (optional): ERASE the stick and format it as exFAT, so it can hold both
# brains. Skip this step if the stick is already exFAT.
#
#   bash 2-format-stick.sh /Volumes/MYUSB                  Mac
#   sudo bash 2-format-stick.sh /media/$USER/MYUSB         Linux
#   sudo bash 2-format-stick.sh /media/$USER/MYUSB --rescue
#
#   --rescue   Linux only: make a rescue stick instead, which can start a PC whose own
#              Linux won't boot. It installs the Ventoy boot menu and copies Ubuntu onto
#              the stick (also exFAT). Run "bash 1-download.sh --rescue" first.
#   --name N   name for the formatted stick (default SARU; a rescue stick is "Ventoy")
#   --dry-run  show what would happen without erasing anything
#
# You can give the stick's folder (as above) or its disk: /dev/diskN on a Mac,
# /dev/sdX on Linux. Only USB disks are accepted, and nothing is erased until you type
# the disk's name to confirm. Disks over 300 GB are refused (likely a backup drive)
# unless SARU_ALLOW_BIG=1 is set. Needs no internet.
#
# Next: step 3 (bash 3-copy-saru.sh), with the folder this step prints at the end.
#
# Created by Wilson Sumanang.
set -euo pipefail
source "$(dirname "${BASH_SOURCE[0]}")/lib/common.sh"

TARGET=""
RESCUE=0
NAME=SARU
while (( $# )); do
  case "$1" in
    --dry-run) DRY=1 ;;
    --rescue) RESCUE=1 ;;
    --name) [[ $# -ge 2 ]] || die "--name needs a value"; NAME="$2"; shift ;;
    -h|--help) usage 0 ;;
    -*) die "unknown option '$1'. See: bash 2-format-stick.sh --help" ;;
    *) TARGET="${1%/}" ;;
  esac
  shift
done
[[ -n "$TARGET" ]] || usage
(( RESCUE )) && NAME=Ventoy

# USB sticks are smaller than this; a bigger USB disk is likely someone's backup drive.
MAX_STICK_BYTES=300000000000

check_size() {  # disk-name bytes
  if (( $2 > MAX_STICK_BYTES )) && [[ "${SARU_ALLOW_BIG:-0}" != 1 ]]; then
    die "$1 is $(gb "$2"), bigger than a USB stick usually is; it may be a backup drive. Refusing.
       If it really is the stick to erase, run again with SARU_ALLOW_BIG=1 in front."
  fi
}

confirm_erase() {  # disk-name description
  echo
  echo "!!  EVERYTHING ON $1 ($2) WILL BE ERASED  !!"
  if (( DRY )); then
    echo "   [dry-run] would ask you to type '$1' to confirm"
  else
    read -r -p "Type the disk name ($1) to erase it and continue, or Enter to stop: " answer
    [[ "$answer" == "$1" ]] || die "stopped; nothing was changed."
  fi
}

# --- Mac -------------------------------------------------------------------------
mac_format() {
  (( RESCUE )) && die "--rescue needs Linux (Ventoy, the boot menu, has no Mac installer).
       On a Mac, format the stick as exFAT (leave out --rescue) for a Saru-only stick."
  local disk info
  if [[ -d "$TARGET" ]]; then
    disk=$(diskutil info "$TARGET" 2>/dev/null | awk -F': *' '/Part of Whole/ { print $2; exit }')
  else
    disk="${TARGET#/dev/}"
  fi
  [[ "$disk" =~ ^disk[0-9]+$ ]] || die "couldn't find the disk for $TARGET (is the stick plugged in?)"
  info=$(diskutil info "$disk" 2>/dev/null) || die "$disk is not a disk"
  field() { awk -F': *' -v k="$1" '$1 ~ "^ *" k "$" { print $2; exit }' <<<"$info"; }
  [[ "$(field 'Whole')" == Yes ]] || die "$disk is not a whole disk"
  local protocol location
  protocol=$(field Protocol)
  location=$(field 'Device Location')
  # Only an external USB disk can be a stick; this keeps the Mac's own disk safe.
  if [[ "$protocol" != USB || "$location" != External ]] && [[ "${SARU_ALLOW_INTERNAL:-0}" != 1 ]]; then
    die "$disk doesn't look like a USB stick (connection: $protocol, $location). Refusing."
  fi

  check_size "$disk" "$(field 'Disk Size' | sed -n 's/.*(\([0-9]*\) Bytes).*/\1/p')"
  diskutil list "$disk"
  confirm_erase "$disk" "$(field 'Disk Size' | cut -d'(' -f1 | sed 's/ *$//') $(field 'Device / Media Name')"
  say "Formatting $disk as exFAT, named $NAME"
  # MBR rather than GPT: some older PCs' firmware and Linux tools handle it more reliably.
  run diskutil eraseDisk ExFAT "$NAME" MBR "$disk"
  (( DRY )) && return
  local mnt
  mnt=$(diskutil info "${disk}s1" 2>/dev/null | awk -F': *' '/Mount Point/ { print $2; exit }')
  [[ -n "$mnt" ]] || die "formatted, but the stick didn't open again. Unplug it, plug it back in, then run step 3."
  done_msg "$mnt"
}

# --- Linux -----------------------------------------------------------------------
linux_disk() {  # folder or /dev path -> whole-disk /dev path
  local src="$TARGET"
  if [[ -d "$TARGET" ]]; then
    src=$(findmnt -n -o SOURCE --target "$TARGET" 2>/dev/null || true)
    if [[ "$src" != /dev/* ]]; then
      if grep -qiE 'microsoft|wsl' /proc/version 2>/dev/null; then
        die "WSL can't format a Windows drive. In Windows, right-click the stick in File
       Explorer, choose Format, pick exFAT, then run step 3."
      fi
      die "couldn't find the disk behind $TARGET; give it as /dev/sdX (see: lsblk)"
    fi
  fi
  [[ -b "$src" ]] || die "$src is not a disk device (example: /dev/sdb)"
  local parent
  parent=$(lsblk -dno PKNAME "$src" 2>/dev/null | tr -d ' ')
  if [[ -n "$parent" ]]; then echo "/dev/$parent"; else echo "$src"; fi
}

check_device() {  # refuse anything that isn't a whole USB stick
  local dev="$1"
  local devtype
  devtype=$(lsblk -dno TYPE "$dev")
  if [[ "$devtype" != "disk" ]] && ! [[ "$devtype" == "loop" && "${SARU_ALLOW_INTERNAL:-0}" == "1" ]]; then
    die "$dev is a $devtype, not a whole disk; give the whole disk (e.g. /dev/sdb, not /dev/sdb1)"
  fi
  # Never touch the disk this Linux is running from.
  if lsblk -nro MOUNTPOINT "$dev" | grep -qE '^(/|/boot|/boot/efi|/home|/usr|/var)$'; then
    die "$dev holds this computer's own system. Refusing to erase it."
  fi
  local rm tran
  rm=$(lsblk -dno RM "$dev" | tr -d ' ')
  tran=$(lsblk -dno TRAN "$dev" | tr -d ' ')
  if [[ "$rm" != "1" && "$tran" != "usb" && "${SARU_ALLOW_INTERNAL:-0}" != "1" ]]; then
    die "$dev doesn't look like a USB stick (removable=$rm, connection=$tran). Refusing. Set SARU_ALLOW_INTERNAL=1 only if you are sure."
  fi
}

first_partition() {  # disk -> its first partition
  local p
  p=$(lsblk -lnpo NAME "$1" | sed -n '2p')
  if [[ -n "$p" ]]; then echo "$p"
  elif [[ "$1" =~ [0-9]$ ]]; then echo "${1}p1"
  else echo "${1}1"
  fi
}

reopen() {  # partition: mount it for the user, the way plugging the stick in would
  local part="$1" mnt=""
  if [[ -n "${SUDO_USER:-}" ]] && command -v udisksctl >/dev/null; then
    sudo -u "$SUDO_USER" udisksctl mount -b "$part" >/dev/null 2>&1 || true
    mnt=$(findmnt -n -o TARGET --source "$part" 2>/dev/null | head -n 1 || true)
  fi
  if [[ -n "$mnt" ]]; then
    done_msg "$mnt"
  else
    echo
    echo "Done. Unplug the stick and plug it back in; it appears as \"$NAME\". Then run step 3:"
    echo "  bash 3-copy-saru.sh /media/\$USER/$NAME --type a   (or --type b)"
  fi
}

linux_format() {
  (( DRY )) || [[ $EUID -eq 0 ]] || die "formatting needs root: sudo bash 2-format-stick.sh $TARGET"
  local c tools=(lsblk findmnt umount partprobe)
  if (( RESCUE )); then tools+=(tar mount); else tools+=(sfdisk); fi
  for c in "${tools[@]}"; do
    command -v "$c" >/dev/null || die "$c is required"
  done
  if (( ! RESCUE )) && ! command -v mkfs.exfat >/dev/null; then
    die "mkfs.exfat is missing. Install it (for example: sudo apt install exfatprogs) and run this again."
  fi
  local dev
  dev=$(linux_disk)
  check_device "$dev"
  check_size "$(basename "$dev")" "$(lsblk -bdno SIZE "$dev" | tr -d ' ')"

  local iso="$RESCUE_FILES/$UBUNTU_ISO" ubuntu_sum=""
  if (( RESCUE )); then
    # Everything must be here and intact before the stick is erased.
    local f
    for f in "$VENTOY_TAR" "$iso" "$iso.sha256"; do
      [[ -s "$f" ]] || die "missing $f. Run step 1 first: bash 1-download.sh --rescue"
    done
    ubuntu_sum=$(cat "$iso.sha256")
    say "Checking the downloaded rescue files"
    sha_ok "$VENTOY_TAR" "$VENTOY_SHA256" || die "$VENTOY_TAR is damaged. Run step 1 again."
    sha_ok "$iso" "$ubuntu_sum" || die "$iso is damaged. Run step 1 again."
  fi

  echo
  lsblk -o NAME,SIZE,MODEL,TRAN,LABEL,MOUNTPOINT "$dev"
  confirm_erase "$(basename "$dev")" "$(lsblk -dno SIZE "$dev" | tr -d ' ') $(lsblk -dno MODEL "$dev" | sed 's/ *$//')"

  local part
  for part in $(lsblk -lnpo NAME "$dev" | tail -n +2); do
    run umount "$part" 2>/dev/null || true
  done

  if (( ! RESCUE )); then
    say "Formatting $dev as exFAT, named $NAME"
    # One partition of type 7 (exFAT) in an MBR table: what Windows, Mac and Linux expect.
    if (( DRY )); then
      echo "   [dry-run] sfdisk $dev (one exFAT partition), then mkfs.exfat"
    else
      printf 'label: dos\ntype=7\n' | sfdisk --quiet --wipe always --wipe-partitions always "$dev" \
        || die "couldn't write a new partition table to $dev"
      partprobe "$dev" 2>/dev/null || true
      sleep 2
      part=$(first_partition "$dev")
      # exfatprogs names the stick with -L, the older exfat-utils with -n.
      mkfs.exfat -L "$NAME" "$part" >/dev/null 2>&1 || mkfs.exfat -n "$NAME" "$part" >/dev/null \
        || die "couldn't format $part as exFAT"
      sync
    fi
    (( DRY )) || reopen "$(first_partition "$dev")"
    return
  fi

  say "Installing the Ventoy boot menu on $dev"
  local work mnt
  work=$(mktemp -d /tmp/saru-ventoy.XXXXXX)
  mnt=$(mktemp -d /tmp/saru-usb.XXXXXX)
  # Unmount the stick and tidy up even if a later step fails.
  trap 'sync; umount "'"$mnt"'" 2>/dev/null; rmdir "'"$mnt"'" 2>/dev/null; rm -rf "'"$work"'"' EXIT
  run tar -xzf "$VENTOY_TAR" -C "$work"
  if (( DRY )); then
    echo "   [dry-run] Ventoy2Disk.sh -I $dev"
  else
    # You already confirmed by typing the disk name; answer Ventoy's own two prompts.
    (cd "$work/ventoy-${VENTOY_VERSION}" && printf 'y\ny\n' | sh Ventoy2Disk.sh -I "$dev") \
      || die "Ventoy installation failed"
    partprobe "$dev" 2>/dev/null || true
    sleep 3
  fi
  part=$(first_partition "$dev")   # Ventoy's data partition, where the ISO and Saru go
  if ! run mount "$part" "$mnt" 2>/dev/null; then
    # Some kernels (WSL, very old distros) have no exFAT driver; try the FUSE one.
    if command -v mount.exfat-fuse >/dev/null; then
      run mount.exfat-fuse "$part" "$mnt" || die "couldn't open the stick's exFAT partition ($part)"
    else
      die "this system can't open exFAT drives. Install exFAT support (for example
       sudo apt install exfat-fuse) and run the same command again."
    fi
  fi
  say "Copying the Ubuntu rescue system to the stick"
  run cp "$iso" "$mnt/"
  if (( ! DRY )); then
    sha_ok "$mnt/$UBUNTU_ISO" "$ubuntu_sum" || die "the Ubuntu image on the stick is damaged; try another stick"
  fi
  say "Finishing (writing everything to the stick)"
  run sync
  run umount "$mnt" 2>/dev/null || true
  (( DRY )) || reopen "$part"
}

done_msg() {  # mount-path
  echo
  echo "Done. The stick is formatted and open at: $1"
  echo "Next, step 3:"
  echo "  bash 3-copy-saru.sh \"$1\" --type a   (or --type b)"
}

case "$OS" in
  Darwin) mac_format ;;
  Linux) linux_format ;;
  *) die "this step runs on a Mac or Linux" ;;
esac
