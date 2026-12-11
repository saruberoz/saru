#!/bin/sh
# Starts Saru when this stick is plugged into a Linux PC running GNOME (Ubuntu's desktop).
# GNOME sees this file at the stick's root and asks "Would you like to run it?". On "Run" it
# runs this with /bin/sh and no window, so open a terminal for Saru here.
here=$(cd "$(dirname "$0")" && pwd)
run="cd '$here' && bash saru/start.sh; echo; printf 'Saru has finished. Press Enter to close this window. '; read _"

for term in xdg-terminal-exec ptyxis gnome-terminal kgx konsole xfce4-terminal mate-terminal \
            tilix x-terminal-emulator xterm; do
  command -v "$term" >/dev/null 2>&1 || continue
  case "$term" in
    xdg-terminal-exec) exec "$term" bash -c "$run" ;;
    ptyxis|gnome-terminal|kgx) exec "$term" -- bash -c "$run" ;;
    xfce4-terminal) exec "$term" -x bash -c "$run" ;;
    *) exec "$term" -e bash -c "$run" ;;
  esac
done

msg="Open a terminal and type:  bash '$here/saru/start.sh'"
command -v notify-send >/dev/null 2>&1 && notify-send "Saru" "$msg"
echo "$msg" >&2
exit 1
