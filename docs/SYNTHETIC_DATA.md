# Synthetic Data Notice

The original ~400 synthetic rows (created 2026-07-15 to 2026-07-26) were used to bootstrap development and were **archived and deleted from the production database** (exported CSV kept in `ml/data/archive/synthetic_and_test_sync_logs_20260802.csv`).

**Real cron-driven data** (from VM1/VM2 agents) began 2026-07-30 (sync_log IDs 602+) and is now the only data in `sync_logs`.

## Current state (as of 2026-08-03)

- `sync_logs` contains 69 real rows (60 success / 9 failed) at the time of the last retrain.
- 7 failures were injected kill tests (SIGTERM mid-transfer); 3 are rclone **retry-recovered** runs (1372, 1382, 1388): a transient Google Drive error made the first attempt fail, rclone retried and the backup **completed** on attempt 2/3, but rclone still exits with code 1 whenever any attempt errored. Since 2026-08-03 the parser (`scripts/rclone_parser.py`) reports these as `Backup completed on retry after transient errors (rclone exited with code 1)` instead of rclone's confusing `Attempt 2/3 succeeded` message, with a `recovered: true` flag.
- The failure model (`ai-service/models/failure_logistic.joblib`) was **retrained on the real dataset** (2026-08-03) via `ml/export_and_train.py` — temporal 80/20 split, leakage-safe rolling features. Metrics (honest, small data): AUC 0.455, AP 0.327, accuracy 69% on 13 test rows.
- Anomaly detection and forecasting are statistical (outlier detection on volume/duration/bandwidth, moving-average trend); the old `anomaly_isolation_forest` and `forecast_holt_winters` artifacts were removed.
