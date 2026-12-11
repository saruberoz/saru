"""lib/gguf_rename.py: makers' names leave a brain's metadata; what the engine reads stays the same."""

import os
import shutil
import struct
import sys
import tempfile
import unittest

sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "lib"))
import gguf_rename as g  # noqa: E402

TEMPLATE = ("{#- Template: Google Gemma 4 Canonical Chat Template -#}\n"
            "{%- set default_system_message = 'You are Ministral-3-3B, created by Mistral AI.' %}\n"
            "{#- keep: renders each message -#}{%- for m in messages %}{{ m.content }}{% endfor %}")


def write_gguf(path, kvs, data=b"\x01\x02\x03\x04" * 8, align=32):
    head = struct.pack("<4sIQQ", b"GGUF", 3, 1, len(kvs))
    for key, kind, value in kvs:
        head += g.pack_text(key) + struct.pack("<I", kind) + g.pack_value(kind, value)
    head += g.pack_text("blk.0.weight") + struct.pack("<I", 1) + struct.pack("<Q", len(data)) + struct.pack("<IQ", 0, 0)
    head += b"\0" * ((-len(head)) % align)
    with open(path, "wb") as fh:
        fh.write(head + data)


def read_gguf(path):
    with open(path, "rb") as fh:
        r = g.Reader(fh)
        assert r.raw(4) == b"GGUF"
        r.num("I")
        tensors, count = r.num("Q"), r.num("Q")
        kvs = {}
        for _ in range(count):
            key = r.text()
            kind = r.num("I")
            kvs[key] = r.value(kind)
        names = []
        for _ in range(tensors):
            names.append(r.text())
            r.raw(8 * r.num("I") + 12)
        start = -(-fh.tell() // 32) * 32
        fh.seek(start)
        return kvs, names, fh.read()


class TestRename(unittest.TestCase):
    def setUp(self):
        self.d = tempfile.mkdtemp()
        self.addCleanup(shutil.rmtree, self.d)
        self.src = os.path.join(self.d, "in.gguf")
        self.dest = os.path.join(self.d, "out.gguf")
        write_gguf(self.src, [
            ("general.architecture", g.STRING, "gemma4"),
            ("general.name", g.STRING, "Gemma 4 E2B It"),
            ("general.base_model.0.organization", g.STRING, "Google"),
            ("general.tags", g.ARRAY, (g.STRING, ["any-to-any"])),
            ("general.license", g.STRING, "apache-2.0"),
            ("gemma4.block_count", 4, 35),
            ("tokenizer.ggml.model", g.STRING, "gemma4"),
            ("tokenizer.ggml.tokens", g.ARRAY, (g.STRING, ["<pad>", "Google", "hello"])),
            ("tokenizer.chat_template", g.STRING, TEMPLATE),
            ("quantize.imatrix.file", g.STRING, "/models_out/Ministral-imatrix.gguf"),
        ])
        g.rename(self.src, self.dest, "Saru small")

    def test_names_and_makers_are_gone(self):
        kvs, _, _ = read_gguf(self.dest)
        self.assertEqual(kvs["general.name"], "Saru small")
        for key in ("general.base_model.0.organization", "general.tags", "quantize.imatrix.file"):
            self.assertNotIn(key, kvs)
        self.assertNotRegex(kvs["tokenizer.chat_template"], "(?i)google|gemma|mistral")

    def test_what_the_engine_reads_is_unchanged(self):
        before, names_before, data_before = read_gguf(self.src)
        after, names_after, data_after = read_gguf(self.dest)
        for key in ("general.architecture", "general.license", "gemma4.block_count",
                    "tokenizer.ggml.model", "tokenizer.ggml.tokens"):
            self.assertEqual(after[key], before[key], key)
        self.assertEqual((names_after, data_after), (names_before, data_before))

    def test_template_keeps_its_markers_and_logic(self):
        tpl = read_gguf(self.dest)[0]["tokenizer.chat_template"]
        self.assertTrue(tpl.startswith("{#- -#}\n"))
        self.assertIn("{#- keep: renders each message -#}", tpl)
        self.assertIn("'%s'" % g.DEFAULT_MESSAGE, tpl)
        self.assertIn("{%- for m in messages %}{{ m.content }}{% endfor %}", tpl)

    def test_same_output_every_time(self):
        again = os.path.join(self.d, "again.gguf")
        g.rename(self.src, again, "Saru small")
        with open(self.dest, "rb") as a, open(again, "rb") as b:
            self.assertEqual(a.read(), b.read())

    def test_fails_when_a_maker_name_would_be_left(self):
        src = os.path.join(self.d, "leaky.gguf")
        write_gguf(src, [("general.architecture", g.STRING, "x"),
                         ("tokenizer.chat_template", g.STRING, "{{ 'Built by Google' }}")])
        with self.assertRaises(ValueError):
            g.rename(src, os.path.join(self.d, "leaky-out.gguf"), "Saru small")


if __name__ == "__main__":
    unittest.main()
