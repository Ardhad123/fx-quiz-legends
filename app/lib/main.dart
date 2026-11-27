import 'dart:async';

import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:fx_quiz_legends/app/app.dart';
import 'package:fx_quiz_legends/core/services/sound_service.dart';
import 'package:fx_quiz_legends/core/state/app_state.dart';
import 'package:fx_quiz_legends/core/widgets/animated.dart';
import 'package:fx_quiz_legends/firebase_options.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  // Local-first: profile + ledger load from SharedPreferences.
  final appState = await AppState.load();
  // Firebase initialisation (online version): only on platforms with
  // configured options — Android, iOS (once registered) and Web.
  // Linux/Windows/macOS have no Firebase options in
  // firebase_options.dart (and firebase_core has no Linux support), so
  // init is skipped there and the app stays local-only. Any failure
  // leaves the local profile working — it must never crash startup.
  await _initFirebase();
  SoundService.syncFromSettings(appState.profile.settings.sound);
  FxMotion.syncFromSettings(appState.profile.settings.reducedMotion);
  unawaited(SoundService.instance.preload());
  runApp(
    ProviderScope(
      overrides: [
        appStateProvider.overrideWith((ref) => appState),
      ],
      child: const FxQuizLegendsApp(),
    ),
  );
}

/// Attempts Firebase init on supported platforms only. Returns true
/// when Firebase is usable, false otherwise (local-only mode).
Future<bool> _initFirebase() async {
  final supported = kIsWeb ||
      defaultTargetPlatform == TargetPlatform.android ||
      defaultTargetPlatform == TargetPlatform.iOS;
  if (!supported) {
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
    return true;
  } catch (e) {
    // Includes UnsupportedError from firebase_options.dart when a
    // platform is not configured yet (e.g. iOS before registration).
    debugPrint('Firebase init failed — running local-only: $e');
    return false;
  }
}
