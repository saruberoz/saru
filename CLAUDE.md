# Saru

Read [PRODUCT.md](PRODUCT.md) first: who Saru is for, its promises, platforms and non-goals.
Saru runs on Linux only; the numbered scripts build sticks on a Mac, Linux or WSL.

Fix guides: `knowledge/general_linux/` for any Linux PC, `knowledge/<app>/` per application
(`profile.md` there is always given to Saru), `knowledge/_templates/` to copy. PARKEE's guides
in `knowledge/parkee/` are git-ignored on purpose: the repository is public.

Nothing copied onto a stick may name the brains, their makers or the build tools
(`tests/test_stick_files.py`). Name them only in `lib/common.sh`, PRODUCT.md and `bench/`.

Tests: `python3 -m unittest discover -s tests`. Two undo tests fail on macOS only (`/etc` is a
symlink there); CI on Linux is the reference. Lint shell scripts with `shellcheck`.

Never format a disk, download the brains or Ubuntu, or delete files on a USB stick unless the
owner asks in this session.
