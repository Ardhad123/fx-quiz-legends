# CHANGELOG — FX Quiz Legends

## v0.4.0 (2026-11-28, in progress)

- **New package:** `com.fxquiz.legends.fx_quiz_legends` → `com.fx.quiz`
  (Android namespace + `applicationId`, `MainActivity` moved to
  `com/fx/quiz/`; Linux `APPLICATION_ID` also updated).
- **New display name:** "FX Quiz - Legends" (Android `android:label`,
  iOS `CFBundleDisplayName`, Linux window title, Windows window title).
- **New logo:** user-supplied gold-trophy / red FX / silver Quiz /
  gold LEGENDS artwork — launcher icons regenerated at all densities
  (mdpi 48, hdpi 72, xhdpi 96, xxhdpi 144, xxxhdpi 192); source kept at
  `app/assets/images/app_logo.png`. Full square artwork kept, no crop.
- **Crashlytics plugin added:** `com.google.firebase.crashlytics` 3.0.4
  (Gradle) to match Dart `firebase_crashlytics` 4.3.10 — the missing
  plugin was the cause of the v0.3.1 Firebase startup failure.
- **AdMob App ID changed:** `ca-app-pub-4252845026531841~1254616072` →
  `ca-app-pub-4252845026531841~3092325828` (AndroidManifest only).
- **Local build fixes carried over:** release lint disabled
  (`checkReleaseBuilds = false`, webview lint `NoSuchMethodError`
  workaround); Gradle wrapper uses the local
  `file:///home/hatch/gradle-9.5.0-all.zip` distribution.
- **✅ Firebase `com.fx.quiz` registered 2026-11-28:** the genuine
  `google-services.json` is now in place (Android app
  `1:437227166502:android:e992aead7578d5d34affe7`, SHA-1
  `F8:61:4F:E1:72:78:2A:B0:50:3B:92:98:4A:B7:6B:E6:6E:06:0E:FF`
  accepted in the Firebase Console) and `firebase_options.dart`
  Android `appId` matches it — Google Sign-In is wired to the real
  registered app (still untested on a real device).
- Version in `pubspec.yaml` intentionally left unchanged by the Android
  stream (Dart agent owns it).
