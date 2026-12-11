# Saru USB: guidance

How to start and use Saru. For a short overview, see `README.md`.

## Contents

1. [Start Saru](#1-start-saru)
2. [Talking to Saru](#2-talking-to-saru)
3. [Guardrails: Saru always asks first](#3-guardrails-saru-always-asks-first)
4. [Rescue mode: a PC that won't boot](#4-rescue-mode-a-pc-that-wont-boot)
5. [Settings](#5-settings)
6. [Troubleshooting](#6-troubleshooting)
7. [Safety notes](#7-safety-notes)

## 1. Start Saru

**On Ubuntu, Saru can start when you plug in the stick.** Ubuntu's desktop (GNOME) sees the
stick's `autorun.sh` and asks whether to run its software. Choose **Run** and a terminal opens
with Saru. Linux never runs anything from a USB stick without asking, which protects you from
USB malware. If nothing asks (another desktop, a FAT32 stick, or autorun turned off in
Settings, Removable Media), start Saru by hand with the steps below.

**What the PC needs:** Linux with Python 3 (almost every distro has it), and about 4 GB of
free memory for the small brain or 7 GB for the large one. Saru picks the brain that fits.
No internet is needed: everything runs on the PC.

1. **Plug in the USB** and open it in the file manager. Most desktops open it automatically.
2. **Open a terminal in the stick:** right-click inside the stick's window and choose
   "Open in Terminal".
3. **Run:**

   ```bash
   bash saru/start.sh
   ```

   No "Open in Terminal"? Press Ctrl+Alt+T and give the full path instead:
   `bash /media/$USER/<STICK>/saru/start.sh` on Ubuntu, Debian and Mint, or
   `bash /run/media/$USER/<STICK>/saru/start.sh` on Fedora, Arch and openSUSE.
   `lsblk` shows where the stick is mounted.
4. **Wait for the model to load.** You'll see `Starting Saru (large brain...)`. It takes up to a minute from USB.
5. **Describe your problem in plain words** at the prompt.
6. **Type `/quit` when you're done.** The model stops. The session log is already saved on the
   stick (see "Session logs" below).
7. **Eject the stick before unplugging it** (right-click it in the file manager, then Eject).
   Saru saves its logs and backups on the stick, and pulling it out while they are being
   written can damage them.

You can also describe the problem in the start command, so Saru begins right away:

```bash
bash /media/$USER/*/saru/start.sh "the disk is full and I don't know why"
```

## 2. Talking to Saru

Type `?` at any time to see the help screen inside Saru.

### Chat commands

| Command      | What it does                                                    |
|--------------|-----------------------------------------------------------------|
| `?`          | help: shows commands, how to approve, example questions and handy checks |
| `/run <cmd>` | run a command yourself and share its output with Saru          |
| `/snapshot`  | show the system overview Saru collected at startup             |
| `/reset`     | start a new conversation                                        |
| `/undo`      | reverse the last change (`/undo list` shows every change you can undo) |
| `/report`    | save a one-page summary: problem, cause, what was fixed, what's left |
| `/guides`    | list Saru's offline fix guides; `/guide <number or words>` reads one, e.g. `/guide wifi` |
| `/rescue`    | rescue mode: find and open the PC's installed Linux (see section 4) |
| `/quit`      | exit Saru (also stops its AI engine)                           |
| Ctrl+C       | stop Saru's current reply                                      |

### Undo: reversing a change

Before any approved command that changes or deletes files, Saru saves a backup of exactly
the files it will touch, and the approval prompt tells you so:

```
  Saru wants to run:
    $ sudo sed -i 's/^UUID=old/UUID=new/' /etc/fstab
  CHANGES YOUR SYSTEM: runs as root; edits files in place.
  Undo: Saru will back up /etc/fstab first.
```

If the fix doesn't help, type `/undo` and the files go back exactly as they were, including
permissions and owners. Service changes (`systemctl enable/disable/mask/start/stop`) are undone
by reversing them, and files the command created are removed.

**Some changes can't be undone**, and Saru tells you *before* you approve them: installing or
removing software, disk and partition changes, and bootloader installs. Backups are kept in
`saru/backups/` on the stick (files over 200 MB are skipped, and Saru says so).

### Fix guides

Saru carries more than 40 offline fix guides. When your problem, or an error in a command's
output, matches a guide, Saru follows its proven steps instead of guessing, and shows a dim
line like:

```
  (Saru is using its guide: Disk full: "No space left on device")
```

You can also read them yourself, with no AI involved: `/guides` lists them all, and
`/guide <number or words>` shows one (for example `/guide grub` or `/guide 12`).

| Area | Guides |
|------|--------|
| Getting started | how to troubleshoot (method, sanity checks, getting unstuck), 60-second performance triage, reading logs |
| Speed and resources | slow PC, high CPU, memory/OOM/swap, disk I/O bottlenecks, slow boot |
| Disks and storage | disk full, /boot full, deleted-but-open files and log rotation, disk errors and read-only filesystems, mounting and fsck, LVM, USB drives |
| Booting | emergency mode (fstab), GRUB repair, kernel panic after an update, login loop, kernel modules and DKMS |
| Networking | Wi-Fi, no internet/DNS, network settings (static IP, netplan, nmcli), unreachable services and ports, firewalls, tracing firewall rules, deep connection debugging, packet capture, VPN (IPsec, WireGuard, OpenVPN) |
| Software | apt/dpkg errors, dnf/rpm packages, services that won't start, website 502/504 and PHP-FPM, crashes and core dumps, tracing programs (strace, eBPF) |
| Security and access | permissions, sudo broken, SELinux, AppArmor/Firejail/snap/flatpak sandboxes |
| Desktop and devices | sound, Bluetooth, printers, graphics and displays, time and certificates |

The guides are plain text files in `saru/knowledge/`:

| Folder | What it holds |
|--------|---------------|
| `general_linux/` | the guides above, for any Linux PC |
| `parkee/` | guides for PARKEE's applications, plus `profile.md` |
| `_templates/` | `guide.md` and `profile.md` to copy (not loaded) |

To add a guide, copy `_templates/guide.md` into the right folder, one file per symptom. Put the
exact error messages, service names, log paths and ports on the `Keywords:` line: Saru finds
guides by those words. Keep a guide under about 2,600 characters, because Saru reads no further.

An application folder can also have a `profile.md`: one page about the application (services,
ports, logs, what healthy looks like). Saru reads every profile at the start of each session,
so it knows the application before you ask. `/snapshot` shows it.

### How to troubleshoot (with or without Saru)

1. **Say exactly what happens**, since when, and what changed (an update, new hardware, a setting).
2. **Read the errors:** `journalctl -b -p err --no-pager | tail -n 40` and `sudo dmesg -T | tail -n 40`.
   Error messages are usually precise; take them literally.
3. **Check the boring things first:** is the disk full (`df -h`)? Is the clock right (`timedatectl`)?
   Does the internet work (`ping -c 3 1.1.1.1`)?
4. **Test one idea at a time** with a read-only check, then **change one thing at a time**, with a backup.
5. **Confirm the fix** by repeating what failed, then save a `/report`.

For the full method, sanity checks and symptom checklists: `/guide how to troubleshoot`.

### Reports

Type `/report` at the end of a session. Saru writes a plain-language summary (problem, what
was checked, cause, what was changed, what's left to do) plus a table of every command run, and
saves it in `saru/reports/` on the stick. It's handy to keep or to give to the PC's owner.

### Answering Saru's requests

When Saru wants to run a command, it shows the command and waits for you:

```
saru> Let me check whether the wireless driver loaded.
  Saru wants to run:
    $ journalctl -b -k --no-pager | grep -iE 'wlan|wifi|iwlwifi|firmware' | tail -n 30
  Run it? [y] yes, [n] skip, [e] edit, [q] quit:
```

| You type | Effect                                          |
|----------|-------------------------------------------------|
| `y`      | runs a safe, read-only check                    |
| `yes`    | runs a command that changes the system          |
| `delete` | runs a command that deletes or overwrites data  |
| Enter    | skips it; nothing runs                          |
| `e`      | edit the command first                          |
| `q`      | quit Saru                                      |

### Things you can ask

- my wifi stopped working after an update
- the disk is full, what is using the space?
- the PC is slow, what is eating CPU or memory?
- why did this boot take so long?
- a service failed to start, how do I fix it?
- is my disk healthy?
- I can't install updates, apt/dnf shows errors
- no sound, or the screen resolution is wrong

### Handy checks you can run yourself

| Command | Shows |
|---------|-------|
| `/run df -h` | disk space |
| `/run free -h` | memory |
| `/run systemctl --failed --no-pager` | failed services |
| `/run journalctl -b -p err --no-pager \| tail -n 30` | errors this boot |
| `/run ip -br addr` | network addresses |
| `/run ping -c 3 1.1.1.1` | whether the internet is reachable |
| `/run lsblk -f` | disks and partitions |
| `/run du -xh / 2>/dev/null \| sort -h \| tail -n 15` | biggest folders |
| `/run ps aux --sort=-%cpu \| head` | busiest programs |
| `/run systemd-analyze blame \| head -n 15` | slow boot services |

## 3. Guardrails: Saru always asks first

Saru never runs anything on its own. Before any command runs, whether Saru suggests it or
you type it with `/run`, it is sorted into one of four levels. The more dangerous the
command, the more deliberately you have to approve it.

| Level | Examples | To approve |
|-------|----------|------------|
| **Safe** (read-only) | `df -h`, `journalctl -b`, `lsblk`, `cat /etc/fstab` | type `y` |
| **Changes the system** | `sudo ...`, installing packages, restarting services, `mount`, editing files with `sed -i`, `cp`/`mv`, network or firewall changes, downloads, GRUB/initramfs | type the full word `yes` |
| **Deletes or overwrites data** | `rm`, `find -delete`, uninstalling packages, `dd`, `mkfs`, partitioning, `> file`, `tee file`, `git reset --hard`, `crontab -r`, clearing logs | type the full word `delete` |
| **Blocked** | `rm -rf /`, `rm -rf ~`, `rm -rf /etc` (or any system folder), `chmod -R ... /`, writing straight to a disk with `> /dev/sda`, fork bombs | **cannot be run from Saru at all** |

More rules:

- **Before every delete, Saru warns you in red**, says what the command will remove, and
  reminds you to have a backup. Answering `y` or `yes` is not enough; you have to type `delete`.
- **Pressing Enter on its own, or anything Saru doesn't understand, skips the command.**
  Nothing runs by accident.
- **`e` lets you edit a command before it runs.** The edited command is checked again from scratch.
- **Hidden commands are flagged.** `eval`, `base64 -d`, `bash -c` and piping a download into
  a shell all need `yes`, because the check can't see what they will do.
- **Saru is told to prefer reversible fixes**: back up a config file before editing it,
  disable a service rather than remove it, move files to a backup folder rather than delete them.
- **If a command is blocked**, Saru is told not to work around it and to suggest a safer approach.
- **Every decision is logged.** Each approval, skip and block is written to the session log,
  with the exact command and, for a block, the reason.
- **Only debugging tools get installed.** When a check needs a tool the PC lacks, Saru names
  the Ubuntu package (it looks it up offline) and installs it with `sudo apt install` only
  when the PC is online and you approve. Offline, it uses a built-in alternative and tells you
  what to install later. Other software is recommended, never installed by Saru.

### Session logs

Saru keeps a log for every PC it is used on, in `saru/logs/<maker-model>-<id>/` on the stick,
for example `saru/logs/LENOVO-ThinkPad-X1-Carbon-3f9a0c12de/`. The id comes from the PC's
built-in network cards, so the same PC keeps its folder even when started from the rescue system.

Each log has the session details (Saru type A or B, PC, user, brain, time), the system snapshot, what you typed,
Saru's full replies with its reasons, every approval, skip and block, and the full output of
every command. Each PC's folder is kept to 1 GB: past that, Saru keeps logging and deletes
that PC's oldest log files. Change the limit with `SARU_LOG_LIMIT_MB`.

The checks deliberately err on the side of asking: a false alarm costs you one word, while
a missed one could cost you your data. Guardrails reduce mistakes but can't catch everything,
so still read each command before you approve it.

## 4. Rescue mode: a PC that won't boot

The stick can start a PC by itself, using the Ubuntu 26.04 live system stored on it.
Use this when Linux crashes, freezes at startup, shows a black screen, drops to
`grub rescue>`, or won't boot at all. The rescue system starts 64-bit Intel and AMD PCs,
not ARM ones.

1. Plug the stick into the broken PC and turn it on.
2. Open the boot menu straight away. The key is usually **F12**, **F11**, **F8** or **Esc**,
   depending on the PC maker; the screen often shows it briefly.
3. Choose the USB stick. A menu appears listing `ubuntu-26.04.1-desktop-amd64.iso`; select it
   and choose the normal boot option.
4. When Ubuntu starts, choose **Try Ubuntu** (not Install). Nothing is changed on the PC's disk.
5. Open a terminal (Ctrl+Alt+T) and run:

   ```bash
   bash /media/*/Ventoy/saru/start.sh
   ```

6. Saru notices it's running from the rescue USB. Type **`/rescue`** and Saru:
   - finds the PC's installed Linux on its internal disks, and if there's more than one
     it asks which. Encrypted disks are supported: **you** type the disk passphrase and
     Saru never sees it.
   - opens it **read-only**. Nothing on the PC's disk is written, not even a journal replay.
   - reads why it failed: errors from its last boots, its kernels, its `/etc/fstab`, recent
     software updates and disk space. It then explains the likely cause.
7. To fix it, type **`/rescue repair`**. Saru opens the system read-write and connects it so
   repair tools (GRUB, initramfs, the package manager) run inside it. Every repair command still
   needs your approval, and file changes can be reversed with `/undo`.
8. When you're done, type **`/rescue off`** to close everything safely, then restart the PC
   without the stick.

`/rescue status` shows what is open. Each `/rescue` step lists its exact commands and waits for
your approval before running them.

### If the boot menu doesn't show the stick

- Look in the PC's firmware settings (often F2 or Del at power-on) for "Secure Boot". If the
  stick's menu says the image is not trusted, follow its on-screen "Enroll key" steps once,
  or turn Secure Boot off temporarily.
- Try a different USB port, preferably one directly on the PC rather than a hub.

## 5. Settings

Set these before the start command, for example `SARU_THREADS=4 bash .../start.sh`.

| Setting | Default | What it does |
|---------|---------|--------------|
| `SARU_MODEL` | the largest brain that fits in RAM | `.../saru/models/saru-small.gguf` or `saru-large.gguf` |
| `SARU_CTX` | `8192` | how much of the conversation Saru remembers |
| `SARU_THREADS` | all cores | CPU threads Saru uses |
| `SARU_PORT` | `8080` | local port for Saru's engine |
| `SARU_GPU` | on when an NVIDIA or AMD card is found | set to `0` to always use the CPU |
| `SARU_LOG_LIMIT_MB` | `1024` | log space kept per PC; the oldest logs are deleted past it |

**Graphics cards:** Saru tries to use an NVIDIA or AMD card automatically, which makes replies
much faster. It needs the card's driver installed. When the card can't be used, Saru says so
at startup and runs on the CPU instead.
The Ubuntu rescue system uses open-source drivers, so in rescue mode Saru usually runs on the CPU.

## 6. Troubleshooting

- **"could not run saru-engine"**: some distros let WINE intercept the engine.
  Run `sudo sh -c 'echo -1 > /proc/sys/fs/binfmt_misc/status'` for this session, then try again.
- **Very slow replies**: use the small brain (`SARU_MODEL=.../saru/models/saru-small.gguf`) or
  close other programs. Expect 3–10 words a second on a typical laptop CPU.
- **Port 8080 already in use**: `SARU_PORT=8099 bash start.sh`.
- **"python3 is required"**: almost every distro ships Python 3. On a minimal install,
  install it with your package manager first.

## 7. Safety notes

- The AI can be wrong. Read each command before approving it, especially red ones.
- Back up important data before letting it change disks, the bootloader or packages.
- Everything runs locally, so nothing is sent off the machine. Session logs, backups and reports
  are saved in `saru/logs/`, `saru/backups/` and `saru/reports/` on the stick. Logs hold the
  full output of every command, up to 1 GB per PC, so leave room on the stick for them. They may contain
  hostnames, usernames, paths and copies of settings files from that PC, so clear them before
  giving the stick to someone else.

---

Saru USB was created by **Wilson Sumanang**.
