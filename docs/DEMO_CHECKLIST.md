# SentryOps Demo Checklist

> 7-part live demo covering the complete Rclone → API → Flutter pipeline with AI, alerting, and network resilience.

---

## 1. Architecture Overview (2 min)

Walk through the pipeline on a whiteboard or slide:

```
[VM] Rclone sync → rclone_parser.py → POST /api/sync-logs → [Laravel] → [MySQL]
                                                                       ↓
[Flutter App] ← GET /api/sync-logs/stats ← [Laravel] ← GET /api/servers
                                                              ↓
                                                    [AI Service :8001]
                                                    anomaly, forecast, risk
```

**Key talking points:**
- Agent runs on each VM (`systemd timer` or `cron`)
- Parses real rclone stdout/stderr
- POSTs structured JSON to Laravel API
- Retry 3× with outbox fallback
- Mobile app polls stats + triggers local notifications

---

## 2. Successful Backup (3 min)

**Setup:**
```bash
cd scripts/
export SENTRYOPS_INGEST_TOKEN="51c7e6a421fdcf585d73578e5987d62e5b791c8c56cad7e4"
export SERVER_ID=1
```

**Run the agent (dry-run with fixture):**
```bash
python rclone-backup-agent.py --dry-run --fixture fixtures/rclone_success.log
```

**Expected output:**
```json
{
  "server_id": 1,
  "status": "success",
  "volume_copied_bytes": 109950533,
  "duration_seconds": 300,
  "bandwidth_bps": 293207008.0,
  "files_transferred": 1250,
  "error_message": null,
  "started_at": "2026-07-29T...",
  "ended_at": "2026-07-29T..."
}
```

**Verify in Flutter:**
1. Open app → Login (`admin@gmsoft.local` / `password`)
2. Tap **Overview** tab
3. Volume chart shows data points; server list shows green status

✅ **Check:** Payload printed, server status green, chart rendered

---

## 3. Dashboard (2 min)

**Show:**
- Overview tab: summary cards (total runs, failed, volume)
- Volume line chart (fl_chart)
- Server list with health badges
- Pull-to-refresh works

**Navigation:**
- Overview → Thresholds → AI Insights tabs

✅ **Check:** At least 2 servers visible, volume chart has data, cards display numbers

---

## 4. Failure Scenario (3 min)

**Run the failure fixture:**
```bash
python rclone-backup-agent.py --dry-run --fixture fixtures/rclone_failure.log
```

**Expected:** `status: "failed"`, `error_message` contains "Rate Limit Exceeded"

**Activate real failure:** (requires rclone remote configured)
```bash
# Point to non-existent remote
export RCLONE_REMOTE="gdrive:invalid-remote"
python rclone-backup-agent.py
```

**In Flutter:**
1. After refresh, failed run appears
2. **Local notification fires:** "Backup Failed on <hostname>"
3. Tap bell icon → Notifications screen shows the alert

✅ **Check:** Red status badge, notification appears, notification history populated

---

## 5. Threshold Configuration (3 min)

**In Flutter:**
1. Tap **Thresholds** tab
2. Tap **Add Rule** FAB
3. Fill form:
   - Server: pick a server
   - Metric: `failed_runs`
   - Operator: `>`
   - Value: `0`
4. Save

**Trigger breach:**
- Run failure fixture again
- Refresh dashboard
- **Threshold notification fires:** "Alert: failed_runs threshold breached"
- Notifications screen shows the threshold alert

✅ **Check:** Threshold rule created, breach triggers notification, rule can be toggled/deleted

---

## 6. Network Outage / Outbox Recovery (4 min)

**Simulate outage:**
```bash
# Stop the backend or use a bad API URL
export SENTRYOPS_API_URL="http://localhost:9999"
python rclone-backup-agent.py --fixture fixtures/rclone_success.log
```

**Expected:**
- Agent retries 3× (immediate, 10s, 30s)
- All fail → payload saved to outbox
- Log: `"All 3 retries exhausted. Saving payload to outbox."`
- File created in `%TEMP%\sentryops-agent\outbox\report-*.json`

**Restore connection:**
```bash
export SENTRYOPS_API_URL="http://localhost:8000"
python rclone-backup-agent.py --process-outbox-only
```

**Expected:**
- Outbox file is posted to API
- File deleted after success
- Sync log appears in database

✅ **Check:** Retries logged, outbox file created, flush succeeds, data not lost

---

## 7. AI Enhancements (2 min)

**Show AI insights in Flutter:**
1. Tap **AI Insights** tab
2. Walk through:
   - AI header card with confidence score
   - Priority servers with risk scores
   - Anomaly detection (statistical outlier flags on volume/duration/bandwidth)
   - 7-day volume forecast (moving-average trend chart)
   - Failure risk scoring (Logistic Regression trained on real cron data)

**Optional (if running AI service):**
```bash
curl http://localhost:8001/insights/summary
```

✅ **Check:** AI tab loads, anomalies visible, forecast chart rendered, risk scores shown

---

## Demo Environment Requirements

| Item | Check |
|------|-------|
| Docker running (mysql, backend, ai-service) | ☐ |
| Flutter app connected to backend | ☐ |
| 2+ servers seeded in DB | ☐ |
| `scripts/` directory with fixtures | ☐ |
| Python 3.10+ with `requests` installed | ☐ |
| `INGEST_API_TOKEN` matches in backend `.env` (new token `51c7e6a4...`) | ☐ |
| Notification permissions granted (mobile) | ☐ |
| Rclone installed (for live rclone test) | Optional |

## Quick Command Reference

```bash
# Test parser
cd scripts && python -m pytest test_rclone_parser.py -v

# Test agent
cd scripts && python -m pytest test_rclone_agent.py -v

# Dry-run with fixture
python rclone-backup-agent.py --dry-run --fixture fixtures/rclone_success.log

# Process outbox
python rclone-backup-agent.py --process-outbox-only

# Run all tests
cd scripts && python -m pytest test_rclone_parser.py test_rclone_agent.py -v
```
