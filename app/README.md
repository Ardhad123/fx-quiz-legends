# FX Quiz - Legends — Flutter app

Phase 0 scaffold. Flutter + Dart, Firebase backend, Android / iOS / Windows / macOS / Linux from one codebase.

## Status
- Phase 0 in progress: decisions locked in `../DECISIONS.md`, SDK installing, CI defined.
- Firebase is NOT configured yet — `flutterfire configure` per environment (dev/staging/prod) is a Phase 0/1 step. No keys are faked in the repo.
- Only real screen so far: Home empty state. No fabricated stats.

## Run (once Flutter SDK is installed)
```sh
flutter pub get
flutter analyze
flutter test
flutter run
```

## From an Android phone
Edit/review via GitHub / cloud IDE, push, and let GitHub Actions build all 5 targets (macOS runner builds iOS). The phone itself cannot compile Flutter or build iOS.

## Structure
- `lib/app/` — root widget
- `lib/theme/` — crimson-black design system
- `lib/router/` — go_router routes (only real screens)
- `lib/core/` — models + service abstractions (e.g. `MatchSyncService`)
- `lib/features/` — one folder per feature
- `functions/` (to be added in Phase 1) — Cloud Functions Gen 2, TypeScript
