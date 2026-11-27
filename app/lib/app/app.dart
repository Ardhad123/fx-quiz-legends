import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:fx_quiz_legends/core/state/app_state.dart';
import 'package:fx_quiz_legends/router/router.dart';
import 'package:fx_quiz_legends/theme/theme.dart';

/// Root widget. Applies the user's text-scale setting app-wide.
///
/// NOTE (crash bisect, 27 Nov 2026): the AdMob App Open ad that used to
/// show on resume was removed with google_mobile_ads entirely — the ads
/// SDK is the prime suspect for the v0.3.0 instant launch crash. See
/// ADMOB.md for the IDs and how to restore ads if the bisect clears them.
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
