"""Export sync logs from MySQL and train the local failure model."""
from __future__ import annotations

import argparse
import os
import subprocess
import sys
from pathlib import Path

import pandas as pd
import pymysql

SQL = """
SELECT
    sl.id,
    sl.server_id,
    s.hostname,
    s.name AS server_name,
    sl.status,
    sl.volume_copied_bytes,
    sl.duration_seconds,
    sl.bandwidth_bps,
    sl.files_transferred,
    sl.error_message,
    sl.started_at,
    sl.ended_at
FROM sync_logs sl
JOIN servers s ON s.id = sl.server_id
WHERE sl.started_at IS NOT NULL
  AND sl.status IN ('success', 'failed')
ORDER BY sl.started_at ASC, sl.id ASC
"""


def export_sync_logs(output_csv: Path, host: str, port: int, database: str, user: str, password: str) -> int:
    conn = pymysql.connect(
        host=host,
        port=port,
        user=user,
        password=password,
        database=database,
        cursorclass=pymysql.cursors.DictCursor,
        connect_timeout=5,
        read_timeout=20,
    )
    try:
        with conn.cursor() as cur:
            cur.execute(SQL)
            rows = cur.fetchall()
    finally:
        conn.close()

    output_csv.parent.mkdir(parents=True, exist_ok=True)
    pd.DataFrame(rows).to_csv(output_csv, index=False)
    return len(rows)


def main() -> None:
    parser = argparse.ArgumentParser()
    parser.add_argument("--host", default=os.getenv("DB_HOST", "127.0.0.1"))
    parser.add_argument("--port", type=int, default=int(os.getenv("DB_PORT", "3306")))
    parser.add_argument("--database", default=os.getenv("DB_DATABASE", "sentryops"))
    parser.add_argument("--user", default=os.getenv("DB_USERNAME", "sentry"))
    parser.add_argument("--password", default=os.getenv("DB_PASSWORD", "secret"))
    parser.add_argument("--raw-out", type=Path, default=Path("data/sync_logs.csv"))
    parser.add_argument("--features-out", type=Path, default=Path("data/features.csv"))
    parser.add_argument("--model-out", type=Path, default=Path("artifacts/failure_logistic.joblib"))
    parser.add_argument("--metrics-out", type=Path, default=Path("artifacts/failure_metrics.json"))
    args = parser.parse_args()

    count = export_sync_logs(args.raw_out, args.host, args.port, args.database, args.user, args.password)
    print(f"Exported {count} sync log rows to {args.raw_out}")
    if count < 40:
        raise SystemExit("Need at least 40 real sync_logs before training. Start the simulators and let them collect rows first.")

    subprocess.run([sys.executable, "ml/prepare_dataset.py", str(args.raw_out), str(args.features_out)], check=True)
    subprocess.run(
        [
            sys.executable,
            "ml/train_failure_model.py",
            str(args.features_out),
            "--model-out",
            str(args.model_out),
            "--metrics-out",
            str(args.metrics_out),
        ],
        check=True,
    )


if __name__ == "__main__":
    main()
