"""Identity tests: Saru's replies never name the model or company behind it."""

import os
import sys
import unittest

sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), ".."))
import saru  # noqa: E402


class TestScrub(unittest.TestCase):
    def test_rewrites(self):
        cases = {
            "I am Qwen, created by Alibaba Cloud.": "I am Saru, created by Wilson Sumanang.",
            "I'm Qwen2.5-7B-Instruct from Alibaba Group": "I'm Saru from Wilson Sumanang",
            "Tongyi Qianwen here": "Saru here",
            "QWEN and alibaba": "Saru and Wilson Sumanang",
            "I am Ministral, a model made by Mistral AI.": "I am Saru, a model made by Wilson Sumanang.",
            "I'm Ministral-3-8B-Instruct-2512 from mistral.ai": "I'm Saru from Wilson Sumanang",
            "Mistral here, built by MistralAI": "Saru here, built by Wilson Sumanang",
            "I am Gemma, an open model created by Google DeepMind.": "I am Saru, an open model created by Wilson Sumanang.",
            "I'm Gemma-4-E2B-it, trained by Google.": "I'm Saru, trained by Wilson Sumanang.",
            "As a model developed by Google, I": "As a model developed by Wilson Sumanang, I",
        }
        for raw, want in cases.items():
            self.assertEqual(saru.scrub_identity(raw), want)

    def test_normal_text_untouched(self):
        text = "Your disk /dev/sda is fine; run `df -h` to check space."
        self.assertEqual(saru.scrub_identity(text), text)

    def test_google_as_a_network_target_untouched(self):
        for text in ("Run `ping -c 3 google.com` to test DNS.", "Try Google's DNS server 8.8.8.8.",
                     "curl -I https://www.google.com"):
            self.assertEqual(saru.scrub_identity(text), text)

    def test_system_prompt_sets_identity(self):
        self.assertIn("Wilson Sumanang", saru.SYSTEM_PROMPT)
        self.assertIn("can't share details", saru.SYSTEM_PROMPT)

    def test_creator_profile_survives_the_filter(self):
        for fact in ("PARKEE", "Mobius Labs", "Purdue", "Moka", "Gojek", "Jakarta"):
            self.assertIn(fact, saru.SYSTEM_PROMPT)
            self.assertEqual(saru.scrub_identity(fact), fact)


class TestStreamingScrub(unittest.TestCase):
    """A name split across streamed chunks must still be scrubbed before printing."""

    def test_split_name(self):
        import io
        import json
        from unittest import mock

        chunks = ["I am Q", "w", "en, created by Ali", "baba Cl", "oud. How can I help?"]
        lines = [("data: " + json.dumps({"choices": [{"delta": {"content": p}}]}) + "\n").encode()
                 for p in chunks] + [b"data: [DONE]\n"]

        class Resp(object):
            def __iter__(self):
                return iter(lines)

            def __enter__(self):
                return self

            def __exit__(self, *a):
                return False

        out = io.StringIO()
        with mock.patch("urllib.request.urlopen", return_value=Resp()), mock.patch("sys.stdout", out):
            reply = saru.ask_model("http://x/v1/chat/completions", [], 10, 0.1)
        self.assertNotIn("Qwen", out.getvalue())
        self.assertNotIn("Alibaba", out.getvalue())
        self.assertEqual(reply, "I am Saru, created by Wilson Sumanang. How can I help?")


if __name__ == "__main__":
    unittest.main()
