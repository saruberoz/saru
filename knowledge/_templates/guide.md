# <App or area>: <the symptom, in the words people use>
Keywords: <service names> <exact error messages in "quotes"> <log paths> <ports> <device names>

## Check (read-only)
1. `systemctl status <service> --no-pager -l`
2. `journalctl -u <service> -b --no-pager | tail -n 40`
3. <one read-only check per line, with the exact command>

## Match the error
- **"<exact error text>"**: what it means, and the fix below that applies.

## Fix
1. Back up first: `sudo cp <file> <file>.bak`
2. <one change at a time, with the exact command>
3. Confirm it worked: <repeat the check that failed>

## Undo notes
- <how to reverse each fix; say which ones /undo can't reverse>
