import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:share_plus/share_plus.dart';

import 'package:fx_quiz_legends/core/models/profile.dart';
import 'package:fx_quiz_legends/core/state/app_state.dart';
import 'package:fx_quiz_legends/core/widgets/common.dart';

/// Profile + shareable FX ID Card. Every number is real local data.
class ProfileScreen extends ConsumerStatefulWidget {
  const ProfileScreen({super.key});

  @override
  ConsumerState<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends ConsumerState<ProfileScreen> {
  bool _signingIn = false;
  bool _signingOut = false;

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(appStateProvider);
    final p = state.profile;
    final title = shopItemById(p.equippedTitle).name;
    return FxScaffold(
      title: 'Profile',
      bottomNavIndex: 4,
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Card(
              child: Padding(
                padding: const EdgeInsets.all(20),
                child: Column(
                  children: [
                    CircleAvatar(
                      radius: 36,
                      backgroundColor: Colors.red.shade900,
                      child: Text(
                        p.displayName.isEmpty
                            ? '?'
                            : p.displayName[0].toUpperCase(),
                        style: const TextStyle(
                            fontSize: 32, fontWeight: FontWeight.bold),
                      ),
                    ),
                    const SizedBox(height: 12),
                    Text(p.displayName,
                        style: const TextStyle(
                            fontSize: 22, fontWeight: FontWeight.bold)),
                    Text(title, style: const TextStyle(color: Colors.amber)),
                    const SizedBox(height: 8),
                    SelectableText(p.fxUid,
                        style: const TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.bold,
                            letterSpacing: 1.5)),
                    const Text('FX UID — permanent, never reused',
                        style: TextStyle(color: Colors.grey, fontSize: 12)),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        StatChip(label: 'Level', value: '${state.level}'),
                        StatChip(label: 'XP', value: '${p.xp}'),
                        StatChip(label: 'Coins', value: '${p.coins}'),
                      ],
                    ),
                    Row(
                      children: [
                        StatChip(label: 'Rating', value: '${p.rating}'),
                        StatChip(label: 'Rank', value: state.rankName),
                        StatChip(
                            label: 'Accuracy',
                            value: '${(p.accuracy * 100).round()}%'),
                      ],
                    ),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        Expanded(
                          child: OutlinedButton.icon(
                            onPressed: () {
                              Share.share(
                                'FX Quiz - Legends — ${p.displayName} ($title)\n'
                                'FX UID: ${p.fxUid}\n'
                                'Level ${state.level} · ${state.rankName} · ${p.xp} XP · '
                                '${p.matchesPlayed} matches · ${(p.accuracy * 100).round()}% accuracy',
                              );
                            },
                            icon: const Icon(Icons.share),
                            label: const Text('Share FX ID Card'),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: OutlinedButton.icon(
                            onPressed: () => _editName(context, ref),
                            icon: const Icon(Icons.edit),
                            label: const Text('Edit name'),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
            const SectionHeader(title: 'Account'),
            _accountCard(context, ref, state),
            const SectionHeader(title: 'Quick links'),
            _link(context, Icons.emoji_events, 'Achievements & missions',
                '/achievements'),
            _link(context, Icons.school, 'Category Mastery', '/mastery'),
            _link(context, Icons.timeline, 'Career Timeline', '/timeline'),
            _link(context, Icons.bookmark, 'Learn & revision', '/learn'),
            _link(context, Icons.store, 'Shop', '/shop'),
            _link(context, Icons.star, 'Coins & Premium', '/premium'),
            _link(context, Icons.settings, 'Settings', '/settings'),
            const SectionHeader(title: 'Match history'),
            if (p.history.isEmpty)
              const Card(
                child: Padding(
                  padding: EdgeInsets.all(16),
                  child: Text(
                      'No matches yet. Your match history will appear here after you play.'),
                ),
              )
            else
              for (final m in p.history.take(20))
                Card(
                  child: ListTile(
                    leading: Icon(
                      m.won ? Icons.emoji_events : Icons.quiz,
                      color: m.won ? Colors.amber : Colors.grey,
                    ),
                    title: Text('${m.mode} · ${m.category}'),
                    subtitle: Text(
                        '${m.at.day}/${m.at.month}/${m.at.year} · ${m.correct}/${m.total} correct · ${m.score} pts'),
                    trailing: Text('+${m.xpEarned} XP'),
                  ),
                ),
            const SizedBox(height: 16),
            Text(
              state.isSignedIn
                  ? 'Signed in with Google — your profile is saved online '
                      'under your FX UID. Friends, rooms and leaderboards '
                      'use your online profile.'
                  : state.firebaseAvailable
                      ? 'Not signed in — sign in above to save your profile '
                          'online.'
                      : 'Firebase isn\'t available: '
                          '${state.firebaseInitError ?? 'unknown reason'}. '
                          'Playing local-only for now.',
              style: const TextStyle(color: Colors.grey, fontSize: 12),
              textAlign: TextAlign.center,
            ),
          ],
        ),
      ),
    );
  }

  /// Google account section: signed-in state (name/photo, FX UID,
  /// Sign out) or a "Sign in with Google" button when signed out.
  Widget _accountCard(
      BuildContext context, WidgetRef ref, AppState state) {
    final signedIn = state.isSignedIn;
    final photoUrl = state.googlePhotoUrl;
    final googleName = state.googleDisplayName;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (signedIn) ...[
              Row(
                children: [
                  CircleAvatar(
                    radius: 24,
                    backgroundImage:
                        photoUrl != null ? NetworkImage(photoUrl) : null,
                    backgroundColor: Colors.red.shade900,
                    child: photoUrl == null
                        ? Text(
                            (googleName ?? state.profile.displayName)
                                    .isEmpty
                                ? '?'
                                : (googleName ?? state.profile.displayName)[0]
                                    .toUpperCase(),
                            style: const TextStyle(
                                fontSize: 20, fontWeight: FontWeight.bold),
                          )
                        : null,
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          googleName ?? state.profile.displayName,
                          style: const TextStyle(
                              fontSize: 17, fontWeight: FontWeight.bold),
                        ),
                        const Text(
                          'Signed in with Google',
                          style:
                              TextStyle(color: Colors.green, fontSize: 13),
                        ),
                        SelectableText(
                          state.profile.fxUid,
                          style: const TextStyle(
                              fontSize: 14, fontWeight: FontWeight.bold),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              const Text(
                'Online friends, rooms and leaderboards are enabled. '
                'Your FX UID stays the same.',
                style: TextStyle(color: Colors.grey, fontSize: 12),
              ),
              const SizedBox(height: 12),
              OutlinedButton.icon(
                onPressed: _signingOut ? null : () => _doSignOut(ref),
                icon: _signingOut
                    ? const SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.logout),
                label: const Text('Sign out'),
              ),
            ] else if (!state.firebaseAvailable) ...[
              Text(
                state.firebaseInitError != null
                    ? 'Firebase isn\'t available: ${state.firebaseInitError}. '
                        'Online features need Firebase — your FX UID, stats '
                        'and friends stay on this device for now.'
                    : 'Firebase isn\'t available on this device. '
                        'Online features need Firebase — your FX UID, stats '
                        'and friends stay on this device for now.',
                style: const TextStyle(color: Colors.grey, fontSize: 13),
              ),
            ] else ...[
              const Text(
                'Sign in with Google to enable real friends, rooms and '
                'online leaderboards. Your FX UID stays the same and '
                'your local stats carry over.',
                style: TextStyle(fontSize: 13),
              ),
              const SizedBox(height: 12),
              ElevatedButton.icon(
                onPressed: _signingIn ? null : () => _doSignIn(ref),
                icon: _signingIn
                    ? const SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.login),
                label: const Text('Sign in with Google'),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Future<void> _doSignIn(WidgetRef ref) async {
    setState(() => _signingIn = true);
    final error = await ref.read(appStateProvider).signInWithGoogle();
    if (!mounted) return;
    setState(() => _signingIn = false);
    if (error != null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(error)),
      );
    } else if (ref.read(appStateProvider).isSignedIn) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Signed in with Google.')),
      );
    }
  }

  Future<void> _doSignOut(WidgetRef ref) async {
    setState(() => _signingOut = true);
    await ref.read(appStateProvider).signOut();
    if (!mounted) return;
    setState(() => _signingOut = false);
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Signed out. Playing local-only.')),
    );
  }

  Widget _link(
      BuildContext context, IconData icon, String label, String route) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Card(
        child: ListTile(
          leading: Icon(icon),
          title: Text(label),
          trailing: const Icon(Icons.chevron_right),
          onTap: () => context.go(route),
        ),
      ),
    );
  }

  Future<void> _editName(BuildContext context, WidgetRef ref) async {
    final state = ref.read(appStateProvider);
    final controller = TextEditingController(text: state.profile.displayName);
    final name = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Display name'),
        content: TextField(
          controller: controller,
          maxLength: 20,
          decoration: const InputDecoration(
            hintText: 'Your display name',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.of(ctx).pop(controller.text),
            child: const Text('Save'),
          ),
        ],
      ),
    );
    if (name != null && name.trim().isNotEmpty) {
      await state.setDisplayName(name);
    }
  }
}
