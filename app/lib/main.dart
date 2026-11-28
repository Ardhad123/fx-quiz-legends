import 'dart:async';

import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_crashlytics/firebase_crashlytics.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:fx_quiz_legends/app/app.dart';
import 'package:fx_quiz_legends/core/firebase_status.dart';
import 'package:fx_quiz_legends/core/services/sound_service.dart';
import 'package:fx_quiz_legends/core/state/app_state.dart';
import 'package:fx_quiz_legends/core/version.dart';
import 'package:fx_quiz_legends/core/widgets/animated.dart';
import 'package:fx_quiz_legends/firebase_options.dart';

/// True once Crashlytics has been wired up (Firebase init succeeded).
/// Crashlytics reporting is best-effort and can never break startup:
/// every call below is guarded with try/catch.
bool _crashlyticsReady = false;

/// Best-effort Crashlytics report. Never throws, never blocks startup.
void _recordCrashlyticsError(Object error, StackTrace stack) {
  if (!_crashlyticsReady) return;
  try {
    unawaited(
      FirebaseCrashlytics.instance.recordError(error, stack, fatal: true),
    );
  } catch (_) {
    // Reporting must never break startup.
  }
}

/// True once the first frame has been built. Startup-error handling
/// (below) only replaces the app with the fallback screen while this
/// is false — after startup, framework errors are just logged, as
/// normal, so a stray later error never wipes the running app.
bool _startupDone = false;

/// Minimal startup-failure screen: a plain MaterialApp with no
/// providers, assets or plugins, so it cannot fail the same way the
/// main app did. Without this, an error during startup leaves a
/// black screen (or the OS closes the app) with no message at all —
/// which is exactly what an instant crash on launch looks like.
class _StartupFallbackApp extends StatelessWidget {
  const _StartupFallbackApp(this.message);

  final String message;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'FX Quiz - Legends',
      home: Scaffold(
        backgroundColor: Colors.black,
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Text(
                  'FX Quiz - Legends',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 22,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 16),
                const Text(
                  'The app could not start. Please close it and try '
                  'again. If it keeps happening, reinstall the app.',
                  style: TextStyle(color: Colors.white70),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 16),
                const Text(
                  'What went wrong:',
                  style: TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 8),
                SelectableText(
                  message,
                  style: const TextStyle(color: Colors.white, fontSize: 13),
                  textAlign: TextAlign.center,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

void _showStartupFallback(String message) {
  try {
    runApp(_StartupFallbackApp(message));
  } catch (_) {
    // Nothing more can be done — the engine shows a blank screen.
  }
}

/// Reports an error that happened during startup: shows the fallback
/// screen. After startup, just logs it (the app keeps running).
void _reportStartupError(Object error) {
  if (_startupDone) {
    debugPrint('FX Quiz uncaught error after startup: $error');
    return;
  }
  _showStartupFallback(error.toString());
}

Future<void> main() async {
  // Any uncaught error during startup (for example a plugin failing
  // while initialising) is routed here instead of killing the isolate
  // with no UI: the user sees what happened instead of an instant
  // close. Native crashes (a plugin crashing in native code) still
  // bypass this — see the deferred inits in _boot() and app.dart,
  // which keep native plugin initialisation out of the launch path.
  runZonedGuarded(() async {
    WidgetsFlutterBinding.ensureInitialized();
    FlutterError.onError = (details) {
      FlutterError.presentError(details);
      // Route framework errors to Crashlytics when it is wired up
      // (only after Firebase init succeeds — see _boot). Guarded so
      // reporting can never break startup.
      if (_crashlyticsReady) {
        try {
          unawaited(
            FirebaseCrashlytics.instance.recordFlutterError(details),
          );
        } catch (_) {
          // Reporting must never break startup.
        }
      }
      _reportStartupError(details.exception);
    };
    await _boot();
  }, (error, stack) {
    _recordCrashlyticsError(error, stack);
    _reportStartupError(error);
  });
}

Future<void> _boot() async {
  // Real installed version (replaces the compiled-in fallback label).
  unawaited(AppVersion.load());

  // Firebase FIRST, before AppState.load(): AuthService is
  // constructed inside load(), and `Firebase.apps` is empty until
  // the first initializeApp call — initialising here lets session
  // restore actually see the signed-in user.
  final firebaseReady = await _initFirebase();

  // Wire Crashlytics now that Firebase is up. Guarded: if Crashlytics
  // itself throws, the app just runs without crash reporting.
  if (firebaseReady) {
    try {
      _crashlyticsReady = true;
    } catch (_) {
      _crashlyticsReady = false;
    }
  }

  final appState = await AppState.load();
  SoundService.syncFromSettings(appState.profile.settings.sound);
  FxMotion.syncFromSettings(appState.profile.settings.reducedMotion);

  runApp(
    ProviderScope(
      overrides: [
        appStateProvider.overrideWith((ref) => appState),
      ],
      child: const FxQuizLegendsApp(),
    ),
  );

  // Sound preload only AFTER the first frame is scheduled: the
  // audioplayers native player is created here, and it must never
  // race engine/app startup.
  WidgetsBinding.instance.addPostFrameCallback((_) {
    _startupDone = true;
    unawaited(SoundService.instance.preload());
  });
}

/// Attempts Firebase init on supported platforms only. Returns true
/// when Firebase is usable, false otherwise (local-only mode).
/// The outcome is recorded in [FirebaseInitStatus] so the UI can show
/// the real reason instead of a generic "local-only" message.
Future<bool> _initFirebase() async {
  final supported = kIsWeb ||
      defaultTargetPlatform == TargetPlatform.android ||
      defaultTargetPlatform == TargetPlatform.iOS;
  if (!supported) {
    FirebaseInitStatus.available = false;
    FirebaseInitStatus.error =
        'Firebase is not supported on $defaultTargetPlatform — '
        'this build runs local-only.';
    debugPrint(
      'Firebase skipped: $defaultTargetPlatform has no configured '
      'options — running local-only.',
    );
    return false;
  }
  try {
    await Firebase.initializeApp(
      options: DefaultFirebaseOptions.currentPlatform,
    );
    FirebaseInitStatus.available = true;
    FirebaseInitStatus.error = null;
    FirebaseInitStatus.errorCode = null;
    return true;
  } on FirebaseException catch (e) {
    // 'duplicate-app': the native provider (google-services.json /
    // GoogleService-Info.plist) already configured the default app
    // with the same options — that is success, not a failure.
    if (e.code == 'duplicate-app') {
      FirebaseInitStatus.available = true;
      FirebaseInitStatus.error = null;
      FirebaseInitStatus.errorCode = 'duplicate-app';
      return true;
    }
    FirebaseInitStatus.available = false;
    FirebaseInitStatus.errorCode = e.code;
    FirebaseInitStatus.error =
        'Firebase failed to start (${e.code}): ${e.message ?? e}';
    debugPrint('Firebase init failed (${e.code}) — running local-only.');
    return false;
  } catch (e) {
    // Includes UnsupportedError from firebase_options.dart when a
    // platform is not configured yet (e.g. iOS before registration).
    FirebaseInitStatus.available = false;
    FirebaseInitStatus.errorCode = null;
    FirebaseInitStatus.error = 'Firebase failed to start: $e';
    debugPrint('Firebase init failed — running local-only: $e');
    return false;
  }
}
