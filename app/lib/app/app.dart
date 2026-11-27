import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:fx_quiz_legends/core/state/app_state.dart';
import 'package:fx_quiz_legends/router/router.dart';
import 'package:fx_quiz_legends/theme/theme.dart';

/// Root widget. Applies the user's text-scale setting app-wide.
/// Firebase is intentionally NOT initialised in this local-first build
/// (no google-services files / account configured) — see pubspec note.
class FxQuizLegendsApp extends ConsumerWidget {
  const FxQuizLegendsApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(appStateProvider);
    final textScale = state.profile.settings.textScale;
    return MaterialApp.router(
      title: 'FX Quiz - Legends',
      theme: FxTheme.dark(),
      darkTheme: FxTheme.dark(),
      themeMode: ThemeMode.dark,
      routerConfig: fxRouter,
      debugShowCheckedModeBanner: false,
      builder: (context, child) {
        return MediaQuery(
          data: MediaQuery.of(context).copyWith(
            textScaler: TextScaler.linear(textScale),
          ),
          child: child ?? const SizedBox.shrink(),
        );
      },
    );
  }
}
