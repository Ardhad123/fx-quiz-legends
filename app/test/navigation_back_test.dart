import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:fx_quiz_legends/app/app.dart';
import 'package:fx_quiz_legends/core/services/question_repository.dart';
import 'package:fx_quiz_legends/core/state/app_state.dart';
import 'package:fx_quiz_legends/core/widgets/banner_ad_widget.dart';
import 'package:fx_quiz_legends/router/router.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() => QuestionRepository.load());

  Future<AppState> createAppState() async {
    SharedPreferences.setMockInitialValues(<String, Object>{
      'fx_onboarded_v1': true,
    });
    return AppState.load();
  }

  Future<void> triggerSystemBack(WidgetTester tester) async {
    final dynamic widgetsBinding = tester.binding;
    await widgetsBinding.handlePopRoute();
    await tester.pumpAndSettle();
  }

  Future<void> tapBottomTab(WidgetTester tester, String label) async {
    final tabFinder = find
        .descendant(
          of: find.byType(BottomNavigationBar),
          matching: find.text(label),
        )
        .hitTestable()
        .first;
    await tester.tap(tabFinder);
    await tester.pumpAndSettle();
  }

  testWidgets(
      'Secondary screen back button & system back return to previous screen',
      (tester) async {
    final appState = await createAppState();
    fxRouter.go('/');
    await tester.pumpWidget(
      ProviderScope(
        overrides: [appStateProvider.overrideWith((ref) => appState)],
        child: const FxQuizLegendsApp(),
      ),
    );
    await tester.pumpAndSettle();

    // Switch to Profile tab, then open Shop (secondary screen).
    await tapBottomTab(tester, 'Profile');
    expect(find.text('Quick links'), findsOneWidget);

    await tester.scrollUntilVisible(
      find.text('Shop'),
      300,
      scrollable: find.byType(Scrollable).hitTestable().first,
    );
    await tester.tap(find.text('Shop'));
    await tester.pumpAndSettle();

    // Visible back button must be shown on secondary screen.
    expect(find.byType(BackButton), findsOneWidget);

    // Tapping visible BackButton returns to Profile, not Home.
    await tester.tap(find.byType(BackButton));
    await tester.pumpAndSettle();
    expect(find.text('Quick links'), findsOneWidget);

    // Open Settings from Profile, then press system back.
    await tester.scrollUntilVisible(
      find.text('Settings'),
      300,
      scrollable: find.byType(Scrollable).hitTestable().first,
    );
    await tester.tap(find.text('Settings'));
    await tester.pumpAndSettle();
    expect(find.byType(BackButton), findsOneWidget);

    await triggerSystemBack(tester);
    expect(find.text('Quick links'), findsOneWidget);
  });

  testWidgets(
      'System back on non-home tab returns to previous tab, Home shows exit dialog',
      (tester) async {
    final appState = await createAppState();
    fxRouter.go('/');
    await tester.pumpWidget(
      ProviderScope(
        overrides: [appStateProvider.overrideWith((ref) => appState)],
        child: const FxQuizLegendsApp(),
      ),
    );
    await tester.pumpAndSettle();

    var popCalls = 0;
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.platform,
      (call) async {
        if (call.method == 'SystemNavigator.pop') {
          popCalls += 1;
        }
        return null;
      },
    );
    addTearDown(() {
      tester.binding.defaultBinaryMessenger
          .setMockMethodCallHandler(SystemChannels.platform, null);
    });

    // Home -> Play -> Ranked.
    await tapBottomTab(tester, 'Play');
    await tapBottomTab(tester, 'Ranked');
    expect(find.text('Your rating'), findsOneWidget);

    // System back from Ranked returns to Play.
    await triggerSystemBack(tester);
    expect(find.text('Solo modes'), findsOneWidget);

    // System back from Play returns to Home.
    await triggerSystemBack(tester);
    expect(find.text('Daily Challenge'), findsOneWidget);
    expect(popCalls, 0);

    // System back on Home shows the exit confirmation dialog.
    await triggerSystemBack(tester);
    expect(find.text('Exit FX Quiz - Legends?'), findsOneWidget);
    expect(
      find.text('Are you sure you want to exit the game?'),
      findsOneWidget,
    );
    expect(find.text('Cancel'), findsOneWidget);
    expect(find.text('Exit'), findsOneWidget);
    expect(popCalls, 0);

    // Cancel keeps the app open.
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    expect(find.text('Exit FX Quiz - Legends?'), findsNothing);
    expect(find.text('Daily Challenge'), findsOneWidget);
    expect(popCalls, 0);

    // System back again -> Exit closes the app.
    await triggerSystemBack(tester);
    await tester.tap(find.text('Exit'));
    await tester.pumpAndSettle();
    expect(popCalls, 1);
  });

  testWidgets(
      'GameScreen system back prompts quit confirmation and returns to previous screen',
      (tester) async {
    final appState = await createAppState();
    fxRouter.go('/');
    await tester.pumpWidget(
      ProviderScope(
        overrides: [appStateProvider.overrideWith((ref) => appState)],
        child: const FxQuizLegendsApp(),
      ),
    );
    await tester.pumpAndSettle();

    // Start Daily Challenge from Home (pushed secondary route).
    final dailyPlayBtn =
        find.widgetWithText(ElevatedButton, 'Play').hitTestable();
    await tester.ensureVisible(dailyPlayBtn);
    await tester.tap(dailyPlayBtn);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('Score: 0'), findsOneWidget);
    expect(find.text('Quit this match?'), findsNothing);

    // System back during a match shows the quit confirmation dialog.
    final dynamic widgetsBinding = tester.binding;
    await widgetsBinding.handlePopRoute();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('Quit this match?'), findsOneWidget);
    expect(find.text('Keep playing'), findsOneWidget);
    expect(find.text('Quit'), findsOneWidget);

    // Keep playing stays in the match.
    await tester.tap(find.text('Keep playing'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('Quit this match?'), findsNothing);

    // Confirming Quit returns to Home (the previous screen).
    await widgetsBinding.handlePopRoute();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    await tester.tap(find.text('Quit'));
    await tester.pumpAndSettle();
    expect(find.text('Daily Challenge'), findsOneWidget);
  });

  testWidgets('BannerAdWidget renders safely without layout errors in tests',
      (tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: BannerAdWidget(),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byType(BannerAdWidget), findsOneWidget);
  });
}
