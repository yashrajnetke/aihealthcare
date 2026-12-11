import subprocess
import unittest
from unittest.mock import call, patch

import android_smoke as smoke

PATH = "/sdcard/window.xml"
DUMP = ("shell", "uiautomator", "dump", PATH)
REMOVE = ("shell", "rm", "-f", PATH)
READ = ("exec-out", "cat", PATH)
SUCCESS = f"UI hierchary dumped to: {PATH}"
XML = '<hierarchy><node package="com.diems.aih" text="Sign in"/></hierarchy>'


class SmokeHierarchyTest(unittest.TestCase):
    @patch.object(smoke, "adb")
    def test_fresh_dump_removes_previous_file_before_read(self, adb):
        adb.side_effect = ["", SUCCESS, XML]
        self.assertEqual(smoke.read_fresh_hierarchy(), XML)
        self.assertEqual(adb.call_args_list, [call(*REMOVE), call(*DUMP), call(*READ)])

    @patch.object(smoke, "adb")
    def test_shell_error_with_zero_exit_never_reads_old_xml(self, adb):
        adb.side_effect = ["", "ERROR: could not get idle state", XML]
        with self.assertRaises(smoke.HierarchyDumpError):
            smoke.read_fresh_hierarchy()
        self.assertEqual(adb.call_args_list, [call(*REMOVE), call(*DUMP)])

    @patch.object(smoke, "adb")
    def test_failed_removal_prevents_dump_and_read(self, adb):
        adb.side_effect = subprocess.CalledProcessError(1, "adb")
        with self.assertRaises(subprocess.CalledProcessError):
            smoke.read_fresh_hierarchy()
        adb.assert_called_once_with(*REMOVE)

    @patch.object(smoke, "adb")
    def test_wrong_path_or_empty_success_message_is_rejected(self, adb):
        for response in ("", "UI hierarchy dumped to: /sdcard/other.xml", "unexpected output"):
            adb.reset_mock()
            adb.side_effect = ["", response]
            with self.assertRaises(smoke.HierarchyDumpError):
                smoke.read_fresh_hierarchy()
            self.assertEqual(adb.call_count, 2)

    @patch.object(smoke.time, "sleep")
    @patch.object(smoke, "adb")
    def test_wait_retries_failed_dump_then_finds_fresh_label(self, adb, sleep):
        adb.side_effect = ["", "ERROR: could not get idle state", "", SUCCESS, XML]
        node = smoke.wait_for_label("Sign in")
        self.assertEqual(node.get("package"), smoke.PACKAGE)
        self.assertEqual(adb.call_args_list, [call(*REMOVE), call(*DUMP), call(*REMOVE), call(*DUMP), call(*READ)])
        sleep.assert_called_once_with(2)

    @patch.object(smoke, "adb")
    def test_corrected_android_success_spelling_is_supported(self, adb):
        adb.side_effect = ["", f"UI hierarchy dumped to: {PATH}", XML]
        self.assertEqual(smoke.read_fresh_hierarchy(), XML)


if __name__ == "__main__":
    unittest.main()
