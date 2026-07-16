# Realistic telemetry pipeline

The simulator posts each completed run to Laravel and persists its evolving disk state in `/state/server.json`.

## Prepare simulated servers

Create server rows with IDs 1, 2, and 3 in `servers` before starting the profile. The `server_id` is a foreign key; the simulator will reject unknown IDs.

```bash
docker compose --profile simulators up -d
```

The three containers post one run every 30 seconds, producing about 360 rows per hour. Use 60 seconds for a lower-load run. To stop only the simulators:

```bash
docker compose --profile simulators stop sim-server-1 sim-server-2 sim-server-3
```

## Export and train

Export `ml/export_sync_logs.sql` to `data/sync_logs.csv`, then build leakage-safe features:

```bash
python ml/prepare_dataset.py data/sync_logs.csv data/features.csv
python ml/train_failure_model.py data/features.csv
```

The feature builder shifts all rolling values by one run, so the target run cannot leak into its own predictors. The trainer sorts by `started_at`, trains on the first 80 percent, and evaluates on the final 20 percent.