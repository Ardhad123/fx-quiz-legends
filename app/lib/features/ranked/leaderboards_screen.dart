import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:fx_quiz_legends/core/models/profile.dart';
import 'package:fx_quiz_legends/core/state/app_state.dart';
import 'package:fx_quiz_legends/core/widgets/common.dart';

/// LOCAL leaderboard only. The player plus clearly-labelled local bots,
/// ranked by rating. Never presented as a global board — there is no
/// server in this build.
class LeaderboardsScreen extends ConsumerWidget {
  const LeaderboardsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(appStateProvider);
    final p = state.profile;
    final entries = <({String name, int rating, bool isPlayer, String tag})>[
      (name: p.displayName, rating: p.rating, isPlayer: true, tag: 'You'),
      for (final b in kLocalBots)
        (name: b.name, rating: b.rating, isPlayer: false, tag: 'Local bot'),
    ]..sort((a, b) => b.rating.compareTo(a.rating));
    final myRank = entries.indexWhere((e) => e.isPlayer) + 1;
    return FxScaffold(
      title: 'Leaderboards',
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Card(
              child: Padding(
                padding: EdgeInsets.all(16),
                child: Text(
                  'Local leaderboard — this device only. Opponents are simulated local bots, not real players. Online global leaderboards need the server, which is not connected in this build.',
                  style: TextStyle(color: Colors.grey),
                ),
              ),
            ),
            const SizedBox(height: 8),
            Card(
              child: ListTile(
                leading: const Icon(Icons.emoji_events),
                title: Text('Your rank: #$myRank of ${entries.length} (local)'),
                subtitle: Text(
                    'Rating ${p.rating} · ${state.rankName} · ${p.wins} wins in ${p.matchesPlayed} matches'),
              ),
            ),
            const SizedBox(height: 8),
            for (var i = 0; i < entries.length; i++)
              Card(
                color: entries[i].isPlayer ? Colors.red.shade900 : null,
                child: ListTile(
                  leading: Text('#${i + 1}',
                      style: const TextStyle(
                          fontSize: 18, fontWeight: FontWeight.bold)),
                  title: Text(entries[i].name),
                  subtitle: Text(entries[i].tag),
                  trailing: Text('${entries[i].rating}',
                      style: const TextStyle(fontWeight: FontWeight.bold)),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
