#!/usr/bin/env python3
"""Rclone Backup Agent — runs rclone sync, parses output, POSTs to SentryOps API."""

import argparse
import json
import logging
import os
import random
import socket
import subprocess
import sys
import time
from datetime import datetime, timezone
from typing import Any, Dict, Optional, Tuple

from rclone_parser import parse_rclone_output

try:
    import requests
except ImportError:
    print("ERROR: 'requests' library is required. Install with: pip install requests", file=sys.stderr)
    sys.exit(1)

DEFAULT_API_URL = "http://localhost:8080"
DEFAULT_RCLONE_PATH = "rclone"
DEFAULT_LOG_FILE = "/var/log/sentryops-agent.log"
DEFAULT_OUTBOX_DIR = "/var/lib/sentryops-agent/outbox/"

RETRY_DELAYS = [0, 10, 30]


class RcloneBackupAgent:
    def __init__(self, config: Dict[str, Any], fixture_returncode: int = 0):
        self.api_url = config.get("api_url", DEFAULT_API_URL).rstrip("/")
        self.ingest_token = config["ingest_token"]
        self.rclone_remote = config.get("rclone_remote", "")
        self.backup_source = config.get("backup_source", "")
        self.hostname = config.get("hostname") or socket.gethostname()
        self.server_id: Optional[int] = config.get("server_id")
        self.rclone_path = config.get("rclone_path", DEFAULT_RCLONE_PATH)
        self.log_file = config.get("log_file", DEFAULT_LOG_FILE)
        self.log = self._setup_logging()
        self.outbox_dir = self._resolve_outbox_dir(config.get("outbox_dir"))
        self.fixture_returncode = fixture_returncode

    @staticmethod
    def _resolve_outbox_dir(configured: Optional[str]) -> str:
        if configured:
            return configured
        if sys.platform.startswith("win"):
            return os.path.join(os.environ.get("TEMP", "C:\\Temp"), "sentryops-agent", "outbox")
        return DEFAULT_OUTBOX_DIR

    @staticmethod
    def _setup_logging() -> logging.Logger:
        logger = logging.getLogger("rclone-agent")
        logger.setLevel(logging.DEBUG)
        if not logger.handlers:
            fmt = logging.Formatter(
                "%(asctime)s [%(levelname)s] %(message)s",
                datefmt="%Y-%m-%dT%H:%M:%S%z",
            )
            sh = logging.StreamHandler(sys.stderr)
            sh.setLevel(logging.DEBUG)
            sh.setFormatter(fmt)
            logger.addHandler(sh)
        return logger

    def run(self, dry_run: bool = False, fixture_path: Optional[str] = None,
            process_outbox_only: bool = False) -> Any:
        if process_outbox_only:
            self._flush_outbox()
            return None

        self._flush_outbox()

        started_at = datetime.now(timezone.utc)

        if fixture_path:
            self.log.info("Fixture mode – reading %s", fixture_path)
            if not os.path.isfile(fixture_path):
                raise FileNotFoundError(f"Fixture not found: {fixture_path}")
            with open(fixture_path, encoding="utf-8") as f:
                raw_output = f.read()
            returncode = self.fixture_returncode
        else:
            raw_output, returncode = self._execute_rclone()

        ended_at = datetime.now(timezone.utc)
        parsed = parse_rclone_output(raw_output, returncode=returncode)
        self.log.info(
            "Parsed — status=%s files=%d volume=%d bytes duration=%ds bandwidth=%d bps",
            parsed["status"],
            parsed["files_transferred"],
            parsed["volume_copied_bytes"],
            int(round(parsed["duration_seconds"])),
            parsed["bandwidth_bps"],
        )

        payload = self._build_payload(parsed, started_at, ended_at)

        if fixture_path or dry_run:
            print(json.dumps(payload, default=str))
            self._log_to_file(payload)
            return payload

        return self._post(payload)

    def _execute_rclone(self) -> Tuple[str, int]:
        cmd = [self.rclone_path, "sync", self.backup_source, self.rclone_remote, "-v"]
        self.log.info("Executing: %s", " ".join(cmd))
        start = time.monotonic()
        result = subprocess.run(cmd, capture_output=True, text=True)
        elapsed = time.monotonic() - start
        self.log.info("rclone finished in %.2fs with return code %d", elapsed, result.returncode)
        combined = result.stdout
        if result.stderr:
            combined += "\n" + result.stderr
        return combined, result.returncode

    def _build_payload(self, parsed: Dict, started_at: datetime, ended_at: datetime) -> Dict:
        sid = self.server_id if self.server_id is not None else 0
        return {
            "server_id": sid,
            "status": parsed["status"],
            "volume_copied_bytes": parsed["volume_copied_bytes"],
            "duration_seconds": int(round(parsed["duration_seconds"])),
            "bandwidth_bps": parsed["bandwidth_bps"],
            "files_transferred": parsed["files_transferred"],
            "error_message": parsed["error_message"] or None,
            "started_at": started_at.isoformat(),
            "ended_at": ended_at.isoformat(),
        }

    def _resolve_server_id(self) -> int:
        if self.server_id is not None:
            return self.server_id
        try:
            self.log.info("Looking up server_id for hostname '%s' via API", self.hostname)
            resp = requests.get(
                f"{self.api_url}/api/servers",
                headers={"X-Ingest-Token": self.ingest_token},
                timeout=10,
            )
            if resp.ok:
                servers = resp.json()
                if isinstance(servers, list):
                    for srv in servers:
                        if srv.get("hostname") == self.hostname:
                            sid = srv["id"]
                            self.log.info("Resolved server_id=%d for hostname '%s'", sid, self.hostname)
                            return sid
            self.log.warning("API server lookup failed (HTTP %d), falling back", resp.status_code)
        except Exception as exc:
            self.log.warning("API server lookup error: %s", exc)
        raise RuntimeError(
            f"Cannot resolve server_id for hostname '{self.hostname}'. "
            "Set the SERVER_ID environment variable to the server's database ID."
        )

    def _post(self, payload: Dict) -> Any:
        payload["server_id"] = self._resolve_server_id()
        url = f"{self.api_url}/api/sync-logs"
        headers = {
            "X-Ingest-Token": self.ingest_token,
            "Content-Type": "application/json",
        }

        for attempt, delay in enumerate(RETRY_DELAYS):
            if attempt > 0:
                self.log.info("Retry %d/%d in %ds...", attempt + 1, len(RETRY_DELAYS), delay)
                time.sleep(delay)

            try:
                resp = requests.post(url, headers=headers, json=payload, timeout=30)

                if resp.ok:
                    result = resp.json()
                    self.log.info("Sync log created: ID %s", result.get("id"))
                    self._log_to_file(payload)
                    return result

                status = resp.status_code
                if status in (401, 403):
                    self.log.error("Auth failed: HTTP %d – %s", status, resp.text)
                    raise RuntimeError(f"API auth failed: HTTP {status}")
                if status in (422, 413):
                    self.log.error("Bad payload: HTTP %d – %s", status, resp.text)
                    raise RuntimeError(f"API rejected payload: HTTP {status}")

                self.log.error("API POST attempt %d/%d failed: HTTP %d %s – %s",
                               attempt + 1, len(RETRY_DELAYS), status, resp.reason, resp.text)

            except requests.exceptions.Timeout as exc:
                self.log.error("API POST attempt %d/%d timed out: %s",
                               attempt + 1, len(RETRY_DELAYS), exc)
            except requests.exceptions.ConnectionError as exc:
                self.log.error("API POST attempt %d/%d connection error: %s",
                               attempt + 1, len(RETRY_DELAYS), exc)
            except RuntimeError:
                raise

        self.log.error("All %d retries exhausted. Saving payload to outbox.", len(RETRY_DELAYS))
        self._save_to_outbox(payload)
        return {"outboxed": True}

    def _save_to_outbox(self, payload: Dict) -> str:
        os.makedirs(self.outbox_dir, exist_ok=True)
        ts = datetime.now().strftime("%Y%m%d-%H%M%S")
        suffix = random.randint(0, 99999)
        fname = f"report-{ts}-{suffix:05d}.json"
        fpath = os.path.join(self.outbox_dir, fname)
        with open(fpath, "w", encoding="utf-8") as f:
            json.dump(payload, f, default=str)
        self.log.info("Payload saved to outbox: %s", fpath)
        return fpath

    def _flush_outbox(self) -> None:
        if not os.path.isdir(self.outbox_dir):
            self.log.debug("Outbox directory does not exist: %s", self.outbox_dir)
            return
        files = sorted(os.listdir(self.outbox_dir))
        if not files:
            return
        self.log.info("Flushing %d outbox entries", len(files))
        url = f"{self.api_url}/api/sync-logs"
        headers = {
            "X-Ingest-Token": self.ingest_token,
            "Content-Type": "application/json",
        }
        for fname in files:
            fpath = os.path.join(self.outbox_dir, fname)
            if not os.path.isfile(fpath) or not fname.endswith(".json"):
                continue
            try:
                with open(fpath, encoding="utf-8") as f:
                    payload = json.load(f)
                self.log.info("Posting outbox entry: %s", fname)
                resp = requests.post(url, headers=headers, json=payload, timeout=30)
                if resp.ok:
                    os.remove(fpath)
                    self.log.info("Outbox entry flushed and deleted: %s", fname)
                else:
                    self.log.warning("Outbox flush failed for %s: HTTP %d %s",
                                     fname, resp.status_code, resp.reason)
            except Exception as exc:
                self.log.warning("Outbox flush error for %s: %s", fname, exc)

    def _log_to_file(self, payload: Dict) -> None:
        try:
            log_dir = os.path.dirname(self.log_file)
            if log_dir and not os.path.isdir(log_dir):
                os.makedirs(log_dir, exist_ok=True)
            entry = {
                "timestamp": datetime.now(timezone.utc).isoformat(),
                "hostname": self.hostname,
                "payload": payload,
            }
            with open(self.log_file, "a", encoding="utf-8") as f:
                f.write(json.dumps(entry) + "\n")
            self.log.info("Appended to local log: %s", self.log_file)
        except OSError as exc:
            self.log.warning("Could not write to log file %s: %s", self.log_file, exc)


