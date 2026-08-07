# SentryOps — Server Backup Monitoring & AI Insights

> A full-stack server backup monitoring platform with AI-driven anomaly detection, failure prediction, volume forecasting, and multi-channel client support (Flutter mobile app + React web dashboard).

---

## Table of Contents

- [Architecture Overview](#architecture-overview)
- [Tech Stack](#tech-stack)
- [Directory Structure](#directory-structure)
- [Backend — Laravel API](#backend--laravel-api)
- [AI Service — Python / FastAPI](#ai-service--python--fastapi)
- [Flutter Mobile App](#flutter-mobile-app)
- [React Web Dashboard](#react-web-dashboard)
- [Infrastructure (Docker)](#infrastructure-docker)
- [Data Flow](#data-flow)
- [Getting Started](#getting-started)
- [Next Steps & Recommendations](#next-steps--recommendations)

---

## Architecture Overview

```
┌─────────────────────────────────────────────────────────────────────┐
                          CLIENTS
┌──────────────┐  ┌──────────────────┐  ┌───────────────────────────┐
│  Flutter App  │  │  React Web SPA   │  │  Rclone Backup Agent (×N) │
│  (mobile/lib) │  │  (resources/js)  │  │  (scripts/)               │
│  Port :8080   │  │  Inertia.js      │  │  runs on each VM          │
└──────┬───────┘  └────────┬─────────┘  │  POST /api/sync-logs       │
       │                   │            └───────────┬───────────────┘
       │    ┌──────────────┴──────────────┐         │
       │    │      LARAVEL BACKEND         │         │
       │    │  (backend/)                  │         │
       │    │  Port :8080                  │◄────────┘
       │    │  Sanctum API + Inertia SPA  │
       │    │  Auth, CRUD, Recommendations│
       │    └──────────────┬──────────────┘
       │                   │ DB
       ▼                   ▼
┌──────────────┐   ┌──────────────┐
│  AI SERVICE   │   │   MySQL 8.4  │
│  FastAPI      │   │   Port :3306 │
│  Port :8001   │   │              │
│  ┌──────────┐ │   │              │
│  │ Isolation│ │   │              │
│  │ Forest   │ │   │              │
│  │ Holt-Win.│ │◄──┤              │
│  │ Logistic │ │   │              │
│  │ Regress. │ │   │              │
│  └──────────┘ │   └──────────────┘
└──────────────┘
```

**Key design decision:** The AI service queries MySQL directly (independent of Laravel). This decouples ML workloads from the main backend, allowing separate scaling and zero impact on API responsiveness.

---

## Tech Stack

| Layer | Technology | Version |
|-------|-----------|---------|
| Backend | Laravel (PHP) | 12 / PHP 8.5 |
| API Auth | Laravel Sanctum + Fortify | Bearer tokens, Web sessions |
| Database | MySQL | 8.4 |
| AI Service | Python FastAPI (Uvicorn) | 3.12 |
| ML | scikit-learn, statsmodels, joblib | Isolation Forest, Holt-Winters, Logistic Regression |
| Mobile | Flutter | 3.7.2+ (Dart) |
| Web | React + Inertia.js | React 19, Inertia 3 |
| CSS | Tailwind CSS | 4 |
| Build | Vite | 8 |
| State (Mobile) | Provider (ChangeNotifier) | 6.1 |
| HTTP (Mobile) | Dio | 5.7 |
| Charts (Mobile) | fl_chart | 0.69 |
| Notifications | flutter_local_notifications | 18.0 |
| Containerization | Docker + Docker Compose | — |
| DB Admin | phpMyAdmin | latest |

---

## Directory Structure

```
SentryOps/
├── ai-service/              # Python FastAPI AI microservice
│   ├── app/
│   │   ├── main.py          # API endpoints + summary orchestration
│   │   ├── config.py        # Pydantic settings (env vars)
│   │   ├── db.py            # MySQL/SQLite dual-dialect queries
│   │   ├── cache.py         # Thread-safe in-memory TTL cache (60–300s per endpoint)
│   │   ├── anomaly.py       # Isolation Forest + Z-score detection
│   │   ├── forecast.py      # Holt-Winters volume + linear disk projection
│   │   ├── predictive.py    # Heuristic failure risk rules
│   │   ├── predictor.py     # Pre-trained Logistic Regression scorer
│   │   ├── thresholds.py    # Statistical percentile threshold suggestions
│   │   ├── runbooks.py      # Decision-tree runbook generation
│   │   └── utils.py         # SHA-256 recommendation IDs
│   ├── models/              # Trained .joblib artifacts
│   ├── Dockerfile
│   └── requirements.txt
│
├── backend/                 # Laravel API + Inertia web dashboard
│   ├── app/
│   │   ├── Console/Commands/
│   │   │   └── GenerateBackupLogs.php   # Test data generator
│   │   ├── Http/Controllers/
│   │   │   ├── AuthController.php       # 7 auth endpoints
│   │   │   ├── ServerController.php     # Server CRUD + health
│   │   │   ├── SyncLogController.php    # Log ingest + retrieval
│   │   │   ├── AlertThresholdController.php  # Threshold CRUD
│   │   │   ├── AiRecommendationController.php # AI recs + feedback
│   │   │   └── Settings/               # Profile + security
│   │   ├── Models/             # 11 Eloquent models
│   │   ├── Notifications/      # CustomResetPassword, CustomVerifyEmail
│   │   └── Providers/
│   │       ├── AppServiceProvider.php  # Mailtrap transport
│   │       └── FortifyServiceProvider.php
│   ├── config/               # 12 config files
│   ├── database/
│   │   ├── migrations/       # 17 migration files
│   │   └── seeders/          # DatabaseSeeder, AiRecommendationSeeder
│   ├── routes/
│   │   ├── api.php           # 27 API routes
│   │   ├── web.php           # 4 web pages
│   │   └── settings.php      # 8 settings routes
│   ├── resources/
│   │   ├── js/               # React/Inertia SPA (134 files)
│   │   └── views/            # Blade + mail templates
│   └── Dockerfile
│
├── mobile/                   # Flutter mobile app
│   └── lib/
│       ├── main.dart         # App entry, routes, providers, shell
│       ├── models/           # Server, SyncLog, AlertThreshold
│       ├── providers/        # 6 ChangeNotifier providers
│       ├── screens/          # 14 screens
│       ├── services/         # API, notifications, push, biometric, cache
│       ├── l10n/             # app_en.arb / app_fr.arb + generated (gen_l10n)
│       └── theme/            # AppColors, text theme
│
├── docker-compose.yml        # 5 services (mysql, backend, ai, pma) + 3 simulators (profile-only)
├── scripts/
│   ├── rclone_parser.py       # Parse rclone stdout/stderr → structured dict
│   ├── rclone_backup_agent.py # Agent that runs rclone sync & POSTs to API
│   ├── rclone-backup-agent.py # CLI entry-point shim
│   ├── README_agent.md        # Agent deployment docs
│   └── bootstrap_servers.py   # Seed servers in DB
├── ml/                       # Backup telemetry simulation + model training
│   ├── export_sync_logs.sql  # SQLite export of sync_logs
│   ├── prepare_dataset.py    # Builds leakage-safe feature rows
│   ├── train_failure_model.py# Trains + evaluates logistic regression
│   └── README.md             # Simulator & training pipeline docs
├── TESTING_EFFICIENCY/       # Standalone Pest 5 + k6 test suite (dev-only, untracked)
│   ├── SyncLogApiTest.php    # 18 Pest 5 API tests (ingest, stats, thresholds, AI recs)
│   ├── load-test-k6.js       # k6 load test: 0→5→15 VUs, 7-min ramp
│   ├── stress-test-k6.js     # k6 stress test: 50 concurrent agents → ingest
│   ├── run-tests.ps1 / .sh   # Cross-platform runners (pest|k6|stress|all)
│   └── REPORT.md             # 27× p95 gain after caching + index optimizations
├── docs/
│   ├── PLAN.md
│   └── DEMO_CHECKLIST.md
```

---

## Backend — Laravel API

### Authentication (7 layers)

| Layer | Mechanism | Scope |
|-------|-----------|-------|
| Sanctum Bearer Token | `Authorization: Bearer <token>` | All 19 protected API routes |
| Web Session | Laravel `auth` middleware | Settings/dashboard pages |
| Header Token | `X-Ingest-Token` (hash_equals) | Sync log ingestion |
| Email Verification | `verified` middleware | Dashboard, profile delete, security |
| Password Confirmation | `RequirePassword` middleware | Security settings page |
| 2FA Gate | `PartialAuthToken` model | Login → 2FA → full token |
| Fortify | Built-in auth scaffolding | Registration, 2FA, passkeys |

### API Endpoints (39 total)

**Public Auth (7):**
| Method | URI | Purpose |
|--------|-----|---------|
| POST | `/api/auth/login` | Login with email/password, returns token or 2FA gate |
| POST | `/api/auth/two-factor-challenge` | Verify TOTP code |
| POST | `/api/auth/two-factor-recovery` | Verify recovery code |
| POST | `/api/auth/forgot-password` | Send 6-digit reset code |
| POST | `/api/auth/reset-password` | Validate code + set new password |
| POST | `/api/auth/resend-verification` | Resend 6-digit verification code |
| POST | `/api/auth/verify-email` | Verify email with 6-digit code |

**Ingestion (1):**
| Method | URI | Auth | Purpose |
|--------|-----|------|---------|
| POST | `/api/sync-logs` | X-Ingest-Token | Ingest backup sync log records |

**Protected (19):**
| Method | URI | Purpose |
|--------|-----|---------|
| GET | `/api/servers` | List servers with computed health (calls AI service for failure risk) |
| GET | `/api/servers/{id}` | Server detail with sync logs |
| GET | `/api/sync-logs` | Paginated sync logs |
| GET | `/api/sync-logs/stats` | Aggregated stats (volume, runs, failures) |
| GET | `/api/servers/{id}/sync-logs` | Per-server sync logs |
| GET/POST/PUT/DELETE | `/api/alert-thresholds` | Full CRUD for alert rules |
| GET/POST | `/api/ai/recommendations` | List + apply + ignore + feedback |
| GET | `/api/ai/performance` | AI performance metrics |
| POST/DELETE | `/api/ai/whitelist` | Anomaly suppression rules |
| GET | `/api/auth/user` | Current user profile |
| POST | `/api/auth/logout` | Revoke token |

### Database Schema (11 tables)

```
users ──┬──< passkeys              (WebAuthn credentials)
        ├──< ai_feedback           (user feedback on recommendations)
        ├──< partial_auth_tokens   (2FA gate tokens)
        ├──< anomaly_whitelist     (suppressed signals)
        └──< ai_recommendations    (applied-by user)

servers ──┬──< sync_logs                (backup run history)
          ├──< alert_thresholds         (user-defined alert rules)
          ├──< ai_recommendations       (AI-suggested actions)
          ├──< anomaly_whitelist        (per-server suppression)
          └──< ai_recommendation_actions (concrete action records)

ai_recommendations ──< ai_feedback      (N ratings per rec)
ai_performance                          (standalone daily aggregates)
password_reset_tokens / sessions        (standard Laravel auth infra)
```

### Notifications

| Notification | Trigger | Content | Delivery |
|-------------|---------|---------|----------|
| CustomResetPassword | Forgot password request | 6-digit numeric code, 60-min expiry | Mailtrap API |
| CustomVerifyEmail | Registration / resend | 6-digit numeric code, 30-min expiry | Mailtrap API |

Uses Mailtrap Sending API for actual delivery. Custom mail transport registered via `Mail::extend('mailtrap')` in `AppServiceProvider`.

---

## AI Service — Python / FastAPI

### Endpoints

| Route | Purpose | Returns |
|-------|---------|---------|
| `GET /health` | Liveness check | `{"status": "ok"}` |
| `GET /insights/summary` | Combined AI snapshot — runs all models | Summary card, priority servers, anomalies, forecast, threshold suggestions, failure risk, predictive alerts |
| `GET /insights/anomalies` | Isolation Forest anomaly detection | List of flagged sync runs with scores |
| `GET /insights/forecast` | Holt-Winters volume forecast + disk projection | 7-day volume predictions, cumulative disk trend |
| `GET /insights/failure-risk` | Pre-trained logistic regression scoring | Failure probability per server |
| `GET /insights/thresholds` | Statistical alert threshold suggestions | P5/P95 based thresholds per metric |
| `GET /insights/whitelist` | Read anomaly suppression rules | Current whitelist patterns |
| `GET /insights/config` | Current AI configuration | Parameters and model availability |

### ML Models

| Module | Algorithm | Library | Training | Purpose |
|--------|-----------|---------|----------|---------|
| `anomaly.py` | Isolation Forest | scikit-learn | Online (fits per request) | Flags statistical outliers in 4 metrics |
| `anomaly.py` | Z-score (fallback) | numpy | Online | Fallback when < 28 samples |
| `forecast.py` | Holt-Winters Additive Trend | statsmodels | Online | Daily backup volume forecast |
| `forecast.py` | Linear Regression (fallback) | numpy | Online | Fallback if Holt-Winters diverges |
| `predictor.py` | Logistic Regression | sklearn/joblib | **Pre-trained** | Failure probability per sync run (16 features, threshold ≥ 0.5) |
| `predictive.py` | Heuristic rules | — | Online | Impending failure risk tiers |
| `thresholds.py` | Percentile stats | pandas | Online | Dynamic alert thresholds |
| `runbooks.py` | Decision tree | — | Online | Runbook action generation |

### Failure Prediction (Logistic Regression)

The only **pre-trained** model. Built offline with `ml/` pipeline, served by `predictor.py`:

- **Training** (`ml/train_failure_model.py`): a scikit-learn `Pipeline` of `StandardScaler → LogisticRegression(max_iter=2000, class_weight="balanced")`, trained on a chronological 80/20 split (no temporal leakage). Evaluated via ROC-AUC, average precision, and a confusion matrix; artifact + metrics written to `artifacts/failure_logistic.joblib` / `failure_metrics.json`.
- **Scoring** (`predictor.py`): for each server, the latest sync run's 16 features are fed through the scaler, then `predict_proba()[:, 1]` yields `failure_probability`. A run is flagged `predicted_failure` when the probability reaches **≥ 0.5**. Lags `lag_1/2/3/12` are computed per-server from normalized volume so the current run never leaks into its own predictors.
- **Missing model:** if the artifact is absent, the endpoint returns `model_available: false` and empty predictions.

**16 features** (from `ml/` feature builder): `volume_gb, duration_seconds, bandwidth_mbps, files_log1p, hour, day_of_week, is_weekend, hour_sin, hour_cos, failure_rate_prev_3, failure_rate_prev_10, volume_gb_mean_prev_3, volume_gb_mean_prev_10, bandwidth_mbps_mean_prev_3, bandwidth_mbps_mean_prev_10, runs_seen`

### Impending Failure Alerts (Heuristic Rules)

`predictive.py` applies interpretable rules to z-scores of `volume_copied_bytes`, `duration_seconds`, `bandwidth_bps`, `files_transferred` (|z| > 3 counts as an anomaly):

| Condition (last 7 days) | Risk | Timeframe | Confidence |
|---|---|---|---|
| ≥ 3 anomalies AND failure rate > 10% | `high` | 24h | `min(0.95, 0.5 + anomalies × 0.1)` |
| ≥ 2 anomalies | `medium` | 48h | `min(0.85, 0.3 + anomalies × 0.15)` |
| Anomalies accelerating week-over-week | `low` | 7d | `0.5` |

### Anomaly Detection (Online)

`anomaly.py` runs **Isolation Forest** (`contamination = 0.05`, default in `config.py`) that fits per request on 4 metrics and scores runs via `decision_function`. Confidence = `1 − |anomaly_score|`. With fewer than **28 samples** it falls back to a **Z-score** test (`|z| > 3`).

### Volume Forecast (Online)

`forecast.py` fits **Holt-Winters additive trend** (statsmodels) on daily volumes, projecting `forecast_horizon_days = 7` days ahead, plus a disk-pressure projection from the linear trend of cumulative bytes. If Holt-Winters diverges, it falls back to a **linear regression** of the volume series.

### Risk Scoring Algorithm

Each server gets a 0-100 risk score from `_build_server_insights()`:
- **Anomalies:** `min(45, count × 15)` points
- **Failed runs:** +20 points
- **Failure rate ≥ 10%:** `min(20, (rate - 10) × 1.2)` points
- **Positive forecast trend:** +10 points
- **Growing cumulative bytes:** +10 points
- **Cap:** 100 max
- **Severity thresholds:** ≥80 critical, ≥55 high, ≥30 medium, else low

---

## Flutter Mobile App

### Navigation & Routes

| Route | Screen | Description |
|-------|--------|-------------|
| `/` | `SplashScreen` | Branded splash, restores session + app language |
| `/login` | `LoginScreen` | Email/password + 2FA flow |
| `/dashboard` | `Shell` (bottom nav) | Main app shell with tabs + FCM badge |
| `/thresholds` | `ThresholdsScreen` | Alert threshold rules list |
| `/thresholds/new` | `ThresholdFormScreen` | Create/edit alert rule |
| `/notifications` | `NotificationsScreen` | Server-persisted alert feed |
| `/settings` | `SettingsScreen` | Profile, preferences, biometrics, sign out |
| `/server-detail` | `ServerDetailScreen` | Per-server metrics + sync logs |

### Bottom Navigation Tabs

| Tab | Screen | Description |
|-----|--------|-------------|
| 0 — Overview | `DashboardScreen` | Summary cards + server list + volume chart |
| 1 — Thresholds | `ThresholdsScreen` | Alert rules grouped by Active/Paused with AI badges |
| 2 — AI Insights | `InsightsScreen` | Full AI dashboard with priority servers, anomalies, forecast |

### Auth Flow

```
Splash ─→ Login ─→ 2FA Gate? ─→ TwoFactorScreen ─→ Dashboard
  │                           ↑
  └── ForgotPassword ─→ ResetPassword ─→ Login
       (email → 6-digit code → new password)

Dashboard ←── Biometric unlock (biometric_sign_in)
Dashboard → Settings → VerifyEmailScreen ─→ (pop true) → Settings reload
```

### Screens Detail

**`SplashScreen`** — Solid `#0B1220` branded splash (mobile/desktop/web), auto-restores the auth token and locale from `SharedPreferences`.

**`DashboardScreen`** — Summary cards (sync runs, failed, volume copied) + server list with risk badges + backup volume line chart (fl_chart). Pull-to-refresh.

**`InsightsScreen`** — AI header card with confidence + 3 summary cards (Healthy/At Risk/Critical) + priority servers with risk scores and action buttons (Apply Alert / Suppress / Details) + recommended thresholds + detected anomalies (expandable for root cause) + bar chart forecast + disk pressure indicator. All actions wired to backend APIs.

**`ThresholdsScreen`** — Redesigned rule list (stats row + grouped by Active/Paused with count chips). Cards show metric, operator, threshold, severity icon, and an AI badge when suggested. Active/pause toggle, delete with confirmation. Full skeleton, error, and empty states. FAB opens the form.

**`ThresholdFormScreen`** — Form with server dropdown, metric/operator/value inputs, active toggle. Supports edit and preset values from AI suggestions.

**`ServerDetailScreen`** — Server header + metrics grid (storage gauge + AI risk ring) + 14-day volume line chart + recent sync log list (expandable for error details).

**`NotificationsScreen`** — Redesigned server-persisted feed: 3-card stats row (alerts / unread / total) + Unread/Read groups with severity-aware cards and relative time. Skeleton state, pull-to-refresh, local-fallback banner when offline — mirrors web `/notifications`.

**`SettingsScreen`** — Profile card (verified/unverified) + verify email button + preferences (push alerts, language EN/FR, biometric sign-in toggle) + copilot section + account (change password) + sign out.

### Localization

`flutter gen-l10n` (via `l10n.yaml`) generates Dart bindings from `app_en.arb` / `app_fr.arb`. Language is user-selectable in Settings and persisted per session.

### State Management (Provider)

| Provider | Data | Endpoint | Cache |
|----------|------|----------|-------|
| `DashboardProvider` | Stats + volume chart | `GET /api/sync-logs/stats?days=7` | Yes |
| `ServersProvider` | Server list | `GET /api/servers` | Yes |
| `InsightsProvider` | AI summary payload | `GET {ai}/insights/summary?days=30` | Yes |
| `ThresholdsProvider` | Alert rules | `GET /api/alert-thresholds` | Yes |
| `ServerLogsProvider` | Per-server sync logs | `GET /api/servers/{id}/sync-logs` | Per-server |
| `LocaleProvider` | UI language (EN/FR) | SharedPreferences | Yes |

### API Service

- **Base URL:** Compile-time env → SharedPreferences → default (`127.0.0.1:8080` web / `192.168.31.157:8080` mobile)
- **AI Base URL:** Replaces `:8080` → `:8001`
- **Auth:** Bearer token in `SharedPreferences`, auto-restored on startup
- **Timeout:** Connect 10s, Receive 30s
- **Envelope handling:** Auto-detects `{data: [...]}` vs `[...]` response format

---

## React Web Dashboard

The web dashboard is built with React 19 + Inertia.js 3 (server-driven SPA) + Tailwind CSS 4 + Vite 8. Pages include:

| Page | Route | Purpose |
|------|-------|---------|
| Welcome | `/` | Landing page |
| Dashboard | `/dashboard` | Main authenticated page (3-card grid) |
| Login | `/auth/login` | Email/password + passkey support |
| Register | `/auth/register` | Name, email, password |
| Forgot Password | `/auth/forgot-password` | Email input → reset link |
| Reset Password | `/auth/reset-password` | Token + new password |
| 2FA Challenge | `/auth/two-factor-challenge` | OTP code or recovery code |
| Verify Email | `/auth/verify-email` | Resend verification link |
| Settings/Profile | `/settings/profile` | Edit name, email, delete account |
| Settings/Security | `/settings/security` | Password, 2FA management, passkeys |
| Settings/Appearance | `/settings/appearance` | Light/dark/system theme |

---

## Infrastructure (Docker)

5 services defined in `docker-compose.yml` (plus 3 optional simulator containers behind `profiles: ["simulators"]`):

| Service | Image | Port | Purpose |
|---------|-------|------|---------|
| `mysql` | mysql:8.4 | 3306 | Primary database |
| `backend` | php:8.5-cli (custom) | 8080 | Laravel API + Inertia SPA |
| `ai-service` | python:3.12-slim (custom) | 8001 | FastAPI AI microservice |
| `phpmyadmin` | phpmyadmin:latest | 8081 | Database admin UI |
| `sim-server-1/2/3` | python:3.12-slim | — | Simulated backup servers (profile: simulators, not for prod) |

> **Rclone Agent** does NOT run in Docker. It runs as a systemd service or cron job directly on each VM being monitored (see `scripts/README_agent.md` for deployment).

**Volumes:** `mysql_data` (persistent DB), `backend_storage`, `sim_server_*_state`

**Key environment variables:**
- `INGEST_API_TOKEN` — shared secret for sync log ingestion
- `AI_SERVICE_URL` — backend → AI service connection
- `ANOMALY_CONTAMINATION` / `FORECAST_HORIZON_DAYS` / `MIN_SAMPLES_FOR_INSIGHT` — AI tunables

---

## Data Flow

```
[VM: Rclone Backup Agent]
  │ 1. rclone sync -v → parse_rclone_output()
  │ 2. POST /api/sync-logs (JSON payload)
  │ 3. Retry 3× on failure, fallback to outbox
  ▼
[Laravel Backend] ─── INSERT INTO sync_logs ──→ [MySQL]
  │                                                 │
  │ GET /api/servers                                │
  │   └→ calls AI service for failure risk          │
  ▼                                                 ▼
[Flutter App]                              [AI Service]
  │ GET /api/sync-logs/stats                │
  │ GET /api/servers                        │ reads sync_logs, servers
  │ GET /api/alert-thresholds               │
  │ GET :8001/insights/summary              │ runs all models
  │ POST /ai/recommendations/{id}/apply     │
  │ POST /ai/recommendations/{id}/ignore    │
  │ POST /ai/recommendations/{id}/feedback  │
  │ POST /ai/whitelist                      │
  │                                         │ upserts →
  │                                         ▼
  │                              [ai_recommendations table]
```

---

## Getting Started

### Prerequisites

- Docker & Docker Compose
- PHP 8.5+ (for local `artisan` commands)
- Flutter SDK 3.7.2+
- Python 3.12+ (for AI service dev)
- Composer

### Development Setup

1. **Clone and configure:**
   ```bash
   git clone https://github.com/HassanIghil/SentryOps.git
   cd SentryOps
   cp backend/.env.example backend/.env
   # Edit .env with your DB credentials, APP_KEY, etc.
   ```

2. **Start Docker services:**
   ```bash
   docker compose up -d mysql ai-service phpmyadmin
   # Backend runs locally or via docker profile:
   docker compose --profile docker up -d backend
   # Simulators (optional, dev only):
   docker compose --profile simulators up -d
   ```

3. **Install backend dependencies & migrate:**
   ```bash
   cd backend
   composer install
   php artisan key:generate
   php artisan migrate --seed
   ```

4. **Run Flutter app:**
   ```bash
   cd mobile
   flutter pub get
   flutter run
   ```

5. **Run AI service locally (optional):**
   ```bash
   cd ai-service
   python -m venv .venv
   pip install -r requirements.txt
   uvicorn app.main:app --reload --port 8001
   ```

6. **Deploy Rclone Agent on each VM:**
   Each monitored VM needs the agent from `scripts/`. See `scripts/README_agent.md` for full instructions including cron/systemd setup, environment variables, and outbox configuration.

### Seed Credentials

| Role | Email | Password |
|------|-------|----------|
| Admin | `admin@gmsoft.local` | `password` |
| User | `hassanighil4@gmail.com` | `Hassan123` |

---

## Testing & Performance (TESTING_EFFICIENCY)

A self-contained correctness + performance suite lives in `TESTING_EFFICIENCY/` (no application code is modified). It combines **Pest 5** API tests with **k6** load/stress tests.

```powershell
.\TESTING_EFFICIENCY\run-tests.ps1 all   # Windows — runs Pest then k6 load
./TESTING_EFFICIENCY/run-tests.sh all    # Linux/CI
```

### Pest 5 — API correctness (`SyncLogApiTest.php`)

18 tests / 365 assertions, covering:
- Ingest auth (missing/wrong token → 401, valid → 201) and validation (missing fields, unknown server, bad status, negative bytes → 422)
- `GET /api/sync-logs` pagination, `GET /api/sync-logs/stats` aggregation, per-server filters, server run/failure counts
- Alert threshold create/list and AI recommendation list/apply/ignore (apply persists a real `alert_thresholds` row)
- Data integrity (100 writes persisted exactly) and read-only idempotency

Setup requires Pest in the backend (dev-only, one-time):

```bash
cd backend
composer require pestphp/pest --dev
```

### k6 — Load & stress

| Test | Profile | Thresholds |
|------|---------|-----------|
| `load-test-k6.js` | Ramp 0→5→15 VUs over 7 min (dashboard + AI + ingest) | p95 < 500ms, p99 < 1s, ingest success > 95% |
| `stress-test-k6.js` | 50 concurrent agents POSTing sync logs | ingest success > 95%, p95 < 1s |

Environment overrides via `-e BASE_URL=`, `-e AI_URL=`, `-e INGEST_TOKEN=`; a single login in `setup()` supplies the Sanctum bearer token.

### Results (see `TESTING_EFFICIENCY/REPORT.md`)

A baseline k6 run failed p95 (3.32s) / p99 (5.16s) because the AI service recomputed every model per request and `GET /api/servers` synchronously called the AI service on each poll. Fixes shipped:

- `ai-service/app/cache.py` — thread-safe in-memory TTL cache (summary/failure-risk/anomalies 60s, thresholds 120s, forecast 300s)
- `ServerController` — AI failure-risk call wrapped in `Cache::remember(60s)`
- DB migration `2026_07_31_100000_add_performance_indexes_to_sync_logs.php` — `(server_id, started_at)`, `started_at`, `status`

| Metric | Baseline | After | Gain |
|--------|----------|-------|------|
| HTTP p(95) | 3.32s | 123ms | **27×** |
| HTTP p(99) | 5.16s | 556ms | **9×** |
| AI insights avg | 1,074ms | 34ms | **31×** |
| Requests / 7 min | 1,667 | 2,647 | +59% |
| Thresholds passing | 2/4 | **4/4** | — |

The stress test is prepared but was not yet executed; load runs seed the DB with real demo data.

---

## Next Steps & Recommendations

Based on comprehensive codebase analysis, the following improvements are recommended:

### Priority — Critical Path

1. **Ensure AI model files exist in production** — The logistic regression model (`failure_logistic.joblib`) at `/models/failure_logistic.joblib` is loaded on every `/insights/failure-risk` call. If missing, the endpoint silently returns empty predictions. Add a startup check + clear error logging.

2. **Add rate limiting to public auth endpoints** — `forgotPassword`, `resendVerification`, and `verifyEmail` have no rate limiting, making them vulnerable to brute-force attacks on the 6-digit code space (1M combinations).

3. **Fix `volume_forecast` being empty** — The `insights/summary` response shows `volume_forecast: []` despite 600+ sync log records. This is because `forecast_volume()` requires `fetch_daily_volumes()` which groups by `DATE(started_at)` — the historical data may only span a limited date range. Ensure historical data spans the full window.

### Medium Priority

5. **Add error boundary in `AiRecommendationController::apply`** — When applying a recommendation with `type=create_threshold`, the code reads `$recommendation['metadata']` without null checking the JSON decode. A recommendation with missing or malformed metadata will crash.

6. **Unify date formatting** — The AI service returns ISO 8601 timestamps (`2026-07-15T14:37:44`), but the Laravel timestamps include timezone (`2026-07-26T15:52:35.038347+00:00`). The Flutter `_relativeTime()` function handles both but inconsistencies may cause edge cases.

7. **Add loading state to settings screen** — Settings fetches user data on init but only shows a spinner inside the profile card, not a full-screen loader.

### Low Priority / Polish

8. **Implement `toJson` on Server and SyncLog models** — These models only deserialize. Consistence with `AlertThreshold` (which has both directions) would simplify future features.

9. **Add pagination indicators** — Server list, sync logs, and anomaly lists are truncated client-side (take 5/4/20) but the API supports pagination. Show "View all" links or infinite scroll.

10. **Add legal/security pages** — Privacy Policy and Terms of Service are referenced in mail templates but don't exist in the web routes.

11. **Address Dart analyzer warnings** — 2 `use_build_context_synchronously` info-level warnings remain in `dashboard_screen.dart`; guard them with mounted checks.

12. **Formalize the test suite** — `TESTING_EFFICIENCY/` holds Pest 5 + k6 coverage but is untracked and requires one-time `composer require pestphp/pest --dev`. Consider tracking it (or moving it to `backend/tests` + a k6 folder), add CI, and run the pending k6 **stress** test (50 VUs) that was prepared but not yet executed.

---

## License

Proprietary — Internal tool for GMSoft backup infrastructure monitoring.
