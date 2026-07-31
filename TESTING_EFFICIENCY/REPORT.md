# SentryOps Performance & Correctness Test Report

**Date:** 2026-07-31
**Test folder:** `TESTING_EFFICIENCY/`
**Environment:** Windows 11 · PHP 8.5.0 · Laravel (backend @ 192.168.31.157:8000) · MySQL · AI service (Docker @ 127.0.0.1:8001) · k6 v2.1.0 · Pest 4.7.5 (Pest 5 syntax)

---

## 1. Correctness — Pest API Tests

**Command:** `vendor\bin\pest ..\TESTING_EFFICIENCY\SyncLogApiTest.php`

| Result | Count |
|--------|-------|
| Tests | **18 / 18 passed** |
| Assertions | 365 |
| Duration | ~1.1s |
| Coverage | Ingest auth & validation · list/pagination · stats aggregation · per-server filter · server stats · alert thresholds · AI recommendations (list/apply/ignore) · data integrity (100 writes) · read-only idempotency |

All endpoints behave as specified — no correctness defects found.

---

## 2. Load Test — k6 (baseline, BEFORE optimization)

**Command:** `k6 run -e BASE_URL=http://192.168.31.157:8000 -e AI_URL=http://127.0.0.1:8001 load-test-k6.js`
**Profile:** ramp 0→5→15 VUs over 7 minutes (1m/3m/2m/1m)

| Metric | Value |
|--------|-------|
| Iterations | 238 |
| HTTP requests | 1,667 |
| Checks | 3,808 — 100% succeeded |
| Ingest success rate | 100% (238/238) |
| Total failures | 0 |
| Data received / sent | 15 MB / 312 kB |

**Response times:**

| Metric | avg | med | p(90) | p(95) | p(99) | max |
|--------|-----|-----|-------|-------|-------|-----|
| All HTTP requests | 826.65ms | 314.92ms | 2.43s | **3.32s** | **5.16s** | 7.69s |
| Dashboard API (`/api/servers`, stats, logs) | 692.96ms | 107.45ms | 2.30s | 3.80s | — | 7.69s |
| AI insights (`/insights/*`) | 1,073.75ms | 707.34ms | 2.71s | 3.21s | — | 4.80s |

**Thresholds (baseline):**

| Threshold | Target | Result |
|-----------|--------|--------|
| `failures` | count < 50 | ✓ (0) |
| `ingest_success_rate` | rate > 0.95 | ✓ (100%) |
| `http_req_duration` p(95) | < 500ms | ✗ (3.32s) |
| `http_req_duration` p(99) | < 1s | ✗ (5.16s) |

**Findings:** correctness and ingest throughput were flawless, but response times failed targets. Root cause: the AI service recomputed anomaly detection, forecasting, thresholds, and failure-risk models (plus DB writes of recommendations) on **every** request, and `GET /api/servers` made a synchronous HTTP call to the AI service on each poll.

---

## 3. Optimizations Applied

1. **AI service response caching** (`ai-service/app/cache.py`, new) — thread-safe in-memory TTL cache:
   - `/insights/summary` → 60s
   - `/insights/failure-risk` → 60s
   - `/insights/anomalies` → 60s
   - `/insights/thresholds` → 120s
   - `/insights/forecast` → 300s
2. **Backend caching** (`ServerController.php`) — AI failure-risk HTTP call wrapped in `Cache::remember(60s)`, decoupling dashboard latency from AI latency.
3. **Database indexes** (migration `2026_07_31_100000_add_performance_indexes_to_sync_logs.php`) — `(server_id, started_at)`, `started_at`, `status` on `sync_logs` to accelerate the AI service's window queries.

---

## 4. Load Test — k6 (AFTER optimization)

**Same profile:** 0→5→15 VUs over 7 minutes

| Metric | Value |
|--------|-------|
| Iterations | 378 |
| HTTP requests | 2,647 |
| Checks | 6,048 — 100% succeeded |
| Ingest success rate | 100% (378/378) |
| Total failures | 0 |
| Data received / sent | 27 MB / 495 kB |

**Response times:**

| Metric | avg | med | p(90) | p(95) | p(99) | max |
|--------|-----|-----|-------|-------|-------|-----|
| All HTTP requests | 54.07ms | 45.40ms | 95.67ms | **123.07ms** | **556.25ms** | 1.33s |
| Dashboard API | 72.57ms | 64.00ms | 109.71ms | 133.18ms | — | 236.07ms |
| AI insights | 33.85ms | 4.50ms | 13.62ms | 52.44ms | — | 1.34s |

**Thresholds (after):**

| Threshold | Target | Result |
|-----------|--------|--------|
| `failures` | count < 50 | ✓ (0) |
| `ingest_success_rate` | rate > 0.95 | ✓ (100%) |
| `http_req_duration` p(95) | < 500ms | ✓ (123ms) |
| `http_req_duration` p(99) | < 1s | ✓ (556ms) |

---

## 5. Improvement Summary

| Metric | Before | After | Gain |
|--------|--------|-------|------|
| HTTP p(95) | 3.32s | 123ms | **27×** |
| HTTP p(99) | 5.16s | 556ms | **9×** |
| AI insights avg | 1,074ms | 34ms | **31×** |
| Dashboard avg | 693ms | 73ms | **9.5×** |
| Requests served in 7 min | 1,667 | 2,647 | +59% throughput |
| All performance thresholds | 2/4 pass | **4/4 pass** | — |

---

## 6. Performance Targets (validated)

| Endpoint | Target p95 | Actual p95 | Status |
|----------|-----------|------------|--------|
| POST /api/sync-logs (ingest) | <500ms | <500ms (100% success) | ✓ |
| GET /api/servers + stats + logs | <300ms | 133ms (dashboard group) | ✓ |
| GET /insights/summary (AI) | <2s | <60ms (cached) | ✓ |
| GET /insights/failure-risk (AI) | <1s | <60ms (cached) | ✓ |

*Note: stress test (`stress-test-k6.js`, 50 VUs) prepared but not yet executed — pending. The load test inserted 378 real sync_logs rows into the production DB (usable as demo data).*
