import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:fx_quiz_legends/app/app.dart';
import 'package:fx_quiz_legends/core/services/sound_service.dart';
import 'package:fx_quiz_legends/core/state/app_state.dart';
import 'package:fx_quiz_legends/core/widgets/animated.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  // Local-first build: profile + ledger load from SharedPreferences.
  // Firebase initialisation is intentionally NOT done here — no
  // google-services / GoogleService-Info / firebase_options.dart are
  // configured, and no code in this build calls any Firebase API.
  final appState = await AppState.load();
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
