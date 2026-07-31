# SentryOps — TESTING_EFFICIENCY

Standalone performance + correctness test suite for the SentryOps platform.
No application code was modified — everything lives in this folder.

## What's inside

| File | Purpose |
|------|---------|
| `SyncLogApiTest.php` | Pest 5 API tests (ingest, stats, servers, thresholds, AI recommendations) |
| `load-test-k6.js` | k6 load test: backup agents + dashboard + AI service, 15 VUs ramp |
| `stress-test-k6.js` | k6 stress test: 50 concurrent agents hammering ingest |
| `run-tests.ps1` | Windows/PowerShell runner (`.\run-tests.ps1 [pest\|k6\|stress\|all]`) |
| `run-tests.sh` | Linux/CI runner (`./run-tests.sh [pest\|k6\|stress\|all]`) |

## Prerequisites

**Pest 5** (backend is NOT pre-configured for Pest — one-time setup, dev-only):

```bash
cd backend
composer require pestphp/pest --dev
```

**k6** (Windows):
```powershell
winget install k6
# or
choco install k6
```

**Environment** (already in `backend/.env`):
- `INGEST_API_TOKEN=changeme-ingest-token`
- Backend reachable at `http://192.168.31.157:8000`
- AI service exposed at `http://127.0.0.1:8001` (docker-compose)
- k6 logins as `admin@gmsoft.local` / `password` (override with `-e ADMIN_EMAIL` / `-e ADMIN_PASSWORD`)

## Run

```powershell
# Windows
.\run-tests.ps1 all

# Linux
./run-tests.sh all
```

Or individually:

```powershell
# Pest: correctness first
cd backend
vendor\bin\pest ..\TESTING_EFFICIENCY\SyncLogApiTest.php

# k6 baseline
k6 run -e BASE_URL=http://192.168.31.157:8000 -e AI_URL=http://127.0.0.1:8001 TESTING_EFFICIENCY\load-test-k6.js

# k6 stress (needs backend up)
k6 run -e BASE_URL=http://192.168.31.157:8000 TESTING_EFFICIENCY\stress-test-k6.js

# Save k6 JSON results
k6 run --out json=results.json TESTING_EFFICIENCY\load-test-k6.js
```

## What the tests verify

### Pest (SyncLogApiTest.php)
- Ingest auth: no token / wrong token → 401; valid token → 201
- Validation: missing fields, unknown server, bad status, negative bytes → 422
- `GET /api/sync-logs` pagination, `GET /api/sync-logs/stats` aggregates
- `GET /api/servers/{server}/sync-logs` per-server filter
- `GET /api/servers` per-server run/failure counts
- Alert thresholds: create + list
- AI recommendations: list, apply (`create_threshold` → alert_thresholds row), ignore
- Data integrity: 100 concurrent-style writes are persisted exactly; read-only endpoints don't mutate

### k6
- **Load**: 5→15 VUs over 7 min. Thresholds: p95 <500ms, p99 <1s, ingest success >95%
- **Stress**: 50 concurrent agents POSTing sync logs. Thresholds: ingest success >95%, p95 <1s
- A single login in `setup()` supplies the Sanctum bearer token for dashboard endpoints

## Performance targets

| Endpoint | p95 | p99 | Success % |
|----------|-----|-----|-----------|
| POST /api/sync-logs | <500ms | <1s | >99% |
| GET /api/servers | <200ms | <500ms | 100% |
| GET /api/sync-logs/stats | <300ms | <800ms | 100% |
| GET /insights/summary (AI) | <2s | <5s | >95% |
| GET /insights/failure-risk (AI) | <1s | <2s | >95% |

## Notes / differences from original draft

- No model factories exist in the backend (only `UserFactory`), so tests create rows directly.
- All read endpoints require `auth:sanctum` — tests use `Sanctum::actingAs`, k6 uses a real login.
- Real routes: `/api/ai/recommendations/{id}/apply`, `/api/servers/{server}/sync-logs`.
- Pest is not yet installed in `backend/` — run `composer require pestphp/pest --dev` once.
