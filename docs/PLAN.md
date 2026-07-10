# SentryOps — Project Plan

Internal supervision tool for **GM-Soft**: monitors servers and Rclone→Google Drive backup syncs, centralizes logs, alerts admins, and adds an AI insights layer.

> Source spec: `Cahier des Charges — Module Mobile Interne de Supervision & Synchronisation Cloud` (4-week internship, Hassan IGHIL).

## Stack

| Layer | Tech |
|---|---|
| Backend API | Laravel 12 (PHP 8.4), Sanctum auth |
| Mobile | Flutter (Dart), Android/iOS |
| Database | MySQL 8.4 |
| AI service | Python 3.12 + FastAPI + scikit-learn + statsmodels |
| DevOps | Docker, Docker Compose |
| VCS | Git (private repo) |

## Architecture

```
┌─────────────┐   REST    ┌──────────────┐        ┌─────────┐
│  Flutter app │ ────────► │  Laravel API │ ──►    │  MySQL  │
│  (mobile)    │ ◄──────── │  (ingest+CRUD)│        └─────────┘
└─────────────┘           └──────────────┘             ▲
      │                                                  │
      │  /insights/*                                     │
      ▼                                                  │
┌──────────────┐  reads sync_logs ───────────────────────┘
│  AI service  │
│  (FastAPI)   │ ── anomaly detection, forecasting, threshold suggestions
└──────────────┘
```

Laravel stays the **API of record** (auth, ingestion, CRUD) per the spec. The Python AI service reads from MySQL and exposes read-only `/insights/*` endpoints consumed by Flutter.

## Monorepo layout

```
SentryOps/
├─ backend/        Laravel API (Dockerfile, docker/ nginx+supervisord config)
├─ mobile/         Flutter app (lib/models, lib/services, lib/screens, lib/widgets)
├─ ai-service/     FastAPI (app/{anomaly,forecast,thresholds,db,main}.py, tests/)
├─ docker-compose.yml
└─ docs/           PLAN.md, AGENTS.md
```

## Data model (MCD)

- **users** — admin login (Sanctum tokens)
- **servers** — supervised hosts (name, hostname, rclone_remote, status, disk usage)
- **sync_logs** — one row per Rclone run (status, volume_copied_bytes, duration_seconds, bandwidth_bps, files_transferred, error_message, started_at, ended_at)
- **alert_thresholds** — rules per server/metric (metric, operator, value, ai_recommended flag)
- **personal_access_tokens** — Sanctum

## API endpoints

### Laravel (`/api`)
| Method | Path | Auth | Purpose |
|---|---|---|---|
| POST | `/sync-logs` | ingest token | Receive Rclone payload from scripts |
| POST | `/auth/login` | — | Admin login (Sanctum) |
| GET | `/servers` | Sanctum | List servers + recent failed count |
| GET | `/sync-logs` | Sanctum | Paginated, filterable logs |
| GET | `/sync-logs/stats` | Sanctum | Daily volume/failed aggregates |
| GET/POST/PUT/DELETE | `/alert-thresholds` | Sanctum | Manage thresholds |

### AI service (`/insights`)
| Path | Returns |
|---|---|
| `/health` | service liveness |
| `/insights/anomalies` | Isolation Forest outliers on volume/duration/bandwidth |
| `/insights/forecast` | Holt-Winters volume forecast + disk-usage projection |
| `/insights/thresholds` | P5/P95 baseline-derived threshold suggestions |
| `/insights/summary` | all of the above in one call |

## AI scope (Standard)

1. **Anomaly detection** — Isolation Forest over `[volume, duration, bandwidth, files]`; falls back to z-score heuristic with few samples.
2. **Volume forecasting** — Exponential smoothing (Holt-Winters) per server; renders as dashed extension on the chart.
3. **Dynamic threshold suggestions** — P5 (volume floor) + P95 (duration ceiling) per server; surfaced in the AI tab with rationale; user still confirms via the threshold form.

LLM assistant was deferred (decided with user).

## 4-week schedule

| Week | Phase | Deliverables |
|---|---|---|
| 1 | Conception & Backend | MCD, Laravel API + migrations, Sanctum + ingest auth, API docs |
| 2 | Mobile skeleton | Flutter app, login, dashboard (green/red), local notifications, offline handling |
| 3 | UI avancée + AI | Threshold forms, fl_chart volume chart + AI forecast, AI service containerized & integrated |
| 4 | Dockerisation & recette | docker-compose, network-failure resilience tests, demo video, README |

## Getting started

```bash
# 1. Start infra
docker compose up -d --build

# 2. Generate Laravel app key + migrate (inside backend container)
docker compose exec backend php artisan key:generate
docker compose exec backend php artisan migrate

# 3. Seed an admin user (write a seeder, then)
docker compose exec backend php artisan db:seed

# 4. Mobile (debug device/emulator)
cd mobile
flutter pub get
flutter run
```

Endpoints after startup:
- Laravel API → http://localhost:8080
- AI service → http://localhost:8001
- phpMyAdmin → http://localhost:8081

## Evaluation criteria → coverage
- **Robustesse** — input validation on every controller; network-tolerant Dio client; AI service degrades gracefully on missing data.
- **Respect des délais** — incremental weekly deliverables tracked in this plan.
- **Qualité UI** — Material 3, color-coded status, fl_chart trends, AI tab.
- **Autonomie & doc** — conventional commits, this PLAN.md, AGENTS.md.
