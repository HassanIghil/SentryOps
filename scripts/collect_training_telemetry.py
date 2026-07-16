"""Collect a quick training batch through the Laravel ingest API."""
from __future__ import annotations

import argparse
import random
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
from simulated_server import post_log, simulate_run  # noqa: E402


class Args:
    def __init__(self, server_id: int, disk_total_bytes: int, base_volume_bytes: int, base_bandwidth_bps: float):
        self.server_id = server_id
        self.disk_total_bytes = disk_total_bytes
        self.base_volume_bytes = base_volume_bytes
        self.base_bandwidth_bps = base_bandwidth_bps
        self.file_pressure_limit = 15000


def main() -> None:
    parser = argparse.ArgumentParser()
    parser.add_argument("--api-url", default="http://127.0.0.1:8080")
    parser.add_argument("--token", default="changeme-ingest-token")
    parser.add_argument("--runs-per-server", type=int, default=80)
    args = parser.parse_args()

    disk_total = 500 * 1024**3
    profiles = [
        (Args(1, disk_total, 7 * 1024**3, 95 * 1024**2), {"disk_used_bytes": int(disk_total * 0.58), "run_number": 0}, 101),
        (Args(2, disk_total, 12 * 1024**3, 55 * 1024**2), {"disk_used_bytes": int(disk_total * 0.88), "run_number": 0}, 202),
        (Args(3, disk_total, 9 * 1024**3, 70 * 1024**2), {"disk_used_bytes": int(disk_total * 0.78), "run_number": 0}, 303),
    ]
    rngs = {profile.server_id: random.Random(seed) for profile, _state, seed in profiles}

    counts = {"success": 0, "failed": 0}
    for _ in range(args.runs_per_server):
        for profile, state, _seed in profiles:
            payload = simulate_run(profile, rngs[profile.server_id], state)
            post_log(args.api_url, args.token, payload)
            counts[payload["status"]] += 1
    print({"posted": sum(counts.values()), **counts})


if __name__ == "__main__":
    main()
