import 'package:flutter_test/flutter_test.dart';

import 'package:fx_quiz_legends/core/models/question.dart';
import 'package:fx_quiz_legends/core/services/question_repository.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('loads the real bundled bank: 300 questions, 30 per category', () async {
    final repo = await QuestionRepository.load();
    expect(repo.totalCount, 300);
    for (final category in kCategories) {
      expect(repo.countForCategory(category), 30,
          reason: 'expected 30 questions in $category');
    }
    // Every question is well-formed.
    for (final q in repo.all) {
      expect(q.options.length, 4);
      expect(q.correctIndex, inInclusiveRange(0, 3));
      expect(q.question, isNotEmpty);
      expect(q.explanation, isNotEmpty);
    }
    final ids = repo.all.map((q) => q.id).toSet();
    expect(ids.length, 300);
  });

  test('random selection has no repeats and respects filters', () async {
    final repo = await QuestionRepository.load();
    final selection = repo.randomSelection(category: 'Science', count: 10);
    expect(selection.length, 10);
    expect(selection.map((q) => q.id).toSet().length, 10);
    expect(selection.every((q) => q.category == 'Science'), isTrue);
    final hard = repo.randomSelection(difficulty: Difficulty.hard, count: 5);
    expect(hard.every((q) => q.difficulty == Difficulty.hard), isTrue);
  });

  test('daily selection is date-seeded and stable for the same day', () async {
    final repo = await QuestionRepository.load();
    final day = DateTime(2026, 11, 27);
    final a = repo.dailySelection(day);
    final b = repo.dailySelection(day);
    expect(a.length, 10);
    expect(a.map((q) => q.id).toList(), b.map((q) => q.id).toList());
    final other = repo.dailySelection(DateTime(2026, 11, 28));
    expect(other.map((q) => q.id).toList(), isNot(a.map((q) => q.id).toList()));
  });
}
