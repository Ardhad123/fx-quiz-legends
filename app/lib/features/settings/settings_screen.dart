import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

import 'package:fx_quiz_legends/core/services/sound_service.dart';
import 'package:fx_quiz_legends/core/state/app_state.dart';
import 'package:fx_quiz_legends/core/version.dart';
import 'package:fx_quiz_legends/core/widgets/animated.dart';
import 'package:fx_quiz_legends/core/widgets/common.dart';

/// Settings: notifications, accessibility (text scale, reduced motion),
/// privacy, account export (real JSON) and local account deletion.
class SettingsScreen extends ConsumerWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(appStateProvider);
    final s = state.profile.settings;
    return FxScaffold(
      title: 'Settings',
      showBack: true,
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const SectionHeader(title: 'Notifications'),
            SwitchListTile(
              title: const Text('Notifications'),
              subtitle:
                  const Text('Match reminders and daily challenge alerts'),
              value: s.notifications,
              onChanged: (v) async {
                s.notifications = v;
                await state.save();
              },
            ),
            SwitchListTile(
              title: const Text('Daily challenge reminder'),
              subtitle: const Text('Remind me to play the Daily Challenge'),
              value: s.dailyReminder,
              onChanged: (v) async {
                s.dailyReminder = v;
                await state.save();
              },
            ),
            SwitchListTile(
              title: const Text('Sound effects'),
              value: s.sound,
              onChanged: (v) async {
                s.sound = v;
                SoundService.syncFromSettings(v);
                await state.save();
              },
            ),
            const SectionHeader(title: 'Accessibility'),
            ListTile(
              title: const Text('Text size'),
              subtitle: Slider(
                value: s.textScale,
                min: 0.8,
                max: 1.6,
                divisions: 8,
                label: '${(s.textScale * 100).round()}%',
                onChanged: (v) async {
                  s.textScale = v;
                  await state.save();
                },
              ),
              trailing: Text('${(s.textScale * 100).round()}%'),
            ),
            SwitchListTile(
              title: const Text('Reduce motion'),
              subtitle:
                  const Text('Turn off background animation and transitions'),
              value: s.reducedMotion,
              onChanged: (v) async {
                s.reducedMotion = v;
                FxMotion.syncFromSettings(v);
                await state.save();
              },
            ),
            const SectionHeader(title: 'Privacy'),
            SwitchListTile(
              title: const Text('Appear on local leaderboard'),
              value: s.showOnLeaderboard,
              onChanged: (v) async {
                s.showOnLeaderboard = v;
                await state.save();
              },
            ),
            SwitchListTile(
              title: const Text('Allow friend requests'),
              subtitle: const Text('Applies when online friends arrive'),
              value: s.allowFriendRequests,
              onChanged: (v) async {
                s.allowFriendRequests = v;
                await state.save();
              },
            ),
            const SectionHeader(title: 'Account & data'),
            Card(
              child: Column(
                children: [
                  ListTile(
                    leading: const Icon(Icons.download),
                    title: const Text('Export my data (JSON)'),
                    subtitle: const Text(
                        'Downloads your profile, stats, ledger and settings as a JSON file you can share or keep.'),
                    onTap: () => _export(context, state),
                  ),
                  const Divider(height: 1),
                  ListTile(
                    leading:
                        const Icon(Icons.delete_forever, color: Colors.red),
                    title: const Text('Delete local account',
                        style: TextStyle(color: Colors.red)),
                    subtitle: const Text(
                        'Erases your profile, stats, friends and ledger from this device. Your FX UID will not be reused. This cannot be undone.'),
                    onTap: () => _deleteAccount(context, ref),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),
            Text(
              state.firebaseAvailable
                  ? 'Your profile is saved online under your FX UID.'
                  : 'Playing local-only — sign in to save your profile online.',
              style: const TextStyle(color: Colors.grey, fontSize: 12),
              textAlign: TextAlign.center,
            ),
            const SectionHeader(title: 'Diagnostics'),
            Card(
              child: Column(
                children: [
                  ValueListenableBuilder<String>(
                    valueListenable: AppVersion.labelNotifier,
                    builder: (context, label, _) => ListTile(
                      title: const Text('App version'),
                      subtitle: Text(label),
                    ),
                  ),
                  const Divider(height: 1),
                  ListTile(
                    title: const Text('Firebase status'),
                    subtitle: Text(state.firebaseAvailable
                        ? 'Connected'
                        : 'Not available: '
                            '${state.firebaseInitError ?? 'unknown reason'}'),
                  ),
                  const Divider(height: 1),
                  ListTile(
                    title: const Text('FX UID'),
                    subtitle: SelectableText(state.profile.fxUid),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),
          ],
        ),
      ),
    );
  }

  Future<void> _export(BuildContext context, AppState state) async {
    try {
      final dir = await getTemporaryDirectory();
      final file = File('${dir.path}/fx-quiz-legends-export.json');
      await file.writeAsString(state.exportJson());
      await Share.shareXFiles(
        [XFile(file.path)],
        text: 'FX Quiz - Legends — my local account export.',
      );
    } catch (e) {
      if (context.mounted) {
        showFxSnack(context, 'Export failed: $e');
      }
    }
  }

  Future<void> _deleteAccount(BuildContext context, WidgetRef ref) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete local account?'),
        content: const Text(
            'This erases your profile, FX UID, stats, friends, coins and ledger from this device. A fresh profile will be created. This cannot be undone.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Delete everything',
                style: TextStyle(color: Colors.red)),
          ),
        ],
      ),
    );
    if (confirm == true) {
      await ref.read(appStateProvider).deleteLocalAccount();
      if (context.mounted) {
        showFxSnack(
            context, 'Local account deleted. A fresh profile was created.');
        context.go('/');
      }
    }
  }
}
