import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import 'package:fx_quiz_legends/core/game/game_config.dart';
import 'package:fx_quiz_legends/core/models/question.dart';
import 'package:fx_quiz_legends/core/services/question_repository.dart';
import 'package:fx_quiz_legends/core/state/app_state.dart';
import 'package:fx_quiz_legends/core/widgets/common.dart';

/// Learn Mode hub: bookmarked questions, missed questions to revise,
/// and a revision session (Learn Mode game) built from them.
class LearnScreen extends ConsumerStatefulWidget {
  const LearnScreen({super.key});

  @override
  ConsumerState<LearnScreen> createState() => _LearnScreenState();
}

class _LearnScreenState extends ConsumerState<LearnScreen> {
  List<Question> _bookmarked = [];
  List<Question> _missed = [];
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final repo = await QuestionRepository.load();
    final p = ref.read(appStateProvider).profile;
    if (!mounted) return;
    setState(() {
      _bookmarked = p.bookmarks.map(repo.byId).whereType<Question>().toList();
      _missed =
          p.missedQuestionIds.map(repo.byId).whereType<Question>().toList();
      _loading = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    return FxScaffold(
      title: 'Learn & Revision',
      showBack: true,
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : SingleChildScrollView(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text('Learn Mode',
                              style: TextStyle(
                                  fontSize: 18, fontWeight: FontWeight.bold)),
                          const SizedBox(height: 6),
                          const Text(
                            'No timer. Every answer shows its explanation, and you can bookmark questions to revise later. Your revision set starts with bookmarked and missed questions.',
                          ),
                          const SizedBox(height: 12),
                          ElevatedButton(
                            onPressed: () => context.push('/game',
                                extra: const GameConfig(mode: GameMode.learn)),
                            child: const Text('Start revision session'),
                          ),
                        ],
                      ),
                    ),
                  ),
                  SectionHeader(
                    title: 'Bookmarked (${_bookmarked.length})',
                  ),
                  if (_bookmarked.isEmpty)
                    const Card(
                      child: Padding(
                        padding: EdgeInsets.all(16),
                        child: Text(
                            'No bookmarks yet. Bookmark questions from a match or from Learn Mode to revise them here.'),
                      ),
                    )
                  else
                    for (final q in _bookmarked) _questionCard(q, true),
                  SectionHeader(
                      title: 'Missed — revise these (${_missed.length})'),
                  if (_missed.isEmpty)
                    const Card(
                      child: Padding(
                        padding: EdgeInsets.all(16),
                        child: Text(
                            'Nothing missed yet. Questions you answer wrong will appear here for revision.'),
                      ),
                    )
                  else
                    for (final q in _missed) _questionCard(q, false),
                  const SizedBox(height: 16),
                ],
              ),
            ),
    );
  }

  Widget _questionCard(Question q, bool bookmarked) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(q.question,
                style: const TextStyle(fontWeight: FontWeight.bold)),
            const SizedBox(height: 6),
            Text('Answer: ${q.correctAnswer}'),
            const SizedBox(height: 4),
            Text(q.explanation, style: const TextStyle(color: Colors.grey)),
            Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                if (bookmarked)
                  TextButton.icon(
                    onPressed: () async {
                      await ref.read(appStateProvider).toggleBookmark(q.id);
                      await _load();
                    },
                    icon: const Icon(Icons.bookmark),
                    label: const Text('Remove bookmark'),
                  )
                else
                  TextButton(
                    onPressed: () async {
                      await ref.read(appStateProvider).clearMissed(q.id);
                      await _load();
                    },
                    child: const Text('Mark as revised'),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
