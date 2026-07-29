# SentryOps Rclone Backup Agent

A monitoring agent that invokes Rclone sync, parses its output, and reports results to the SentryOps Laravel API.

## Files

| File | Purpose |
|------|---------|
| `rclone_backup_agent.py` | Main agent module (importable) |
| `rclone-backup-agent.py` | CLI entry-point shim (calls `main()`) |
| `test_rclone_agent.py` | 20 tests (fixture parsing, payload schema, HTTP mocks, outbox/retry) |
| `fixtures/` | Sample rclone output logs for testing |

## Requirements

- Python 3.10+
- `requests` library (`pip install requests`)
- Rclone installed and configured (see below)

## Quick Start (Dry-Run)

Test the agent without real Rclone by using a fixture:

```bash
cd scripts/

python rclone-backup-agent.py --dry-run --fixture fixtures/rclone_success.log
python rclone-backup-agent.py --dry-run --fixture fixtures/rclone_failure.log
python rclone-backup-agent.py --dry-run --fixture fixtures/rclone_partial.log
```

The agent prints the JSON payload that would be POSTed to the API.

## Environment Variables

| Variable | Required | Default | Description |
|----------|----------|---------|-------------|
| `SENTRYOPS_INGEST_TOKEN` | Yes | — | Token sent as `X-Ingest-Token` header |
| `RCLONE_REMOTE` | Yes* | — | e.g. `gdrive:SentryOps-Demo/prod-backup-01` |
| `BACKUP_SOURCE` | Yes* | — | Local directory to back up |
| `SERVER_HOSTNAME` | No | `socket.gethostname()` | Hostname for display / API lookup |
| `SERVER_ID` | No | — | Server's database ID in SentryOps (avoids API lookup) |
| `SENTRYOPS_API_URL` | No | `http://localhost:8080` | Laravel API base URL |
| `RCLONE_PATH` | No | `rclone` | Path to rclone binary |
| `SENTRYOPS_LOG_FILE` | No | `/var/log/sentryops-agent.log` | Local agent log file |

\* Not required in `--dry-run --fixture` mode.

## Installing Rclone

### Windows

```powershell
winget install Rclone.Rclone
```

Or download from https://rclone.org/downloads/ and add to PATH.

### Linux (Debian/Ubuntu)

```bash
sudo apt install rclone
```

Or download the binary from https://rclone.org/install/.

### macOS

```bash
brew install rclone
```

## Configuring Google Drive Remote

```bash
rclone config
```

Follow the interactive prompts:
1. `n` (new remote)
2. Name: `gdrive`
3. Type: `google drive`
4. Follow the OAuth flow (pops a browser window)
5. Accept defaults for remaining options

Verify:

```bash
rclone ls gdrive:
```

## Testing the Agent End-to-End

### 1. Create a Server record in SentryOps

Use the Laravel Tinker or a database tool to add a server:

```bash
cd backend
php artisan tinker
```

```php
App\Models\Server::create([
    'name' => 'Production Server 01',
    'hostname' => gethostname(),
    'rclone_remote' => 'gdrive:SentryOps-Demo/prod-backup-01',
    'status' => 'active',
]);
```

Note the `id` of the created server.

### 2. Configure and run the agent

```bash
export SENTRYOPS_INGEST_TOKEN="your-ingest-token-here"
export RCLONE_REMOTE="gdrive:SentryOps-Demo/prod-backup-01"
export BACKUP_SOURCE="/path/to/important/data"
export SERVER_HOSTNAME="$(hostname)"
export SERVER_ID="1"
export SENTRYOPS_API_URL="http://your-server:8080"

python scripts/rclone-backup-agent.py
```

### 3. Check results

Visit `http://your-server:8080/api/sync-logs` (behind auth) or view the dashboard.

## Setting Up Cron (Linux)

```bash
crontab -e
```

Add a line to run every hour:

```cron
0 * * * * /usr/bin/python3 /opt/sentryops/scripts/rclone-backup-agent.py >> /var/log/sentryops-agent-cron.log 2>&1
```

## Setting Up Systemd Service (Linux)

Create `/etc/systemd/system/sentryops-agent.service`:

```ini
[Unit]
Description=SentryOps Rclone Backup Agent
After=network.target

[Service]
Type=oneshot
ExecStart=/usr/bin/python3 /opt/sentryops/scripts/rclone-backup-agent.py
Environment=SENTRYOPS_INGEST_TOKEN=your-token
Environment=RCLONE_REMOTE=gdrive:SentryOps-Demo/prod-backup-01
Environment=BACKUP_SOURCE=/path/to/data
Environment=SERVER_HOSTNAME=%H
Environment=SERVER_ID=1
Environment=SENTRYOPS_API_URL=http://localhost:8080
StandardOutput=append:/var/log/sentryops-agent.log
StandardError=append:/var/log/sentryops-agent.log

[Install]
WantedBy=multi-user.target
```

