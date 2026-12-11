#!/usr/bin/env python3
"""Copy a brain (.gguf file) with its maker's names taken out of its metadata.

    python3 lib/gguf_rename.py SOURCE.gguf DEST.gguf "Saru small"

Used by 1-download.sh, on the computer that builds sticks; never copied to a stick.
Keeps what the engine needs (the architecture, tokenizer and weights, byte for byte)
and removes the rest of general.*: names, makers, links, tags. In the chat template,
comments that name a maker are emptied (their markers stay, so the prompt the engine
builds is unchanged) and a built-in default system message becomes Saru's. Fails if
any maker's name is left outside the architecture name and the vocabulary.

Standard library only. The output is the same every time, so its checksum can be pinned.
Created by Wilson Sumanang.
"""

import re
import struct
import sys

MAKERS = re.compile(r"mistral|ministral|gemma|google|deepmind|qwen|alibaba|meta\s+ai|llama|"
                    r"hugging\s*face|bartowski|unsloth", re.I)
KEEP_GENERAL = {"general.architecture", "general.type", "general.size_label", "general.license",
                "general.quantization_version", "general.file_type", "general.alignment"}
# Vocabulary entries are words the brain knows, and the tokenizer's type (which can be
# called "llama") tells the engine how to read them: they stay as they are.
VOCABULARY = {"tokenizer.ggml.tokens", "tokenizer.ggml.merges", "tokenizer.ggml.model", "tokenizer.ggml.pre"}
DEFAULT_MESSAGE = "You are Saru, an offline Linux troubleshooting assistant created by Wilson Sumanang."
STRING, ARRAY = 8, 9
FIXED = {0: "B", 1: "b", 2: "H", 3: "h", 4: "I", 5: "i", 6: "f", 7: "?", 10: "Q", 11: "q", 12: "d"}


class Reader(object):
    def __init__(self, fh):
        self.fh = fh

    def raw(self, n):
        data = self.fh.read(n)
        if len(data) != n:
            raise ValueError("file ends early: not a complete .gguf file")
        return data

    def num(self, fmt):
        return struct.unpack("<" + fmt, self.raw(struct.calcsize("<" + fmt)))[0]

    def text(self):
        return self.raw(self.num("Q")).decode("utf-8")

    def value(self, kind):
        if kind == STRING:
            return self.text()
        if kind == ARRAY:
            item, count = self.num("I"), self.num("Q")
            return (item, [self.value(item) for _ in range(count)])
        return self.num(FIXED[kind])


def pack_text(s):
    data = s.encode("utf-8")
    return struct.pack("<Q", len(data)) + data


def pack_value(kind, value):
    if kind == STRING:
        return pack_text(value)
    if kind == ARRAY:
        item, items = value
        return struct.pack("<IQ", item, len(items)) + b"".join(pack_value(item, v) for v in items)
    return struct.pack("<" + FIXED[kind], value)


def clean_template(tpl):
    def comment(m):
        open_, body, close = m.group(1), m.group(2), m.group(3)
        return open_ + (" " if MAKERS.search(body) else body) + close
    tpl = re.sub(r"(\{#-?)(.*?)(-?#\})", comment, tpl, flags=re.S)

    def default(m):
        return m.group(1) + (DEFAULT_MESSAGE if MAKERS.search(m.group(2)) else m.group(2)) + m.group(3)
    return re.sub(r"(set\s+default_system_message\s*=\s*')((?:[^'\\]|\\.)*)(')", default, tpl, flags=re.S)


def rename(src, dest, name):
    with open(src, "rb") as fh:
        r = Reader(fh)
        if r.raw(4) != b"GGUF":
            raise ValueError("%s is not a .gguf file" % src)
        version, tensors, count = r.num("I"), r.num("Q"), r.num("Q")
        if version < 2:
            raise ValueError("gguf version %d is too old" % version)
        kvs = []
        for _ in range(count):
            key = r.text()
            kind = r.num("I")
            kvs.append((key, kind, r.value(kind)))
        info_start = fh.tell()
        for _ in range(tensors):  # name, dimensions, type, offset: copied unchanged
            r.text()
            dims = r.num("I")
            r.raw(8 * dims + 4 + 8)
        info_end = fh.tell()
        fh.seek(info_start)
        tensor_info = fh.read(info_end - info_start)

        align = next((v for k, _, v in kvs if k == "general.alignment"), 32)
        data_start = -(-info_end // align) * align

        arch = next(v for k, _, v in kvs if k == "general.architecture")
        out = []
        for key, kind, value in kvs:
            if key.startswith("general.") and key not in KEEP_GENERAL and not key.startswith("general.sampling."):
                continue
            if key.startswith("quantize.imatrix."):
                continue
            if key == "tokenizer.chat_template":
                value = clean_template(value)
            out.append((key, kind, value))
        out.insert(1, ("general.name", STRING, name))

        for key, kind, value in out:
            if key in VOCABULARY or key.startswith(arch + ".") or value == arch:
                continue
            values = value[1] if kind == ARRAY else [value]
            for v in values:
                if isinstance(v, str) and MAKERS.search(v):
                    raise ValueError("%s still names a maker in %s: %r" % (src, key, MAKERS.search(v).group(0)))

        header = struct.pack("<4sIQQ", b"GGUF", version, tensors, len(out))
        header += b"".join(pack_text(k) + struct.pack("<I", kind) + pack_value(kind, v) for k, kind, v in out)
        header += tensor_info
        header += b"\0" * ((-len(header)) % align)

        fh.seek(data_start)
        with open(dest, "wb") as outfh:
            outfh.write(header)
            while True:
                chunk = fh.read(1 << 24)
                if not chunk:
                    break
                outfh.write(chunk)


def main(argv):
    if len(argv) != 4:
        sys.exit(__doc__.strip().splitlines()[2].strip())
    try:
        rename(argv[1], argv[2], argv[3])
    except (OSError, ValueError, KeyError, StopIteration) as exc:
        sys.exit("error: %s" % exc)


if __name__ == "__main__":
    main(sys.argv)
