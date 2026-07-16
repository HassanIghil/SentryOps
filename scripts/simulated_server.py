"""Generate stateful simulated backup telemetry and post it to SentryOps."""
from __future__ import annotations
import argparse, json, os, random, time
from datetime import datetime, timedelta, timezone
from pathlib import Path
from urllib import error, request

def utc_now():
    return datetime.now(timezone.utc).replace(microsecond=0)

def post_log(api_url, token, payload):
    req = request.Request(f"{api_url.rstrip('/')}/api/sync-logs", data=json.dumps(payload).encode(),
        headers={"Content-Type":"application/json", "Accept":"application/json", "X-Ingest-Token":token}, method="POST")
    try:
        with request.urlopen(req, timeout=15) as response:
            if response.status >= 300: raise RuntimeError(f"API returned HTTP {response.status}")
    except error.HTTPError as exc:
        detail = exc.read().decode("utf-8", errors="replace")
        raise RuntimeError(f"API returned HTTP {exc.code}: {detail}") from exc

def load_state(path, total_bytes):
    return json.loads(path.read_text()) if path.exists() else {"disk_used_bytes": int(total_bytes * .55), "run_number": 0}

def save_state(path, state):
    path.parent.mkdir(parents=True, exist_ok=True); path.write_text(json.dumps(state))

def simulate_run(args, rng, state):
    started = utc_now(); hour = started.hour
    disk_used = int(state["disk_used_bytes"]); disk_ratio = disk_used / args.disk_total_bytes
    hour_factor = .72 if hour < 6 else 1.0 if hour < 18 else .86
    volume = max(50 * 1024**2, int(args.base_volume_bytes * hour_factor * rng.uniform(.75, 1.25)))
    files = max(100, int(volume / rng.uniform(2 * 1024**2, 18 * 1024**2)))
    bandwidth = max(1_000_000.0, args.base_bandwidth_bps * rng.uniform(.75, 1.15))
    if disk_ratio > .80: bandwidth *= max(.35, 1.0 - (disk_ratio - .80) * 2.2)
    reasons = []; probability = .01
    if disk_ratio >= .92: probability += .62; reasons.append("insufficient disk space")
    elif disk_ratio > .82: probability += .14; reasons.append("disk space pressure")
    if bandwidth < args.base_bandwidth_bps * .62: probability += .16; reasons.append("network congestion")
    if files > args.file_pressure_limit: probability += .10; reasons.append("large file workload")
    if hour in (2, 3): probability += .08; reasons.append("maintenance window contention")
    failed = rng.random() < min(.97, probability)
    duration = max(10, int(volume / bandwidth + rng.uniform(20, 100))); ended = started + timedelta(seconds=duration)
    copied = int(volume * rng.uniform(.05, .35)) if failed else volume
    disk_delta = int(copied * .04) if failed else -int(volume * rng.uniform(.01, .04))
    state["disk_used_bytes"] = min(args.disk_total_bytes, max(0, disk_used + disk_delta)); state["run_number"] += 1
    return {"server_id":args.server_id, "status":"failed" if failed else "success", "volume_copied_bytes":copied,
      "duration_seconds":duration, "bandwidth_bps":round(bandwidth, 2),
      "files_transferred":files if not failed else max(1, int(files * copied / volume)),
      "error_message":"; ".join(reasons) if failed else None, "started_at":started.isoformat(), "ended_at":ended.isoformat()}

def main():
    p = argparse.ArgumentParser(); p.add_argument("--api-url", default=os.getenv("API_URL", "http://backend:8080")); p.add_argument("--token", default=os.getenv("INGEST_API_TOKEN", "")); p.add_argument("--server-id", type=int, default=int(os.getenv("SERVER_ID", "1"))); p.add_argument("--interval", type=int, default=int(os.getenv("INTERVAL_SECONDS", "60"))); p.add_argument("--disk-total-bytes", type=int, default=int(os.getenv("DISK_TOTAL_BYTES", str(500*1024**3)))); p.add_argument("--base-volume-bytes", type=int, default=int(os.getenv("BASE_VOLUME_BYTES", str(8*1024**3)))); p.add_argument("--base-bandwidth-bps", type=float, default=float(os.getenv("BASE_BANDWIDTH_BPS", str(80*1024**2)))); p.add_argument("--file-pressure-limit", type=int, default=int(os.getenv("FILE_PRESSURE_LIMIT", "15000"))); p.add_argument("--state-file", default=os.getenv("STATE_FILE", "/state/server.json")); p.add_argument("--seed", type=int, default=int(os.getenv("SEED", "0")) or None); p.add_argument("--once", action="store_true"); args = p.parse_args()
    if not args.token: p.error("--token or INGEST_API_TOKEN is required")
    rng = random.Random(args.seed); state_path = Path(args.state_file); state = load_state(state_path, args.disk_total_bytes)
    while True:
        payload = simulate_run(args, rng, state); post_log(args.api_url, args.token, payload); save_state(state_path, state); print(json.dumps({"run":state["run_number"], **payload}), flush=True)
        if args.once: return
        time.sleep(max(1, args.interval))
if __name__ == "__main__": main()