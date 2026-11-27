# Phase 0 — Status
Approved 27 Nov 2026. Started same day.

## Done
- [x] 6 open decisions locked with defaults — see DECISIONS.md
- [x] Flutter project scaffolded at `app/` — pubspec, theme (crimson-black), router, Home empty state, FX UID validator + test, MatchSyncService abstraction
- [x] GitHub Actions CI defined — analyze/test + Android + iOS (macOS runner) + Windows/macOS/Linux
- [x] Flutter SDK install in this VM — Flutter 3.50.1, Dart 3.14.0, at `~/workspace/tools/flutter/`
- [x] `flutter pub get` — 150 dependencies resolved (needed `flutter_lints ^6.0.0`, not ^4)
- [x] `flutter analyze` — 0 errors, 0 warnings, 5 info notes only (Flutter 3.50 deprecates `package:flutter/material.dart` in favour of `material_ui` — upstream guidance, migration is a Phase 1 decision)
- [x] `flutter test` — 2/2 passed (FX UID validator)
- [ ] OpenTriviaQA audit spike (record count, format, categories, licence)
- [ ] Linux Firebase spike (FlutterFire on Linux — REST fallback if needed)
- [ ] Firebase projects (dev/staging/prod) + `flutterfire configure` — needs your Firebase account, cannot be done silently
- [ ] Platform shells (android/ios/windows/macos/linux folders) — `flutter create` for these, then first CI build

## Environment quirk (recorded in TOOLS.md)
Running Flutter as root in this VM breaks `tar` extraction of the Gradle wrapper (tries to chown to uid 397546). Fix: `~/workspace/tools/bin/tar` shim adds `--no-same-owner`, put it first in PATH before `flutter/bin`.

## Not started (needs you / Phase 1)
- Firebase project creation, signing keys, Play/App Store accounts
- Any game mode, Auth UI, Firestore rules, Cloud Functions — Phase 1
- iOS signing / TestFlight, Play Internal — after first CI green build
