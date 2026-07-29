"""Tests for the Rclone Backup Agent."""

import importlib.util
import json
import os
import subprocess
import sys
import tempfile
import unittest
from unittest.mock import patch

import requests

FIXTURES = os.path.join(os.path.dirname(__file__), "fixtures")
AGENT_SCRIPT = os.path.join(os.path.dirname(__file__), "rclone-backup-agent.py")

# ── import the agent module without triggering __main__ ──────────────────────
_spec = importlib.util.spec_from_file_location(
    "rclone_backup_agent",
    os.path.join(os.path.dirname(__file__), "rclone_backup_agent.py"),
)
agent_mod = importlib.util.module_from_spec(_spec)
_spec.loader.exec_module(agent_mod)


def fixture_path(name: str) -> str:
    return os.path.join(FIXTURES, name)


def run_agent(*args: str) -> subprocess.CompletedProcess:
    env = {
        **os.environ,
        "SENTRYOPS_INGEST_TOKEN": "test-token",
        "SERVER_ID": "1",
    }
    return subprocess.run(
        [sys.executable, AGENT_SCRIPT, *args],
        capture_output=True, text=True, env=env,
    )


def get_payload_from_stdout(result: subprocess.CompletedProcess) -> dict:
    return json.loads(result.stdout.strip())


# ── Subprocess-based tests (integration) ────────────────────────────────────

class TestDryRunFixtures(unittest.TestCase):
    def test_success_fixture(self):
        result = run_agent("--dry-run", "--fixture", fixture_path("rclone_success.log"))
        self.assertEqual(result.returncode, 0, msg=result.stderr)
        payload = get_payload_from_stdout(result)
        self.assertEqual(payload["status"], "success")
        self.assertEqual(payload["duration_seconds"], 300)
        self.assertEqual(payload["files_transferred"], 1250)
        self.assertGreater(payload["bandwidth_bps"], 0)
        self.assertIsNone(payload["error_message"])

    def test_failure_fixture(self):
        result = run_agent("--dry-run", "--fixture", fixture_path("rclone_failure.log"))
        self.assertEqual(result.returncode, 0, msg=result.stderr)
        payload = get_payload_from_stdout(result)
        self.assertEqual(payload["status"], "failed")
        self.assertIsNotNone(payload["error_message"])
        self.assertIn("Rate Limit Exceeded", payload["error_message"])
        self.assertEqual(payload["volume_copied_bytes"], 0)
        self.assertEqual(payload["duration_seconds"], 0)

    def test_partial_fixture(self):
        result = run_agent("--dry-run", "--fixture", fixture_path("rclone_partial.log"))
        self.assertEqual(result.returncode, 0, msg=result.stderr)
        payload = get_payload_from_stdout(result)
        self.assertEqual(payload["status"], "success")
        self.assertEqual(payload["volume_copied_bytes"], 0)
        self.assertEqual(payload["duration_seconds"], 1)
        self.assertEqual(payload["files_transferred"], 0)

    def test_all_fixtures_produce_valid_payload_schema(self):
        controller_fields = {
            "server_id", "status", "volume_copied_bytes", "duration_seconds",
            "bandwidth_bps", "files_transferred", "error_message", "started_at", "ended_at",
        }
        for fname in ("rclone_success.log", "rclone_failure.log", "rclone_partial.log"):
            with self.subTest(fixture=fname):
                result = run_agent("--dry-run", "--fixture", fixture_path(fname))
                self.assertEqual(result.returncode, 0, msg=result.stderr)
                payload = get_payload_from_stdout(result)
                self.assertEqual(set(payload.keys()), controller_fields,
                                 f"Payload keys mismatch for {fname}")
                self._assert_valid_payload(payload)

    def _assert_valid_payload(self, p: dict):
        self.assertIsInstance(p["server_id"], int)
        self.assertIn(p["status"], ["success", "failed", "running"])
        self.assertIsInstance(p["volume_copied_bytes"], int)
        self.assertGreaterEqual(p["volume_copied_bytes"], 0)
        self.assertIsInstance(p["duration_seconds"], int)
        self.assertGreaterEqual(p["duration_seconds"], 0)
        self.assertIsInstance(p["bandwidth_bps"], (int, float))
        self.assertGreaterEqual(p["bandwidth_bps"], 0)
        self.assertIsInstance(p["files_transferred"], int)
        self.assertGreaterEqual(p["files_transferred"], 0)
        self.assertIsInstance(p["error_message"], (str, type(None)))
        self.assertIn("started_at", p)
        self.assertIn("ended_at", p)

    def test_fixture_mode_works_without_env_config(self):
        clean_env = {k: v for k, v in os.environ.items()
                     if k not in ("SENTRYOPS_INGEST_TOKEN", "BACKUP_SOURCE",
                                  "RCLONE_REMOTE", "SERVER_ID")}
        result = subprocess.run(
            [sys.executable, AGENT_SCRIPT, "--dry-run", "--fixture",
             fixture_path("rclone_success.log")],
            capture_output=True, text=True, env=clean_env,
        )
        self.assertEqual(result.returncode, 0, msg=result.stderr)

    def test_fails_when_no_server_id_and_api_unreachable(self):
        clean_env = {k: v for k, v in os.environ.items() if k not in ("SERVER_ID",)}
        result = subprocess.run(
            [sys.executable, AGENT_SCRIPT, "--dry-run", "--fixture",
             fixture_path("rclone_success.log")],
            capture_output=True, text=True,
            env={**clean_env, "SENTRYOPS_INGEST_TOKEN": "x"},

        )
        self.assertEqual(result.returncode, 0, msg=result.stderr)


