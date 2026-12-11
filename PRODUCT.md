# Saru: product context

Read this before changing Saru. It says who Saru is for, what it promises, and what it
deliberately does not do. A change that breaks a promise here needs the owner's agreement first.

## Who it is for

Operations and technical support teams who are not Linux experts. They use Saru to give
first aid to Ubuntu and other Linux PCs, and to the applications on them, at sites with no
internet. Saru explains each step in plain words, so the person at the PC learns what is
wrong and can fix it, or can hand over a clear report to an expert.

## Promises

- **Works offline.** The AI runs on the PC's own CPU or graphics card. Nothing is sent anywhere.
- **Installs nothing, except debugging tools.** Saru runs from the stick. When a check needs
  a Linux debugging tool the PC lacks, Saru names the package and installs it with `apt`
  only when the PC is online and the user approves. Other software is recommended, never
  installed.
- **Always asks first.** Every command needs the user's approval. Deleting data needs the
  word `delete`, and the most dangerous commands are blocked.
- **Keeps a record of every PC.** Each PC gets its own log folder on the stick with every
  action, command, full output and Saru's reasons, kept to 1 GB per PC. Past that, the
  oldest logs are deleted and logging continues.
- **Starts on plug-in where Linux allows it.** On Ubuntu's desktop, plugging in the stick
  asks whether to run Saru. Elsewhere it starts with one command.

## Platforms

- **Saru runs on Linux only.** Rescue mode (booting a PC
  that won't start) works on 64-bit Intel and AMD PCs only.
- **Sticks are built on a Mac, Linux, or Windows with WSL**, using `1-download.sh`,
  `2-format-stick.sh` and `3-copy-saru.sh`. Building a stick is not running Saru: do not add
  macOS or Windows support to Saru itself.

## Constraints

- **Nothing on a stick says what Saru runs on or how it is built.** No brain, maker or
  engine names, and no build instructions: the README and BUILD.md stay off the stick, and the brands
  Saru's identity filter hides are stored encoded. `tests/test_stick_files.py` enforces this.
  Step 1 takes the makers' names out of each brain's metadata (`lib/gguf_rename.py`). What
  can't change: the engine's own name inside its program file, and the architecture name
  and vocabulary inside each brain, which the engine needs to load it.
  Only the licences that `--share` adds name the components, because giving sticks away
  requires them.
- **Every component's licence must allow giving sticks away or selling them.** Today that
  means MIT (Saru), Apache 2.0 (llamafile, the Ministral and Gemma brains), GPL (Ventoy) and Ubuntu's
  licences. A brain with use restrictions that must be passed on is not acceptable.
- **Target PCs have about 4 GB of free memory** (7 GB for the large brain).
- **Stick sizes:** 8 GB for the small brain, 16 GB for both brains, 32 GB for a rescue
  stick. Leave room for logs: up to 1 GB per PC.

## Not planned

- Running Saru on macOS or Windows.
- Starting without asking. Linux deliberately never runs software from a USB stick
  silently, and Saru will not work around that.
- A cloud or online AI fallback.

## Choices already made

- **Brains: an A/B test in the field.** Each stick is one type, chosen when it is built
  (`--type a|b`), and every log and report says which type answered:
  - **Type A, Ministral 3 3B and 8B Instruct (Q4_K_M).** Picked on 21 Nov 2026 from 8 brains
    benchmarked with `bench/brain_bench.py`.
  - **Type B, Gemma 4 E2B and E4B (Google's q4_0 builds).** Benchmarked on 11 Dec 2026
    (`bench/results-gemma4-2026-12-11.json`): with guides, 37/39 and 36/39 against type A's
    36/39 and 35/39, replies about twice as fast on a CPU, similar memory.

  Both are Apache 2.0. Benchmark any new brain with the same script before adding a type.
- **Engine: llamafile.** One file that runs on most Linux PCs, with no install.
- **Rescue: Ventoy with Ubuntu 26.04.** One stick holds both Saru and a bootable Ubuntu.
- **Stick format: exFAT.** FAT32 can't hold files over 4 GB, so a FAT32 stick gets the
  small brain only.
- **Name: Saru.** Renamed from Willy in December 2026. The GitHub repository is still
  `saruberoz/willy`.
