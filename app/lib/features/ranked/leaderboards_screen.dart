import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:fx_quiz_legends/core/models/profile.dart';
import 'package:fx_quiz_legends/core/services/friends_service.dart';
import 'package:fx_quiz_legends/core/state/app_state.dart';
import 'package:fx_quiz_legends/core/widgets/common.dart';

/// Local leaderboard (this device, simulated bots) plus a Global tab
/// backed by Firestore (`users` ordered by rating desc, top 100).
/// The Global tab never shows fake rows: signed out it shows a clear
/// empty state, and an empty/error result shows an empty state too.
class LeaderboardsScreen extends ConsumerWidget {
  const LeaderboardsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(appStateProvider);
    return DefaultTabController(
      length: 2,
      child: FxScaffold(
        title: 'Leaderboards',
        showBack: true,
        body: Column(
          children: [
            const TabBar(
              tabs: [
                Tab(text: 'Local'),
                Tab(text: 'Global'),
              ],
            ),
            Expanded(
              child: TabBarView(
                children: [
                  _buildLocal(context, state),
                  _buildGlobal(context, state),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildLocal(BuildContext context, AppState state) {
    final p = state.profile;
    final entries = <({String name, int rating, bool isPlayer, String tag})>[
      (name: p.displayName, rating: p.rating, isPlayer: true, tag: 'You'),
      for (final b in kLocalBots)
        (name: b.name, rating: b.rating, isPlayer: false, tag: 'Local bot'),
    ]..sort((a, b) => b.rating.compareTo(a.rating));
    final myRank = entries.indexWhere((e) => e.isPlayer) + 1;
    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Card(
            child: Padding(
              padding: EdgeInsets.all(16),
              child: Text(
                'Local leaderboard — this device only. Opponents are simulated local bots, not real players. See the Global tab for real players ranked by rating.',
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
    );
  }

  Widget _buildGlobal(BuildContext context, AppState state) {
    final service = FriendsService.instance;
    if (!service.isSignedIn) {
      return const SingleChildScrollView(
        padding: EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Card(
              child: Padding(
                padding: EdgeInsets.all(16),
                child: Text(
                  'Global leaderboard — top 100 players by rating, from all players online.',
                  style: TextStyle(color: Colors.grey),
                ),
              ),
            ),
            EmptyState(
              icon: Icons.emoji_events_outlined,
              title: 'Sign in to see the global board',
              message:
                  'The global leaderboard needs a signed-in account. Sign in with Google to see real players ranked by rating.',
            ),
          ],
        ),
      );
    }
    final myFxUid = state.profile.fxUid;
    return StreamBuilder<List<GlobalLeaderboardEntry>>(
      stream: service.watchGlobalLeaderboard(),
      builder: (context, snap) {
        if (snap.connectionState == ConnectionState.waiting) {
          return const Center(child: CircularProgressIndicator());
        }
        if (snap.hasError) {
          return const EmptyState(
            icon: Icons.cloud_off_outlined,
            title: 'Could not load the global board',
            message:
                'Check your connection and try again. The local board is still available on the Local tab.',
          );
        }
        final entries = snap.data ?? const [];
        if (entries.isEmpty) {
          return const EmptyState(
            icon: Icons.emoji_events_outlined,
            title: 'No players on the global board yet',
            message:
                'No ranked players were found. Play a match and check back.',
          );
        }
        final myIndex = entries.indexWhere((e) => e.fxUid == myFxUid);
        return SingleChildScrollView(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Card(
                child: Padding(
                  padding: EdgeInsets.all(16),
                  child: Text(
                    'Global leaderboard — top 100 players by rating.',
                    style: TextStyle(color: Colors.grey),
                  ),
                ),
              ),
              const SizedBox(height: 8),
              if (myIndex >= 0)
                Card(
                  child: ListTile(
                    leading: const Icon(Icons.emoji_events),
                    title: Text('Your rank: #${myIndex + 1} of ${entries.length} (global)'),
                    subtitle: Text(
                        'Rating ${entries[myIndex].rating} · Level ${entries[myIndex].level}'),
                  ),
                )
              else
                Card(
                  child: ListTile(
                    leading: const Icon(Icons.emoji_events),
                    title: const Text('You are not in the top 100 yet'),
                    subtitle: Text(
                        'Your rating is ${state.profile.rating} · ${state.rankName} — keep playing to climb the global board.'),
                  ),
                ),
              const SizedBox(height: 8),
              for (var i = 0; i < entries.length; i++)
                Card(
                  color: entries[i].fxUid == myFxUid
                      ? Colors.red.shade900
                      : null,
                  child: ListTile(
                    leading: Text('#${i + 1}',
                        style: const TextStyle(
                            fontSize: 18, fontWeight: FontWeight.bold)),
                    title: Text(entries[i].displayName),
                    subtitle: Text(
                      'Level ${entries[i].level}${entries[i].fxUid == myFxUid ? ' · You' : ''}',
                    ),
                    trailing: Text('${entries[i].rating}',
                        style: const TextStyle(fontWeight: FontWeight.bold)),
                  ),
                ),
            ],
          ),
        );
      },
    );
  }
}
