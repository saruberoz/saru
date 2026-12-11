# Third-party notices

Saru (`saru.py`, `saru_rescue.py`, `saru_undo.py`, `start.sh`, `autorun.sh`, `1-download.sh`, `2-format-stick.sh`, `3-copy-saru.sh`) is
© 2026 Wilson Sumanang, released under the MIT License (see `LICENSE` in the repository).

A Saru USB stick also carries the following separate works, unmodified, under their own licences:

| On the stick | Component | Licence | Source |
|--------------|-----------|---------|--------|
| `saru/bin/saru-engine` | llamafile 0.10.6 (Mozilla.ai), which includes llama.cpp (MIT) and Cosmopolitan Libc (ISC) | Apache License 2.0 (`engine-LICENSE.txt`, `Apache-2.0.txt`) | https://github.com/mozilla-ai/llamafile |
| `saru/models/saru-large.gguf` (type A sticks) | Ministral 3 8B Instruct 2512 by Mistral AI; GGUF Q4_K_M conversion by bartowski | Apache License 2.0 (`Apache-2.0.txt`) | https://huggingface.co/mistralai/Ministral-3-8B-Instruct-2512 |
| `saru/models/saru-small.gguf` (type A sticks) | Ministral 3 3B Instruct 2512 by Mistral AI; GGUF Q4_K_M conversion by bartowski | Apache License 2.0 (`Apache-2.0.txt`) | https://huggingface.co/mistralai/Ministral-3-3B-Instruct-2512 |
| `saru/models/saru-large.gguf` (type B sticks) | Gemma 4 E4B instruction-tuned by Google, q4_0 GGUF by Google | Apache License 2.0 (`Apache-2.0.txt`) | https://huggingface.co/google/gemma-4-E4B-it-qat-q4_0-gguf |
| `saru/models/saru-small.gguf` (type B sticks) | Gemma 4 E2B instruction-tuned by Google, q4_0 GGUF by Google | Apache License 2.0 (`Apache-2.0.txt`) | https://huggingface.co/google/gemma-4-E2B-it-qat-q4_0-gguf |
| Boot menu (hidden VTOYEFI partition) | Ventoy 1.1.18 | GNU GPL v3 | https://github.com/ventoy/Ventoy |
| `ubuntu-26.04.1-desktop-amd64.iso` | Ubuntu 26.04.1 LTS, Canonical Ltd. | Various free software licences; redistributed unmodified | https://ubuntu.com/legal/intellectual-property-policy |

Ubuntu is a registered trademark of Canonical Ltd. Saru is not affiliated with or endorsed
by Canonical, Mozilla, Mistral AI, Google or the Ventoy project.

All bundled components allow commercial redistribution under the terms above.
