# TokenGuard

**TokenGuard** is a local-first Android application built with Flutter and native Kotlin for tracking and managing daily and weekly **Time Token** budgets across distracting apps (such as Telegram, PUBG Mobile, and YouTube).

## Architecture

- **Flutter + Material 3 + Riverpod (`flutter_riverpod`)**: Clean feature-first structure across `core/`, `domain/`, `data/`, and `presentation/`.
- **Permanent Local SQLite Persistence (`sqflite`)**: Stored in Android's internal databases directory (`token_guard.db`, `version: 1`) with non-destructive `onCreate` and `onUpgrade` hooks plus Supabase-ready metadata columns (`id` UUID v4, `created_at`, `updated_at`, `is_synced`, `deleted_at`) behind a swappable `TokenRepository` interface.
- **Native Kotlin Tracking Engine**:
  - `AppMonitorAccessibilityService` (`TYPE_WINDOW_STATE_CHANGED`, `canRetrieveWindowContent="false"`) detects foreground app transitions while filtering transient system overlays (volume dialogs, IMEs, notification shade).
  - `TrackerRuntimeCoordinator` runs a 1-second Kotlin coroutine timer, handles live local midnight rollover and `ACTION_SCREEN_OFF` / `ACTION_USER_PRESENT` events, and writes sessions directly to the shared SQLite database even when the Flutter UI is closed.
  - `NotificationHelper` posts a silent ongoing notification (`token_live_counter`) while a tracked app is open and cancels it immediately upon leaving the app or locking the screen, with single-shot nudges at 80% and 100% budget thresholds.
  - `InstalledAppsProvider` fetches launchable apps and caches PNG icons via `PackageManager`.

## Development & Build

```bash
flutter pub get
flutter analyze --no-pub
flutter test --no-pub
flutter build apk --debug --no-pub
```