def _load_config() -> Dict[str, Any]:
    return {
        "api_url": os.getenv("SENTRYOPS_API_URL", DEFAULT_API_URL),
        "ingest_token": os.getenv("SENTRYOPS_INGEST_TOKEN"),
        "rclone_remote": os.getenv("RCLONE_REMOTE"),
        "backup_source": os.getenv("BACKUP_SOURCE"),
        "hostname": os.getenv("SERVER_HOSTNAME"),
        "server_id": _parse_int_env("SERVER_ID"),
        "rclone_path": os.getenv("RCLONE_PATH", DEFAULT_RCLONE_PATH),
        "log_file": os.getenv("SENTRYOPS_LOG_FILE", DEFAULT_LOG_FILE),
        "outbox_dir": os.getenv("SENTRYOPS_OUTBOX_DIR"),
    }


def _parse_int_env(key: str) -> Optional[int]:
    val = os.getenv(key)
    if val is None:
        return None
    try:
        return int(val)
    except (ValueError, TypeError):
        print(f"WARNING: {key}='{val}' is not a valid integer, ignoring", file=sys.stderr)
        return None


def _validate_config(config: Dict[str, Any], dry_run: bool, fixture: Optional[str],
                     process_outbox_only: bool = False) -> None:
    if fixture or process_outbox_only:
        return
    required = ["ingest_token", "rclone_remote", "backup_source"]
    missing = [k for k in required if not config.get(k)]
    if missing:
        print(
            f"ERROR: Required environment variable(s) not set: {', '.join(missing)}",
            file=sys.stderr,
        )
        sys.exit(1)


