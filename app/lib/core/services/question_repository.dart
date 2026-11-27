import 'dart:convert';
import 'dart:math';

import 'package:flutter/services.dart';

import 'package:fx_quiz_legends/core/models/question.dart';

/// Loads the bundled question bank and serves selections.
/// No network, no Firebase — the bank is a local asset.
class QuestionRepository {
  QuestionRepository._(this._questions);
  final List<Question> _questions;

  static QuestionRepository? _instance;

  static Future<QuestionRepository> load() async {
    if (_instance != null) return _instance!;
    final raw = await rootBundle.loadString('assets/questions/questions.json');
    final decoded = jsonDecode(raw) as List<dynamic>;
    final questions = decoded
        .map((e) => Question.fromJson(e as Map<String, dynamic>))
        .toList();
    _instance = QuestionRepository._(questions);
    return _instance!;
  }

  /// Test / offline constructor from already-parsed questions.
  static QuestionRepository fromQuestions(List<Question> questions) =>
      QuestionRepository._(List.of(questions));

  List<Question> get all => List.unmodifiable(_questions);
  int get totalCount => _questions.length;

  int countForCategory(String category) =>
      _questions.where((q) => q.category == category).length;

  List<Question> byCategory(String category) =>
      _questions.where((q) => q.category == category).toList();

  List<Question> filtered({String? category, Difficulty? difficulty}) {
    return _questions.where((q) {
      if (category != null && category != 'All' && q.category != category) {
        return false;
      }
      if (difficulty != null &&
          difficulty != Difficulty.random &&
          q.difficulty != difficulty) {
        return false;
      }
      return true;
    }).toList();
  }

  /// Random selection without repeats inside one session. If the pool
  /// is smaller than [count], the pool is shuffled and cycled so the
  /// caller still gets [count] questions (marked by re-use only when
  /// unavoidable — with 300 questions this never happens for <=30).
  List<Question> randomSelection({
    String? category,
    Difficulty? difficulty,
    required int count,
    Random? random,
  }) {
    final pool = filtered(category: category, difficulty: difficulty);
    if (pool.isEmpty) return [];
    final r = random ?? Random();
    final shuffled = List<Question>.of(pool)..shuffle(r);
    if (shuffled.length >= count) return shuffled.take(count).toList();
    final out = <Question>[...shuffled];
    while (out.length < count) {
      final extra = List<Question>.of(pool)..shuffle(r);
      out.addAll(extra);
    }
    return out.take(count).toList();
  }

  /// Date-seeded Daily Challenge set: same 10 questions for everyone
  /// on the same device on the same day, different the next day.
  List<Question> dailySelection(DateTime date, {int count = 10}) {
    final seed = date.year * 10000 + date.month * 100 + date.day;
    return randomSelection(count: count, random: Random(seed));
  }

  Question? byId(String id) {
    for (final q in _questions) {
      if (q.id == id) return q;
    }
    return null;
  }
}
