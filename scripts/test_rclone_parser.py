import os
import unittest

from rclone_parser import parse_rclone_output

FIXTURES = os.path.join(os.path.dirname(__file__), "fixtures")


def load(name: str) -> str:
    with open(os.path.join(FIXTURES, name), encoding="utf-8") as f:
        return f.read()


class TestRcloneParser(unittest.TestCase):
    def test_success_fixture(self):
        result = parse_rclone_output(load("rclone_success.log"))
        self.assertEqual(result["status"], "success")
        self.assertEqual(result["volume_copied_bytes"], int(104.857 * 1024 * 1024))  # 104.857 MiB
        self.assertAlmostEqual(result["duration_seconds"], 300.0)
        self.assertEqual(result["files_transferred"], 1250)
        expected_bw = int(34.953 * 1024 * 1024) * 8
        self.assertEqual(result["bandwidth_bps"], float(expected_bw))
        self.assertEqual(result["error_message"], "")

    def test_failure_fixture(self):
        result = parse_rclone_output(load("rclone_failure.log"))
        self.assertEqual(result["status"], "failed")
        self.assertIn("403", result["error_message"])
        self.assertIn("Rate Limit Exceeded", result["error_message"])
        self.assertEqual(result["volume_copied_bytes"], 0)
        self.assertEqual(result["duration_seconds"], 0.0)
        self.assertEqual(result["files_transferred"], 0)
        self.assertEqual(result["bandwidth_bps"], 0.0)

    def test_partial_fixture(self):
        result = parse_rclone_output(load("rclone_partial.log"))
        self.assertEqual(result["status"], "success")
        self.assertEqual(result["volume_copied_bytes"], 0)
        self.assertEqual(result["files_transferred"], 0)
        self.assertEqual(result["duration_seconds"], 1.0)
        self.assertEqual(result["bandwidth_bps"], 0)
        self.assertEqual(result["error_message"], "")

    def test_empty_input(self):
        result = parse_rclone_output("")
        self.assertEqual(result["status"], "success")
        self.assertEqual(result["volume_copied_bytes"], 0)
        self.assertEqual(result["duration_seconds"], 0.0)
        self.assertEqual(result["files_transferred"], 0)
        self.assertEqual(result["bandwidth_bps"], 0.0)
        self.assertEqual(result["error_message"], "")

    def test_whitespace_only(self):
        result = parse_rclone_output("   \n  \n  ")
        self.assertEqual(result["status"], "success")
        self.assertEqual(result["volume_copied_bytes"], 0)

    def test_minimal_new_format(self):
        text = (
            "Transferred:   	  512 KiB / 512 KiB, 100%, 256 KiB/s, ETA 0s\n"
            "Errors:                0\n"
            "Transferred:           42\n"
            "Elapsed time:     10s\n"
        )
        result = parse_rclone_output(text)
        self.assertEqual(result["status"], "success")
        self.assertEqual(result["volume_copied_bytes"], 512 * 1024)
        self.assertEqual(result["files_transferred"], 42)
        self.assertEqual(result["duration_seconds"], 10.0)
        self.assertEqual(result["bandwidth_bps"], 256 * 1024 * 8)

    def test_verbose_new_format(self):
        text = (
            "2025/06/01 12:00:00 INFO  : Starting sync...\n"
            "2025/06/01 12:00:05 INFO  :\n"
            "Transferred:   	  2 GiB / 2 GiB, 100%, 100 MiB/s, ETA 0s\n"
            "Errors:                0\n"
            "Checks:              500\n"
            "Transferred:         3000\n"
            "Elapsed time:     20s\n"
        )
        result = parse_rclone_output(text)
        self.assertEqual(result["status"], "success")
        self.assertEqual(result["volume_copied_bytes"], 2 * 1024**3)
        self.assertEqual(result["files_transferred"], 3000)
        self.assertEqual(result["duration_seconds"], 20.0)
        self.assertEqual(result["bandwidth_bps"], 100 * 1024 * 1024 * 8)

    def test_duration_variants(self):
        cases = [
            ("5m0.0s", 300.0),
            ("30s", 30.0),
            ("1h2m3s", 3723.0),
            ("0.5s", 0.5),
            ("1h0m0s", 3600.0),
            ("1m0s", 60.0),
        ]
        for dur, expected in cases:
            with self.subTest(dur=dur):
                text = f"Elapsed time:\t{dur}\n"
                result = parse_rclone_output(text)
                self.assertAlmostEqual(result["duration_seconds"], expected)

    def test_field_types(self):
        text = (
            "Transferred:   	  1 MiB / 1 MiB, 100%, 1 MiB/s, ETA 0s\n"
            "Transferred:            1 / 1, 100%\n"
            "Elapsed time:     1s\n"
        )
        result = parse_rclone_output(text)
        self.assertIsInstance(result["status"], str)
        self.assertIsInstance(result["volume_copied_bytes"], int)
        self.assertIsInstance(result["duration_seconds"], float)
        self.assertIsInstance(result["files_transferred"], int)
        self.assertIsInstance(result["bandwidth_bps"], float)
        self.assertIsInstance(result["error_message"], str)

    def test_nonzero_returncode_empty_output(self):
        result = parse_rclone_output("", returncode=1)
        self.assertEqual(result["status"], "failed")
        self.assertEqual(result["error_message"], "rclone exited with code 1")
        self.assertEqual(result["volume_copied_bytes"], 0)

    def test_killed_by_signal_empty_output(self):
        result = parse_rclone_output("", returncode=-15)
        self.assertEqual(result["status"], "failed")
        self.assertEqual(result["error_message"], "rclone killed by SIGTERM")

    def test_killed_partial_transfer_keeps_volume(self):
        text = (
            "2026/08/01 23:00:49 INFO  : Starting sync...\n"
            "Transferred:   	  23.5 MiB / 123.5 MiB, 19%, 1.2 MiB/s, ETA 1m23s\n"
        )
        result = parse_rclone_output(text, returncode=-15)
        self.assertEqual(result["status"], "failed")
        self.assertEqual(result["error_message"], "rclone killed by SIGTERM")
        self.assertEqual(result["volume_copied_bytes"], int(23.5 * 1024 * 1024))
        self.assertEqual(result["bandwidth_bps"], float(int(1.2 * 1024 * 1024) * 8))

    def test_output_error_wins_over_returncode_message(self):
        text = "ERROR : backup-source/data.tar: permission denied\n"
        result = parse_rclone_output(text, returncode=1)
        self.assertEqual(result["status"], "failed")
        self.assertIn("permission denied", result["error_message"])
        self.assertNotIn("exited with code", result["error_message"])

    def test_recovered_retry_message_is_clear(self):
        text = (
            "2026/08/03 09:00:00 ERROR : big-file.bin: Failed to copy: googleapi: Error 503: backend unavailable\n"
            "2026/08/03 09:00:00 ERROR : Attempt 1/3 failed with 1 errors and: googleapi: Error 503: backend unavailable\n"
            "2026/08/03 09:00:30 ERROR : Attempt 2/3 succeeded\n"
            "Transferred:   	  360 MiB / 360 MiB, 100%, 12 MiB/s, ETA 0s\n"
            "Transferred:           1 / 1, 100%\n"
            "Elapsed time:     8m56s\n"
        )
        result = parse_rclone_output(text, returncode=1)
        self.assertEqual(result["status"], "failed")
        self.assertTrue(result["recovered"])
        self.assertEqual(
            result["error_message"],
            "Backup completed on retry after transient errors (rclone exited with code 1)",
        )
        self.assertEqual(result["volume_copied_bytes"], 360 * 1024 * 1024)
        self.assertEqual(result["files_transferred"], 1)

    def test_recovered_retry_success_returncode(self):
        text = (
            "2026/08/03 09:00:00 ERROR : big-file.bin: Failed to copy: stream error\n"
            "2026/08/03 09:00:00 ERROR : Attempt 1/3 failed with 1 errors and: stream error\n"
            "2026/08/03 09:00:30 ERROR : Attempt 2/3 succeeded\n"
        )
        result = parse_rclone_output(text, returncode=0)
        self.assertEqual(result["status"], "success")
        self.assertTrue(result["recovered"])
        self.assertEqual(result["error_message"], "")

    def test_failed_attempts_without_recovery_not_marked_recovered(self):
        text = (
            "2026/08/03 09:00:00 ERROR : big-file.bin: Failed to copy: stream error\n"
            "2026/08/03 09:00:00 ERROR : Attempt 1/3 failed with 1 errors and: stream error\n"
            "2026/08/03 09:00:30 ERROR : Attempt 2/3 failed with 1 errors and: stream error\n"
            "2026/08/03 09:00:30 ERROR : Attempt 3/3 failed with 1 errors and: stream error\n"
        )
        result = parse_rclone_output(text, returncode=1)
        self.assertEqual(result["status"], "failed")
        self.assertFalse(result["recovered"])
        self.assertIn("stream error", result["error_message"])
        self.assertNotIn("completed on retry", result["error_message"])

    def test_returncode_zero_defaults_unchanged(self):
        result = parse_rclone_output("")
        self.assertEqual(result["status"], "success")


if __name__ == "__main__":
    unittest.main()
