import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import 'package:fx_quiz_legends/core/game/game_config.dart';
import 'package:fx_quiz_legends/core/models/question.dart';
import 'package:fx_quiz_legends/core/widgets/common.dart';

/// Play hub: every mode listed with its real rules. Classic opens a
/// category + difficulty picker; other modes open a rules sheet first
/// (PRD: explain scoring rules before a match).
class PlayHubScreen extends StatelessWidget {
  const PlayHubScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return FxScaffold(
      title: 'Play',
      bottomNavIndex: 1,
      body: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const SectionHeader(title: 'Solo modes'),
            _modeTile(context, GameMode.classic, Icons.quiz),
            _modeTile(context, GameMode.blitz, Icons.bolt),
            _modeTile(context, GameMode.endless, Icons.all_inclusive),
            _modeTile(context, GameMode.survival, Icons.favorite),
            _modeTile(context, GameMode.daily, Icons.calendar_month),
            _modeTile(context, GameMode.learn, Icons.school),
            _modeTile(context, GameMode.boss, Icons.nightlight_round),
            _modeTile(context, GameMode.confidence, Icons.psychology),
            _modeTile(context, GameMode.mystery, Icons.search),
            const SectionHeader(title: 'Competitive & social (local)'),
            _modeTile(context, GameMode.ranked, Icons.emoji_events),
            _modeTile(context, GameMode.private, Icons.meeting_room),
            _modeTile(context, GameMode.team, Icons.groups),
            _modeTile(context, GameMode.tournament, Icons.emoji_events),
            const Padding(
              padding: EdgeInsets.all(16),
              child: Text(
                'Online multiplayer is not connected in this local-first build. Ranked, private rooms, team battles and tournaments run against clearly-labelled local bots on this device.',
                style: TextStyle(color: Colors.grey, fontSize: 12),
                textAlign: TextAlign.center,
              ),
            ),
            const SizedBox(height: 16),
          ],
        ),
      ),
    );
  }

  Widget _modeTile(BuildContext context, GameMode mode, IconData icon) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
      child: Card(
        child: ListTile(
          leading: Icon(icon, color: Colors.red.shade300),
          title: Text(mode.label),
          subtitle: Text(mode.description),
          trailing: const Icon(Icons.chevron_right),
          onTap: () {
            if (mode == GameMode.classic ||
                mode == GameMode.blitz ||
                mode == GameMode.endless ||
                mode == GameMode.survival) {
              context.push('/play/setup', extra: mode);
            } else if (mode == GameMode.ranked) {
              context.go('/ranked');
            } else if (mode == GameMode.private) {
              context.push('/rooms');
            } else if (mode == GameMode.tournament) {
              context.push('/tournaments');
            } else if (mode == GameMode.team) {
              _showRulesAndStart(context, mode);
            } else {
              _showRulesAndStart(context, mode);
            }
          },
        ),
      ),
    );
  }

  void _showRulesAndStart(BuildContext context, GameMode mode) {
    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(mode.label),
        content: Text(
          '${mode.description}\n\nScoring: 10 seconds per question (5 in Blitz). '
          'Correct answer: 100 base points + up to 50 time bonus + up to 50 streak bonus, '
          'multiplied by difficulty (Easy x1, Medium x1.25, Hard x1.5, Expert x2). '
          'Wrong answers score 0 and never subtract points. '
          'XP: 1 per 10 points + 10 for finishing + 15 for a perfect score. '
          'Coins: 5 per correct answer + 20 for a win.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () {
              Navigator.of(ctx).pop();
              context.push('/game', extra: GameConfig(mode: mode));
            },
            child: const Text('Start'),
          ),
        ],
      ),
    );
  }
}

/// Category + difficulty picker for Classic / Blitz / Endless / Survival.
class ModeSetupScreen extends StatefulWidget {
  const ModeSetupScreen({super.key, required this.mode});
  final GameMode mode;

  @override
  State<ModeSetupScreen> createState() => _ModeSetupScreenState();
}

class _ModeSetupScreenState extends State<ModeSetupScreen> {
  String _category = 'All';
  Difficulty _difficulty = Difficulty.random;

  @override
  Widget build(BuildContext context) {
    return FxScaffold(
      title: widget.mode.label,
      showBack: true,
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(widget.mode.description),
            const SizedBox(height: 8),
            const Text(
              'Scoring: 100 base points per correct answer + up to 50 time bonus + up to 50 streak bonus, multiplied by difficulty. Wrong answers score 0.',
              style: TextStyle(color: Colors.grey),
            ),
            const SectionHeader(title: 'Category'),
            Wrap(
              spacing: 8,
              children: [
                _chip('All', _category == 'All', () {
                  setState(() => _category = 'All');
                }),
                for (final c in kCategories)
                  _chip(c, _category == c, () {
                    setState(() => _category = c);
                  }),
              ],
            ),
            const SectionHeader(title: 'Difficulty'),
            Wrap(
              spacing: 8,
              children: [
                for (final d in Difficulty.values)
                  _chip(d.label, _difficulty == d, () {
                    setState(() => _difficulty = d);
                  }),
              ],
            ),
            const SizedBox(height: 24),
            ElevatedButton(
              onPressed: () => context.push(
                '/game',
                extra: GameConfig(
                  mode: widget.mode,
                  category: _category,
                  difficulty: _difficulty,
                ),
              ),
              child: const Text('Start match'),
            ),
          ],
        ),
      ),
    );
  }

  Widget _chip(String label, bool selected, VoidCallback onTap) {
    return ChoiceChip(
      label: Text(label),
      selected: selected,
      selectedColor: Colors.red.shade900,
      onSelected: (_) => onTap(),
    );
  }
}
