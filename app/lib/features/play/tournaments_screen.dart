import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import 'package:fx_quiz_legends/core/game/game_config.dart';
import 'package:fx_quiz_legends/core/services/tournament_session.dart';
import 'package:fx_quiz_legends/core/state/app_state.dart';
import 'package:fx_quiz_legends/core/widgets/common.dart';

/// Local single-elimination tournament, bracket of 16. All opponents
/// except you are clearly-labelled local bots.
class TournamentsScreen extends ConsumerStatefulWidget {
  const TournamentsScreen({super.key});

  @override
  ConsumerState<TournamentsScreen> createState() => _TournamentsScreenState();
}

class _TournamentsScreenState extends ConsumerState<TournamentsScreen> {
  final _session = TournamentSession.instance;

  @override
  void initState() {
    super.initState();
    _session.addListener(_onChange);
  }

  void _onChange() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    _session.removeListener(_onChange);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(appStateProvider);
    final pairings = _session.currentPairings;
    final inBracket = pairings.contains(state.profile.displayName);
    return FxScaffold(
      title: 'Tournaments',
      showBack: true,
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Card(
              child: Padding(
                padding: EdgeInsets.all(16),
                child: Text(
                  'Local tournament, single elimination, bracket of 16. Every opponent except you is a local bot. Win your match to advance; lose and you are eliminated.',
                  style: TextStyle(color: Colors.grey),
                ),
              ),
            ),
            if (!_session.started || _session.champion != null) ...[
              const SizedBox(height: 12),
              if (_session.champion != null)
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(20),
                    child: Column(
                      children: [
                        const Icon(Icons.emoji_events,
                            size: 48, color: Colors.amber),
                        const SizedBox(height: 8),
                        Text(
                          _session.champion == state.profile.displayName
                              ? 'You are the Champion!'
                              : 'Champion: ${_session.champion}',
                          style: const TextStyle(
                              fontSize: 20, fontWeight: FontWeight.bold),
                          textAlign: TextAlign.center,
                        ),
                      ],
                    ),
                  ),
                ),
              const SizedBox(height: 8),
              ElevatedButton(
                onPressed: () {
                  _session.start(state.profile.displayName);
                },
                child: Text(_session.champion != null
                    ? 'Start a new tournament'
                    : 'Start tournament (bracket of 16)'),
              ),
            ] else ...[
              const SizedBox(height: 12),
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    children: [
                      Text(_session.roundLabel,
                          style: const TextStyle(
                              fontSize: 20, fontWeight: FontWeight.bold)),
                      const SizedBox(height: 4),
                      Text(
                          '${_session.playersInRound} players remain · you are ${state.profile.displayName}'),
                      const SizedBox(height: 12),
                      if (inBracket)
                        ElevatedButton(
                          onPressed: () => context.push('/game',
                              extra: const GameConfig(mode: GameMode.tournament)),
                          child: Text('Play my ${_session.roundLabel} match'),
                        )
                      else
                        const Text(
                          'You were eliminated from this tournament. Start a new one to play again.',
                          textAlign: TextAlign.center,
                        ),
                    ],
                  ),
                ),
              ),
              const SectionHeader(title: 'Bracket — this round'),
              for (var i = 0; i < pairings.length; i += 2)
                Card(
                  child: ListTile(
                    title: Text(pairings[i]),
                    subtitle: Text(pairings[i + 1]),
                    trailing: (pairings[i] == state.profile.displayName ||
                            pairings[i + 1] == state.profile.displayName)
                        ? const Text('Your match',
                            style: TextStyle(color: Colors.amber))
                        : const Text('Bot vs bot (simulated)'),
                  ),
                ),
            ],
            const SizedBox(height: 16),
          ],
        ),
      ),
    );
  }
}
