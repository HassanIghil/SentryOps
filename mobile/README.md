# SentryOps Mobile App

Flutter client for the SentryOps backup monitoring platform — server health, AI insights, alert thresholds, and notifications.

## Requirements

- Flutter SDK 3.7.2+
- A running SentryOps backend (Laravel on `:8080`) and AI service (FastAPI on `:8001`)

## Getting Started

```bash
cd mobile
flutter pub get
flutter run
```

### API configuration

The API base URL resolves in this order:

1. `--dart-define=API_BASE_URL=...` (compile-time)
2. SharedPreferences override (Settings)
3. Defaults — `127.0.0.1:8080` on web, `192.168.31.157:8080` on mobile

The AI base URL is derived by swapping port `8080` → `8001`.

## Regenerating Localizations

After editing `lib/l10n/app_en.arb` / `app_fr.arb`:

```bash
cd mobile
flutter gen-l10n
```

## Architecture

| Layer | Location | Notes |
|-------|----------|-------|
| Models | `lib/models/` | `Server`, `SyncLog`, `AlertThreshold` |
| Providers | `lib/providers/` | 6 ChangeNotifiers (dashboard, servers, insights, thresholds, server logs, locale) |
| Screens | `lib/screens/` | 14 screens incl. splash, shell tabs, notifications, settings |
| Services | `lib/services/` | `ApiService` (Dio), push, local notifications, biometrics, cache |
| Theme | `lib/theme/` | `AppColors` tokens (splash background, AI accents) |

## Key Flows

- **Splash → Login → (2FA gate) → Dashboard** with optional biometric unlock.
- **Shell bottom nav**: Overview (dashboard) / Thresholds / AI Insights, plus a push-notification badge that opens the notifications feed.
- **Thresholds**: rules grouped Active/Paused, AI-suggested rules flagged with a badge, full skeleton/error/empty states.
- **Notifications**: server-persisted feed with unread/read groups, relative timestamps, pull-to-refresh, and a local-fallback banner when offline.
- **Settings**: profile + email verification, push alerts, language (EN/FR), biometric toggle, password change, sign out.

## Analyze

```bash
flutter analyze
```
