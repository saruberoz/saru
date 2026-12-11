"""Nothing Saru puts on a USB stick may name the brains, their makers or how Saru is built."""

import glob
import os
import re
import unittest

ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..")
# The text files 3-copy-saru.sh puts on a stick (the licences only go on with --share).
STICK_FILES = (["saru.py", "saru_rescue.py", "saru_undo.py", "saru_knowledge.py", "start.sh",
                "autorun.sh", "guidance.md", "3-copy-saru.sh"]
               + [os.path.relpath(p, ROOT) for p in glob.glob(os.path.join(ROOT, "knowledge", "**", "*.md"),
                                                          recursive=True)])
NAMES = re.compile(r"mistral|ministral|gemma|deepmind|google|qwen|alibaba|tongyi|llamafile|llama\.cpp|"
                   r"hugging ?face|bartowski|openai|mozilla|brain_bench|1-download", re.I)


class TestStickFiles(unittest.TestCase):
    def test_no_brain_or_build_names(self):
        for rel in STICK_FILES:
            with open(os.path.join(ROOT, rel), encoding="utf-8") as fh:
                for n, line in enumerate(fh, 1):
                    # 3-copy-saru.sh itself stays on the computer; check only what it writes.
                    if rel == "3-copy-saru.sh" and not line.lstrip().startswith(("echo", "printf", "SARU", "Saru")):
                        continue
                    with self.subTest(file=rel, line=n):
                        self.assertIsNone(NAMES.search(line), line.strip())

    def test_build_docs_are_not_copied_to_the_stick(self):
        with open(os.path.join(ROOT, "3-copy-saru.sh"), encoding="utf-8") as fh:
            script = fh.read()
        copy = re.search(r'run cp "\$SRC/saru.py"[^\n]*\n[^\n]*', script).group(0)
        for doc in ("README.md", "BUILD.md"):
            self.assertNotIn(doc, copy)


if __name__ == "__main__":
    unittest.main()
