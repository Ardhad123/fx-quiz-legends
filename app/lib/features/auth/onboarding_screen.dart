import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import 'package:fx_quiz_legends/core/state/app_state.dart';
import 'package:fx_quiz_legends/core/widgets/common.dart';

/// First-launch welcome flow (route '/onboarding').
///
/// Step 1 — sign in FIRST with Google (or skip to play local-only).
/// Step 2 — set up the account display name, stored on Firebase when
/// signed in. Home is only reachable by completing Step 2.
class OnboardingScreen extends ConsumerStatefulWidget {
  const OnboardingScreen({super.key});

  @override
  ConsumerState<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends ConsumerState<OnboardingScreen> {
  final _nameController = TextEditingController();
  int _step = 0;
  bool _signingIn = false;
  bool _exitDialogOpen = false;

  @override
  void initState() {
    super.initState();
    final state = ref.read(appStateProvider);
    // A restored session skips Step 1 entirely.
    if (state.isSignedIn) _step = 1;
    _nameController.text = _suggestedName(state);
  }

  @override
  void dispose() {
    _nameController.dispose();
    super.dispose();
  }

  /// Google display name when signed in, else the current local name
  /// (unless it is still the default 'Player', then empty).
  String _suggestedName(AppState state) {
    final googleName = state.googleDisplayName?.trim() ?? '';
    if (state.isSignedIn && googleName.isNotEmpty) {
      return googleName.length > 20 ? googleName.substring(0, 20) : googleName;
    }
    final localName = state.profile.displayName;
    return localName == 'Player' ? '' : localName;
  }

  void _goToStep2() {
    final state = ref.read(appStateProvider);
    // Prefill with the Google name on a fresh sign-in.
    if (_nameController.text.trim().isEmpty) {
      _nameController.text = _suggestedName(state);
    }
    setState(() => _step = 1);
  }

  Future<void> _signIn() async {
    if (_signingIn) return;
    setState(() => _signingIn = true);
    final state = ref.read(appStateProvider);
    final error = await state.signInWithGoogle();
    if (!mounted) return;
    setState(() => _signingIn = false);
    if (error != null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(error)),
      );
      return;
    }
    // User cancelled the picker: signInWithGoogle returns null with
    // no session — stay on Step 1 so they can retry or skip.
    if (!ref.read(appStateProvider).isSignedIn) return;
    _goToStep2();
  }

  Future<void> _handleBack(AppState state) async {
    if (_step == 1 && !state.isSignedIn) {
      setState(() => _step = 0);
      return;
    }
    if (_exitDialogOpen || !mounted) return;
    _exitDialogOpen = true;
    try {
      final shouldExit = await confirmExitAppDialog(context);
      if (shouldExit && mounted) {
        await SystemNavigator.pop();
      }
    } finally {
      _exitDialogOpen = false;
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(appStateProvider);
    final canReturnToStep1 = _step == 1 && !state.isSignedIn;
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (didPop) return;
        _handleBack(state);
      },
      child: FxScaffold(
        title: 'Welcome to FX Quiz - Legends',
        showBack: canReturnToStep1,
        onBack: canReturnToStep1 ? () => setState(() => _step = 0) : null,
        body: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Text(
                'FX Quiz - Legends',
                style: TextStyle(fontSize: 28, fontWeight: FontWeight.bold),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 8),
              const Text(
                '300 original questions across 10 categories. Play with friends, join rooms and climb the leaderboards online.',
                textAlign: TextAlign.center,
                style: TextStyle(color: Colors.grey),
              ),
              const SizedBox(height: 24),
              if (_step == 0) ..._buildStep1(state) else ..._buildStep2(state),
            ],
          ),
        ),
      ),
    );
  }

  List<Widget> _buildStep1(AppState state) {
    return [
      if (state.firebaseAvailable) ...[
        ElevatedButton(
          onPressed: _signingIn ? null : _signIn,
          child: _signingIn
              ? const SizedBox(
                  height: 20,
                  width: 20,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : const Text('Sign in with Google'),
        ),
        const SizedBox(height: 8),
        const Text(
          'Sign in to save your profile, friends and progress online.',
          textAlign: TextAlign.center,
          style: TextStyle(color: Colors.grey, fontSize: 12),
        ),
        const SizedBox(height: 16),
        TextButton(
          onPressed: _goToStep2,
          child: const Text('Continue without signing in'),
        ),
      ] else ...[
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Text(
              state.firebaseInitError ??
                  "Firebase isn't available on this device",
              textAlign: TextAlign.center,
              style: const TextStyle(color: Colors.grey),
            ),
          ),
        ),
        const SizedBox(height: 16),
        ElevatedButton(
          onPressed: _goToStep2,
          child: const Text('Continue offline'),
        ),
      ],
    ];
  }

  List<Widget> _buildStep2(AppState state) {
    final p = state.profile;
    return [
      Card(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            children: [
              const Text(
                'Your permanent FX UID',
                style: TextStyle(color: Colors.grey),
              ),
              const SizedBox(height: 4),
              SelectableText(
                p.fxUid,
                style: const TextStyle(
                  fontSize: 22,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 4),
              const Text(
                'Share this ID so friends can add you. It never changes.',
                style: TextStyle(color: Colors.grey, fontSize: 12),
                textAlign: TextAlign.center,
              ),
            ],
          ),
        ),
      ),
      const SizedBox(height: 16),
      TextField(
        controller: _nameController,
        maxLength: 20,
        decoration: const InputDecoration(
          labelText: 'Display name',
          hintText: 'e.g. QuizKing',
          border: OutlineInputBorder(),
        ),
      ),
      const SizedBox(height: 16),
      ElevatedButton(
        onPressed: () async {
          final name = _nameController.text.trim();
          if (name.isNotEmpty) {
            await state.setDisplayName(name);
          }
          await state.setOnboarded();
          if (mounted) context.go('/');
        },
        child: const Text('Start playing'),
      ),
      if (state.isSignedIn) ...[
        const SizedBox(height: 12),
        const Text(
          'Signed in — your profile is saved to your account.',
          style: TextStyle(color: Colors.grey, fontSize: 12),
          textAlign: TextAlign.center,
        ),
      ],
    ];
  }
}