def main() -> None:
    parser = argparse.ArgumentParser(
        description="Rclone Backup Agent — sync & report to SentryOps"
    )
    parser.add_argument(
        "--dry-run",
        action="store_true",
        help="Print the payload without POSTing to the API",
    )
    parser.add_argument(
        "--fixture",
        metavar="PATH",
        help="Read rclone output from a fixture file (implies --dry-run)",
    )
    parser.add_argument(
        "--fixture-rc",
        type=int,
        default=0,
        metavar="CODE",
        help="Simulate rclone return code in fixture mode (e.g. 143 = SIGTERM)",
    )
    parser.add_argument(
        "--process-outbox-only",
        action="store_true",
        help="Only process the outbox directory — no new backup",
    )
    args = parser.parse_args()

    config = _load_config()
    _validate_config(config, args.dry_run, args.fixture, args.process_outbox_only)

    agent = RcloneBackupAgent(config, fixture_returncode=args.fixture_rc)

    if args.process_outbox_only:
        try:
            agent.run(process_outbox_only=True)
        except Exception as exc:
            agent.log.error("Outbox processing failed: %s", exc, exc_info=True)
            sys.exit(1)
        agent.log.info("Outbox processing complete")
        return

    try:
        result = agent.run(dry_run=args.dry_run or bool(args.fixture), fixture_path=args.fixture)
        if not args.dry_run and not args.fixture and result:
            if isinstance(result, dict) and result.get("outboxed"):
                agent.log.info("Payload saved to outbox for later delivery")
            else:
                agent.log.info("Done — sync log #%s created successfully", result.get("id"))
        else:
            agent.log.info("Dry-run complete — no data was sent to the API")
    except Exception as exc:
        agent.log.error("Agent failed: %s", exc, exc_info=True)
        sys.exit(1)


if __name__ == "__main__":
    main()
