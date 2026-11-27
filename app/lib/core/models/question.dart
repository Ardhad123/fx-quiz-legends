/// Question models + category / difficulty definitions.
/// Source of truth for counts: assets/questions/questions.json — 300
/// original questions, 30 per category. The app must display 300 and
/// never claim 50,000 (the PRD target, not the shipped count).
enum Difficulty { easy, medium, hard, expert, random }

extension DifficultyLabel on Difficulty {
  String get label => switch (this) {
        Difficulty.easy => 'Easy',
        Difficulty.medium => 'Medium',
        Difficulty.hard => 'Hard',
        Difficulty.expert => 'Expert',
        Difficulty.random => 'Random',
      };

  /// Score multiplier for this difficulty.
  double get multiplier => switch (this) {
        Difficulty.easy => 1.0,
        Difficulty.medium => 1.25,
        Difficulty.hard => 1.5,
        Difficulty.expert => 2.0,
        Difficulty.random => 1.25,
      };

  static Difficulty fromLabel(String value) => switch (value) {
        'Easy' => Difficulty.easy,
        'Medium' => Difficulty.medium,
        'Hard' => Difficulty.hard,
        'Expert' => Difficulty.expert,
        _ => Difficulty.easy,
      };
}

class Question {
  const Question({
    required this.id,
    required this.category,
    required this.difficulty,
    required this.question,
    required this.options,
    required this.correctIndex,
    required this.explanation,
  });

  factory Question.fromJson(Map<String, dynamic> json) {
    final options =
        (json['options'] as List<dynamic>).map((e) => e.toString()).toList();
    return Question(
      id: json['id'].toString(),
      category: json['category'].toString(),
      difficulty: DifficultyLabel.fromLabel(json['difficulty'].toString()),
      question: json['question'].toString(),
      options: options,
      correctIndex: json['correctIndex'] as int,
      explanation: (json['explanation'] as String?) ?? '',
    );
  }

  final String id;
  final String category;
  final Difficulty difficulty;
  final String question;
  final List<String> options;
  final int correctIndex;
  final String explanation;

  String get correctAnswer => options[correctIndex];

  /// Progressive clues for Mystery Challenge. Clue 1 is the category,
  /// clue 2 the first letter + length of the answer, clue 3 the start
  /// of the explanation. Revealing more clues lowers the point multiplier.
  List<String> get clues => [
        'Category: $category',
        'The answer starts with "${correctAnswer.isEmpty ? '?' : correctAnswer[0]}" '
            'and has ${correctAnswer.length} characters.',
        explanation.isEmpty
            ? 'Difficulty: ${difficulty.label}.'
            : 'Hint: ${explanation.length > 90 ? explanation.substring(0, 90) : explanation}…',
      ];
}

/// The 10 categories shipped in the local bank (30 questions each).
const List<String> kCategories = [
  'Science',
  'Sports',
  'History',
  'Politics',
  'Horror & Mystery',
  'Geography',
  'Technology',
  'Entertainment',
  'General Knowledge',
  'Brain & Logic',
];

/// Real, verified count of the bundled question bank.
const int kQuestionBankCount = 300;
