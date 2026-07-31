# Synthetic Data Notice

The `sync_logs` table contains ~400 synthetic rows (created 2026-07-15 to 2026-07-26) used to bootstrap the AI models with realistic backup patterns for development. These rows have realistic volume/duration/bandwidth distributions but synthetic timestamps.

**Real cron-driven data** (from VM1/VM2 agents) began 2026-07-30 (sync_log IDs 602+).

## Cleanup Schedule
Once ≥50 real rows accumulate (expected by 2026-08-01), the synthetic data should be archived (exported to CSV for reference) and then deleted to keep the production database clean.

Until then, the AI service uses the combined synthetic+real dataset for anomaly detection baselines and forecasting, which is acceptable and expected.
