# Saru: an offline AI troubleshooter for Linux

[![tests](https://github.com/saruberoz/willy/actions/workflows/tests.yml/badge.svg)](https://github.com/saruberoz/willy/actions/workflows/tests.yml)

*Created by Wilson Sumanang.*

Saru is an AI assistant that lives on a USB stick. Plug it into a Linux PC and describe
what's wrong in plain words. Saru looks into the system, asks to run diagnostic commands,
and explains the cause and how to fix it.

```
you (? for help)> wifi stopped working after the last update

saru> Let me check whether the wireless driver loaded.
  Saru wants to run:
    $ journalctl -b -k --no-pager | grep -iE 'wlan|wifi|iwlwifi|firmware' | tail -n 30
  Run it? [y] yes, [n] skip, [e] edit, [q] quit:
```

## Highlights

- **Works offline.** Saru's AI runs on the PC's own CPU, so nothing is sent anywhere.
- **Nothing to install.** Everything Saru needs is on the stick.
- **Always asks first.** Every command needs your approval. Deleting data requires typing
  `delete`, and the most dangerous commands are blocked entirely.
- **Fits the PC.** Saru uses its large brain when there's enough memory and its small
  brain on older machines.
- **Rescue mode built in.** The stick can start a broken PC with Ubuntu 26.04. Type `/rescue`
  and Saru finds the PC's own Linux, opens it read-only and reads why it failed.
- **Undo.** Saru backs up the files a fix will touch, and `/undo` puts them back exactly.
- **Offline fix guides.** 45 proven guides, from Wi-Fi and full disks to GRUB, kernel panics,
  firewalls, crashes and performance triage, steer Saru to tested fixes instead of guesses.
  Read them yourself with `/guides`.
- **Reports.** `/report` saves a one-page summary of the problem, the cause and the fix.
- **Starts on plug-in.** On Ubuntu, plugging in the stick asks whether to run Saru.
- **Keeps a record of every PC.** Each PC gets its own log folder on the stick with every
  command, its full output and Saru's reasons, kept to 1 GB per PC (oldest deleted first).

## Quick start

Plug in the stick. On Ubuntu, choose **Run** when asked. Otherwise open a terminal
(Ctrl+Alt+T) and run:

```bash
bash /media/$USER/*/saru/start.sh
```

Type `?` inside Saru for help.

## Learn more

- **[guidance.md](guidance.md)**: using Saru, chat commands, guardrails, rescue mode,
  settings and troubleshooting.
- **[BUILD.md](BUILD.md)**: building a Saru stick.
- **[knowledge/README.md](knowledge/README.md)**: adding fix guides and application profiles.

## License

Saru's code is released under the [MIT License](LICENSE). © 2026 Wilson Sumanang.

The AI brains, the engine, Ventoy and Ubuntu are not part of this repository. They are
separate projects with their own licences, downloaded when a stick is built.
