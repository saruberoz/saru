# Build a Saru stick

Saru runs on Linux PCs. You can build the stick on a Mac or on Linux. Run three numbered
scripts from this repository, in order, giving each one the stick's folder:

```bash
bash 1-download.sh /Volumes/MYUSB --type a     # 1. download the engine and the brains that fit this stick
bash 2-format-stick.sh /Volumes/MYUSB          # 2. optional: ERASE the stick and format it as exFAT
bash 3-copy-saru.sh /Volumes/MYUSB --type a    # 3. copy Saru onto the stick
```

On Linux the stick is usually at `/media/$USER/MYUSB`, and step 2 needs `sudo`.

1. `1-download.sh` downloads Saru's engine and brains into `media/engine/` and `media/models/a/`
   or `b/` (and Ubuntu into `media/os/`), and checks each file against a pinned checksum. It
   then takes the makers' names out of each brain's metadata, which needs `python3`. It picks
   the brains that fit the stick: both when there's room, otherwise the small one. Or name
   them yourself: `small`, `large` or `both`. It never writes to the stick, and running it
   again skips finished files.
2. `2-format-stick.sh` erases the stick and formats it as exFAT. Run it when the stick is
   FAT32 (as most new sticks are), which can't hold the large brain. It only accepts USB
   disks, and erases nothing until you type the disk's name. Skip it if the stick is already
   exFAT. With `--rescue` (Linux only) it makes a rescue stick instead, which starts a PC
   whose own Linux won't boot: it installs the Ventoy boot menu and Ubuntu. Download those
   first with `bash 1-download.sh /media/$USER/MYUSB --rescue`.
3. `3-copy-saru.sh` copies Saru and the downloaded brains that fit onto the stick. It needs
   no internet, so one download serves many sticks.

For both brains, use a stick of 16 GB or more (32 GB for a rescue stick). Add `--dry-run`
to any step to preview it, or `--share` to step 3 for sticks you give away (adds the
third-party licences).

## Saru A or Saru B

Saru is in an A/B test of two sets of brains: Saru A (small brain 2.1 GB, large 5.2 GB) and
Saru B (small 3.3 GB, large 5.2 GB). Give the same `--type a` or `--type b` to steps 1 and 3;
without it, the stick is Saru A. Each type's downloads go in their own folder
(`media/models/a/`, `media/models/b/`). Step 3 writes the type on the stick, in
`saru/SARU-TYPE.txt` and `START-HERE.txt`, and Saru writes it in every session log and
report. Step 3 with the other type turns a stick into that type, replacing its brains.

## What's on the stick

```
START-HERE.txt                     the quick steps, for anyone who opens the stick
autorun.sh                         asks to start Saru when the stick is plugged in
ubuntu-26.04.1-desktop-amd64.iso   live Ubuntu for rescue mode
saru/
  guidance.md        full guide: using Saru, guardrails, undo, rescue mode, troubleshooting
  start.sh           launcher: starts Saru's AI engine, then Saru
  saru.py            the assistant (Python 3, no installs needed)
  saru_rescue.py     rescue mode: finds, opens and repairs the PC's installed Linux
  saru_undo.py       backups and /undo
  saru_knowledge.py  finds the right fix guide
  SARU-TYPE.txt      Saru A or Saru B
  knowledge/         offline fix guides: general_linux/ (45 guides), one folder per application
  bin/               Saru's AI engine
  models/            Saru's AI brains (small and large)
  logs/  backups/  reports/   session records, undo backups and /report summaries
```

The build instructions (this file and `README.md`) stay off the stick.

## Tests

```bash
python3 -m unittest discover -s tests
shellcheck 1-download.sh 2-format-stick.sh 3-copy-saru.sh autorun.sh
```

Two undo tests fail on macOS only, because `/etc` is a symlink there. CI on Linux is the
reference.
