"""Session log tests: one folder per PC, full detail, and rollover at the size limit."""

import os
import shutil
import sys
import tempfile
import unittest

sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), ".."))
import saru  # noqa: E402


def folder_bytes(path):
    return sum(os.path.getsize(os.path.join(path, f)) for f in os.listdir(path))


class TestPcFolder(unittest.TestCase):
    def setUp(self):
        self.sys = tempfile.mkdtemp()
        self.addCleanup(shutil.rmtree, self.sys)

    def fake_nic(self, name, mac, usb=False):
        nic = os.path.join(self.sys, "class", "net", name)
        os.makedirs(nic)
        with open(os.path.join(nic, "address"), "w") as fh:
            fh.write(mac + "\n")
        dev = os.path.join(self.sys, "devices", "usb1" if usb else "pci0000:00", name)
        os.makedirs(dev)
        os.symlink(dev, os.path.join(nic, "device"))

    def fake_dmi(self, vendor, product):
        dmi = os.path.join(self.sys, "class", "dmi", "id")
        os.makedirs(dmi)
        for name, value in (("sys_vendor", vendor), ("product_name", product)):
            with open(os.path.join(dmi, name), "w") as fh:
                fh.write(value + "\n")

    def test_same_hardware_same_folder_and_named_after_the_model(self):
        self.fake_nic("enp3s0", "aa:bb:cc:00:11:22")
        self.fake_dmi("LENOVO", "ThinkPad X1 Carbon")
        first = saru.pc_folder_name(self.sys, machine_id_file="/nonexistent")
        self.assertEqual(first, saru.pc_folder_name(self.sys, machine_id_file="/nonexistent"))
        self.assertTrue(first.startswith("LENOVO-ThinkPad-X1-Carbon-"), first)
        self.assertNotIn("aa:bb", first)

    def test_usb_network_adapters_do_not_change_the_folder(self):
        self.fake_nic("enp3s0", "aa:bb:cc:00:11:22")
        before = saru.pc_folder_name(self.sys, machine_id_file="/nonexistent")
        self.fake_nic("enx001122", "de:ad:be:ef:00:01", usb=True)
        self.assertEqual(before, saru.pc_folder_name(self.sys, machine_id_file="/nonexistent"))

    def test_different_hardware_different_folder(self):
        self.fake_nic("enp3s0", "aa:bb:cc:00:11:22")
        a = saru.pc_folder_name(self.sys, machine_id_file="/nonexistent")
        other = tempfile.mkdtemp()
        self.addCleanup(shutil.rmtree, other)
        self.sys = other
        self.fake_nic("enp3s0", "aa:bb:cc:00:11:99")
        self.assertNotEqual(a, saru.pc_folder_name(self.sys, machine_id_file="/nonexistent"))

    def test_falls_back_to_machine_id(self):
        mid = os.path.join(self.sys, "machine-id")
        with open(mid, "w") as fh:
            fh.write("0123456789abcdef\n")
        name = saru.pc_folder_name(self.sys, machine_id_file=mid)
        self.assertTrue(name.startswith("pc-"), name)
        self.assertNotIn("0123456789abcdef", name)


class TestLogRollover(unittest.TestCase):
    def setUp(self):
        self.base = tempfile.mkdtemp()
        self.addCleanup(shutil.rmtree, self.base)

    def test_logs_go_in_the_pc_folder(self):
        log = saru.Log(self.base, "PC-1", limit_bytes=10000)
        self.addCleanup(log.close)
        log.write("command", "$ uname -a")
        self.assertEqual(os.path.dirname(log.path), os.path.join(self.base, "PC-1"))
        with open(log.path, encoding="utf-8") as fh:
            self.assertIn("$ uname -a", fh.read())

    def test_keeps_logging_past_the_limit_and_deletes_oldest(self):
        folder = os.path.join(self.base, "PC-1")
        os.makedirs(folder)
        for i in range(3):
            with open(os.path.join(folder, "saru-2026010%d-000000.md" % (i + 1)), "w") as fh:
                fh.write("x" * 3000)
        log = saru.Log(self.base, "PC-1", limit_bytes=10000)
        self.addCleanup(log.close)
        for _ in range(20):
            log.write("command", "y" * 500)
        self.assertLessEqual(folder_bytes(folder), 10000)
        names = sorted(os.listdir(folder))
        self.assertNotIn("saru-20260101-000000.md", names)
        with open(os.path.join(folder, names[-1]), encoding="utf-8") as fh:
            self.assertIn("y" * 500, fh.read())

    def test_a_long_session_rolls_over_its_own_old_parts(self):
        log = saru.Log(self.base, "PC-1", limit_bytes=10000)
        self.addCleanup(log.close)
        for i in range(100):
            log.write("command", "line %d %s" % (i, "z" * 400))
        folder = os.path.join(self.base, "PC-1")
        self.assertLessEqual(folder_bytes(folder), 10000)
        newest = sorted(os.listdir(folder))[-1]
        with open(os.path.join(folder, newest), encoding="utf-8") as fh:
            self.assertIn("line 99 ", fh.read())

    def test_other_pcs_logs_are_never_deleted(self):
        other = os.path.join(self.base, "PC-2")
        os.makedirs(other)
        with open(os.path.join(other, "saru-20200101-000000.md"), "w") as fh:
            fh.write("keep me")
        log = saru.Log(self.base, "PC-1", limit_bytes=5000)
        self.addCleanup(log.close)
        for _ in range(50):
            log.write("command", "w" * 400)
        self.assertEqual(os.listdir(other), ["saru-20200101-000000.md"])


class TestSaruType(unittest.TestCase):
    def test_reads_the_type_written_on_the_stick(self):
        d = tempfile.mkdtemp()
        self.addCleanup(shutil.rmtree, d)
        with open(os.path.join(d, "SARU-TYPE.txt"), "w") as fh:
            fh.write("Saru type: B\n")
        self.assertEqual(saru.saru_type(d), "B")

    def test_unknown_without_a_type_file(self):
        self.assertEqual(saru.saru_type("/nonexistent"), "unknown")


class TestMissingToolHint(unittest.TestCase):
    def test_names_the_package_for_a_missing_command(self):
        tmp = tempfile.mkdtemp()
        self.addCleanup(shutil.rmtree, tmp)
        cnf = os.path.join(tmp, "command-not-found")
        with open(cnf, "w") as fh:
            fh.write("#!/bin/sh\necho \"Command '$2' not found, but can be installed with:\" >&2\n"
                     "echo \"sudo apt install smartmontools\" >&2\n")
        os.chmod(cnf, 0o755)
        hint = saru.missing_tool_hint("bash: line 1: smartctl: command not found\n", cnf)
        self.assertIn("sudo apt install smartmontools", hint)

    def test_no_hint_without_a_missing_command(self):
        self.assertEqual(saru.missing_tool_hint("all good\n", "/nonexistent"), "")


if __name__ == "__main__":
    unittest.main()