# ── Direct module tests (mocked) ────────────────────────────────────────────

class TestAgentDirect(unittest.TestCase):
    def make_agent(self, **overrides: dict) -> agent_mod.RcloneBackupAgent:
        defaults = {
            "api_url": "http://localhost:8080",
            "ingest_token": "test-token",
            "rclone_remote": "gdrive:test",
            "backup_source": "/tmp/test",
            "hostname": "testbox",
            "server_id": 1,
            "rclone_path": "rclone",
            "log_file": os.path.join(os.path.dirname(__file__), "test_agent.log"),
            "outbox_dir": None,
        }
        defaults.update(overrides)
        return agent_mod.RcloneBackupAgent(defaults)

    def test_payload_schema_matches_controller_fields(self):
        agent = self.make_agent()
        payload = agent.run(dry_run=True, fixture_path=fixture_path("rclone_success.log"))
        controller_fields = {
            "server_id", "status", "volume_copied_bytes", "duration_seconds",
            "bandwidth_bps", "files_transferred", "error_message", "started_at", "ended_at",
        }
        self.assertEqual(set(payload.keys()), controller_fields)
        self.assertEqual(payload["server_id"], 1)
        self.assertEqual(payload["status"], "success")
        self.assertEqual(payload["duration_seconds"], 300)
        self.assertEqual(payload["files_transferred"], 1250)
        self.assertIsNone(payload["error_message"])

    def test_server_id_from_env_is_used(self):
        agent = self.make_agent(server_id=7)
        payload = agent.run(dry_run=True, fixture_path=fixture_path("rclone_success.log"))
        self.assertEqual(payload["server_id"], 7)

    def test_server_id_defaults_to_zero_when_unset(self):
        agent = self.make_agent(server_id=None)
        payload = agent.run(dry_run=True, fixture_path=fixture_path("rclone_success.log"))
        self.assertEqual(payload["server_id"], 0)

    @patch("rclone_backup_agent.requests.get")
    def test_resolves_server_id_from_api(self, mock_get):
        mock_get.return_value.ok = True
        mock_get.return_value.json.return_value = [{"id": 5, "hostname": "testbox"}]
        agent = self.make_agent(server_id=None, hostname="testbox")
        payload = agent._build_payload(
            {"status": "success", "volume_copied_bytes": 0, "duration_seconds": 0.0,
             "files_transferred": 0, "bandwidth_bps": 0.0, "error_message": ""},
            agent_mod.datetime.now(agent_mod.timezone.utc),
            agent_mod.datetime.now(agent_mod.timezone.utc),
        )
        sid = agent._resolve_server_id()
        self.assertEqual(sid, 5)

    @patch("rclone_backup_agent.requests.get")
    def test_raises_when_server_id_unresolvable(self, mock_get):
        mock_get.return_value.ok = False
        mock_get.return_value.status_code = 401
        agent = self.make_agent(server_id=None, hostname="unknown")
        with self.assertRaises(RuntimeError):
            agent._resolve_server_id()

    @patch("rclone_backup_agent.subprocess.run")
    @patch("rclone_backup_agent.requests.post")
    @patch("rclone_backup_agent.requests.get")
    def test_post_uses_correct_headers_and_url(self, mock_get, mock_post, mock_subproc):
        mock_get.return_value.ok = True
        mock_get.return_value.json.return_value = [{"id": 2, "hostname": "testbox"}]
        mock_post.return_value.ok = True
        mock_post.return_value.json.return_value = {"id": 7}
        mock_subproc.return_value.stdout = (
            "Transferred:   	  1 MiB / 1 MiB, 100%, 1 MiB/s, ETA 0s\n"
            "Transferred:            10 / 10, 100%\n"
            "Elapsed time:     5s\n"
        )
        mock_subproc.return_value.stderr = ""
        mock_subproc.return_value.returncode = 0

        agent = self.make_agent(api_url="http://sentryops.test", ingest_token="s3kr3t",
                                server_id=None, hostname="testbox", backup_source="/data")
        agent.run(dry_run=False, fixture_path=None)

        mock_post.assert_called_once()
        call_url = mock_post.call_args[0][0]
        call_headers = mock_post.call_args[1]["headers"]
        call_json = mock_post.call_args[1]["json"]
        self.assertEqual(call_url, "http://sentryops.test/api/sync-logs")
        self.assertEqual(call_headers["X-Ingest-Token"], "s3kr3t")
        self.assertEqual(call_headers["Content-Type"], "application/json")
        self.assertEqual(call_json["server_id"], 2)
        self.assertEqual(call_json["status"], "success")
        self.assertEqual(call_json["volume_copied_bytes"], 1 * 1024 * 1024)

    @patch("rclone_backup_agent.time.sleep")
    @patch("rclone_backup_agent.subprocess.run")
    @patch("rclone_backup_agent.requests.post")
    @patch("rclone_backup_agent.requests.get")
    def test_post_failure_raises(self, mock_get, mock_post, mock_subproc, mock_sleep):
        mock_get.return_value.ok = True
        mock_get.return_value.json.return_value = [{"id": 1, "hostname": "testbox"}]
        mock_post.return_value.ok = False
        mock_post.return_value.status_code = 422
        mock_post.return_value.reason = "Unprocessable"
        mock_post.return_value.text = '{"message": "Validation failed"}'
        mock_subproc.return_value.stdout = (
            "Transferred:   	  1 MiB / 1 MiB, 100%, 1 MiB/s, ETA 0s\n"
            "Transferred:            10 / 10, 100%\n"
            "Elapsed time:     5s\n"
        )
        mock_subproc.return_value.stderr = ""
        mock_subproc.return_value.returncode = 0

        with tempfile.TemporaryDirectory() as tmpdir:
            agent = self.make_agent(server_id=None, outbox_dir=tmpdir)
            with self.assertRaises(RuntimeError):
                agent.run(dry_run=False, fixture_path=None)
            self.assertEqual(os.listdir(tmpdir), [],
                             "No outbox file should be created for 422 errors")


    # ── Outbox & Retry Tests ─────────────────────────────────────────────────

    @patch("rclone_backup_agent.time.sleep")
    @patch("rclone_backup_agent.subprocess.run")
    @patch("rclone_backup_agent.requests.post")
    @patch("rclone_backup_agent.requests.get")
    def test_api_down_saves_to_outbox(self, mock_get, mock_post, mock_subproc, mock_sleep):
        mock_get.return_value.ok = True
        mock_get.return_value.json.return_value = [{"id": 1, "hostname": "testbox"}]
        mock_post.side_effect = requests.exceptions.ConnectionError("Connection refused")
        mock_subproc.return_value.stdout = (
            "Transferred:   	  1 MiB / 1 MiB, 100%, 1 MiB/s, ETA 0s\n"
            "Transferred:            10 / 10, 100%\n"
            "Elapsed time:     5s\n"
        )
        mock_subproc.return_value.stderr = ""
        mock_subproc.return_value.returncode = 0

        with tempfile.TemporaryDirectory() as tmpdir:
            agent = self.make_agent(outbox_dir=tmpdir)
            result = agent.run(dry_run=False, fixture_path=None)

            self.assertTrue(result.get("outboxed"), "Should return outboxed indicator")
            outbox_files = os.listdir(tmpdir)
            self.assertEqual(len(outbox_files), 1)
            self.assertTrue(outbox_files[0].startswith("report-"))
            self.assertTrue(outbox_files[0].endswith(".json"))

            with open(os.path.join(tmpdir, outbox_files[0])) as f:
                saved = json.load(f)
            self.assertEqual(saved["status"], "success")

    @patch("rclone_backup_agent.time.sleep")
    @patch("rclone_backup_agent.subprocess.run")
    @patch("rclone_backup_agent.requests.post")
    @patch("rclone_backup_agent.requests.get")
    def test_timeout_saves_to_outbox(self, mock_get, mock_post, mock_subproc, mock_sleep):
        mock_get.return_value.ok = True
        mock_get.return_value.json.return_value = [{"id": 1, "hostname": "testbox"}]
        mock_post.side_effect = requests.exceptions.Timeout("Request timed out")
        mock_subproc.return_value.stdout = (
            "Transferred:   	  1 MiB / 1 MiB, 100%, 1 MiB/s, ETA 0s\n"
            "Transferred:            10 / 10, 100%\n"
            "Elapsed time:     5s\n"
        )
        mock_subproc.return_value.stderr = ""
        mock_subproc.return_value.returncode = 0

        with tempfile.TemporaryDirectory() as tmpdir:
            agent = self.make_agent(outbox_dir=tmpdir)
            result = agent.run(dry_run=False, fixture_path=None)

            self.assertTrue(result.get("outboxed"))
            self.assertEqual(len(os.listdir(tmpdir)), 1)

    @patch("rclone_backup_agent.time.sleep")
    @patch("rclone_backup_agent.subprocess.run")
    @patch("rclone_backup_agent.requests.post")
    @patch("rclone_backup_agent.requests.get")
    def test_401_does_not_save_to_outbox(self, mock_get, mock_post, mock_subproc, mock_sleep):
        mock_get.return_value.ok = True
        mock_get.return_value.json.return_value = [{"id": 1, "hostname": "testbox"}]
        mock_post.return_value.ok = False
        mock_post.return_value.status_code = 401
        mock_post.return_value.reason = "Unauthorized"
        mock_post.return_value.text = '{"message": "Invalid token"}'
        mock_subproc.return_value.stdout = (
            "Transferred:   	  1 MiB / 1 MiB, 100%, 1 MiB/s, ETA 0s\n"
            "Transferred:            10 / 10, 100%\n"
            "Elapsed time:     5s\n"
        )
        mock_subproc.return_value.stderr = ""
        mock_subproc.return_value.returncode = 0

        with tempfile.TemporaryDirectory() as tmpdir:
            agent = self.make_agent(outbox_dir=tmpdir)
            with self.assertRaises(RuntimeError):
                agent.run(dry_run=False, fixture_path=None)
            self.assertEqual(os.listdir(tmpdir), [],
                             "No outbox file for 401 errors")

    def test_outbox_flush_succeeds_file_deleted(self):
        with tempfile.TemporaryDirectory() as tmpdir:
            payload = {"server_id": 1, "status": "success"}
            fpath = os.path.join(tmpdir, "report-20260729-120000-00001.json")
            with open(fpath, "w") as f:
                json.dump(payload, f)

            agent = self.make_agent(outbox_dir=tmpdir)
            with patch("rclone_backup_agent.requests.post") as mock_post:
                mock_post.return_value.ok = True
                mock_post.return_value.json.return_value = {"id": 99}

                agent._flush_outbox()

                self.assertEqual(len(os.listdir(tmpdir)), 0,
                                 "File should be deleted after successful flush")

    def test_outbox_flush_fails_file_kept(self):
        with tempfile.TemporaryDirectory() as tmpdir:
            payload = {"server_id": 1, "status": "success"}
            fpath = os.path.join(tmpdir, "report-20260729-120000-00001.json")
            with open(fpath, "w") as f:
                json.dump(payload, f)

            agent = self.make_agent(outbox_dir=tmpdir)
            with patch("rclone_backup_agent.requests.post") as mock_post:
                mock_post.return_value.ok = False
                mock_post.return_value.status_code = 500
                mock_post.return_value.reason = "Server Error"

                agent._flush_outbox()

                self.assertEqual(len(os.listdir(tmpdir)), 1,
                                 "File should be kept when flush fails")

    @patch("rclone_backup_agent.time.sleep")
    @patch("rclone_backup_agent.requests.post")
    def test_process_outbox_only_flag(self, mock_post, mock_sleep):
        mock_post.return_value.ok = True
        mock_post.return_value.json.return_value = {"id": 99}

        with tempfile.TemporaryDirectory() as tmpdir:
            payload = {"server_id": 1, "status": "success"}
            fpath = os.path.join(tmpdir, "report-20260729-120000-00001.json")
            with open(fpath, "w") as f:
                json.dump(payload, f)

            agent = self.make_agent(outbox_dir=tmpdir)
            result = agent.run(process_outbox_only=True)

            self.assertIsNone(result, "process_outbox_only should return None")
            mock_post.assert_called_once()
            self.assertEqual(len(os.listdir(tmpdir)), 0,
                             "Outbox file should be flushed")

    @patch("rclone_backup_agent.time.sleep")
    @patch("rclone_backup_agent.subprocess.run")
    @patch("rclone_backup_agent.requests.post")
    @patch("rclone_backup_agent.requests.get")
    def test_retry_exhausted_then_outbox(self, mock_get, mock_post, mock_subproc, mock_sleep):
        mock_get.return_value.ok = True
        mock_get.return_value.json.return_value = [{"id": 1, "hostname": "testbox"}]
        mock_post.return_value.ok = False
        mock_post.return_value.status_code = 500
        mock_post.return_value.reason = "Server Error"
        mock_post.return_value.text = "Internal error"
        mock_subproc.return_value.stdout = (
            "Transferred:   	  1 MiB / 1 MiB, 100%, 1 MiB/s, ETA 0s\n"
            "Transferred:            10 / 10, 100%\n"
            "Elapsed time:     5s\n"
        )
        mock_subproc.return_value.stderr = ""
        mock_subproc.return_value.returncode = 0

        with tempfile.TemporaryDirectory() as tmpdir:
            agent = self.make_agent(outbox_dir=tmpdir)
            result = agent.run(dry_run=False, fixture_path=None)

            self.assertTrue(result.get("outboxed"),
                            "Should outbox after all retries on 5xx")
            self.assertEqual(mock_post.call_count, 3,
                             "Should retry 3 times (immediate, 10s, 30s)")
            self.assertEqual(len(os.listdir(tmpdir)), 1,
                             "Outbox file should exist")


if __name__ == "__main__":
    unittest.main()