Then create a timer to run hourly:

```bash
# /etc/systemd/system/sentryops-agent.timer
[Unit]
Description=Run SentryOps agent hourly

[Timer]
OnCalendar=hourly
Persistent=true

[Install]
WantedBy=timers.target
```

Enable and start:

```bash
sudo systemctl daemon-reload
sudo systemctl enable sentryops-agent.timer
sudo systemctl start sentryops-agent.timer
```

## Security Warnings

- **Never commit tokens or secrets** to version control
- Use environment variables or a `.env` file (add to `.gitignore`)
- Restrict access to `/var/log/sentryops-agent.log` — it contains server IDs and metadata
- The `X-Ingest-Token` header authenticates the agent to the API; treat it like a password
- Rotate tokens periodically

## Payload Schema

The agent sends this JSON to `POST /api/sync-logs`:

```json
{
  "server_id": 1,
  "status": "success",
  "volume_copied_bytes": 109950533,
  "duration_seconds": 300,
  "bandwidth_bps": 293207008.0,
  "files_transferred": 1250,
  "error_message": null,
  "started_at": "2026-07-29T12:00:00+00:00",
  "ended_at": "2026-07-29T12:05:00+00:00"
}
```

This matches the `SyncLogController@store` validation rules exactly.

## Outbox & Retry Mechanism

The agent includes an outbox queue and automatic retry logic to survive transient network/API outages without losing data.

### Retry Policy

When `POST /api/sync-logs` fails, the agent retries up to 3 times:

1. **Immediately** — no delay
2. **After 10 seconds**
3. **After 30 seconds**

If all retries are exhausted, the payload is saved to the outbox directory for later delivery.

### Error Classification

| HTTP / Error | Behavior |
|---|---|
| 401, 403 (auth) | Logged + exception raised — **not** saved to outbox |
| 422, 413 (bad payload) | Logged + exception raised — **not** saved to outbox |
| 5xx, connection refused, timeout | All retries attempted, then saved to outbox |

### Outbox Directory

- **Linux default:** `/var/lib/sentryops-agent/outbox/`
- **Windows default:** `%TEMP%/sentryops-agent/outbox/`
- **Override:** `SENTRYOPS_OUTBOX_DIR` environment variable

Failed payloads are stored as JSON files with the format `report-YYYYMMDD-HHMMSS-XXXXX.json`.

### Outbox Flush

At the **start** of each agent run (before the new Rclone backup), the agent:

1. Lists all files in the outbox directory
2. Attempts to `POST` each payload to the API
3. On success — deletes the file
4. On failure — keeps the file for the next run

### `--process-outbox-only` Flag

Processes the outbox directory without running a new backup. Useful for cron jobs that retry independently:

```bash
python rclone-backup-agent.py --process-outbox-only
```

### Testing Outbox/Retry

```bash
cd scripts/
python -m pytest test_rclone_agent.py -v -k "outbox or retry or process_outbox"
```

This runs 7 dedicated tests that simulate:
- API down → payload saved to outbox
- Request timeout → payload saved to outbox
- 401/422 → payload NOT saved to outbox
- Outbox flush success → file deleted
- Outbox flush failure → file kept
- `--process-outbox-only` behavior
- Retry exhaustion on 5xx → outbox

## Environment Variables (additional)

| Variable | Default | Description |
|---|---|---|
| `SENTRYOPS_OUTBOX_DIR` | Platform-specific | Override the outbox directory path |

## Architecture

```
┌──────────────┐     rclone sync -v     ┌───────────┐
│  BACKUP_SOURCE │ ──────────────────→  │  RCLONE   │
│  (local dir)   │                      │  remote   │
└──────────────┘                      └───────────┘
       │                                     │
       │ stdout/stderr                       │
       ▼                                     │
┌──────────────────┐                        │
│ parse_rclone_     │ ←─────────────────────┘
│ output(text)      │
└──────┬───────────┘
       │ parsed dict
       ▼
┌──────────────────┐
│ build_payload()   │
└──────┬───────────┘
       │ JSON
       ▼
┌──────────────────┐
│ POST /api/sync-  │ ──→ SentryOps Laravel API
│ logs             │
└──────────────────┘
```
