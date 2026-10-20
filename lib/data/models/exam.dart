import 'user_profile.dart';

/// Placement exam question kinds. The brief asks for a mixed 5–8 minute test.
enum ExamQuestionType {
  /// Written multiple choice — the one place we allow text on purpose.
  multipleChoice,

  /// Audio is played, the learner picks what they heard/understood.
  listening,

  /// Learner speaks; judged by the same local fuzzy matcher as conversations.
  spoken;

  static ExamQuestionType fromId(String? id) => values.firstWhere(
        (t) => t.name == id,
        orElse: () => ExamQuestionType.multipleChoice,
      );
}

class ExamQuestion {
  const ExamQuestion({
    required this.id,
    required this.type,
    required this.weight,
    this.prompt,
    this.promptEnglish,
    this.audioText,
    this.options = const [],
    this.correctIndex,
    this.accept = const [],
    this.requireAny = const [],
    this.icon,
    this.level = ProficiencyLevel.a1,
  });

  final String id;
  final ExamQuestionType type;

  /// How much this question contributes to the level estimate. Harder items
  /// weigh more, so a beginner who guesses one right doesn't jump a level.
  final double weight;

  /// The CEFR band this item tests, matching the `level` on the course's
  /// conversations. Placement is decided band by band (see
  /// `PlacementScorer`), not from one blended percentage, so a learner who
  /// aces the A1 items but misses every A2 one lands at A1 whatever the
  /// overall score says.
  final ProficiencyLevel level;

  /// Shown on screen (multiple choice only).
  final String? prompt;
  final String? promptEnglish;

  /// Spoken aloud by TTS (listening + spoken prompts).
  final String? audioText;

  final List<String> options;
  final int? correctIndex;

  /// Acceptable spoken answers, fuzzy-matched.
  final List<String> accept;
  final List<List<String>> requireAny;

  /// Optional voxel icon shown instead of a written prompt.
  final String? icon;

  factory ExamQuestion.fromJson(Map<String, dynamic> j) => ExamQuestion(
        id: j['id'] as String,
        type: ExamQuestionType.fromId(j['type'] as String?),
        weight: (j['weight'] as num?)?.toDouble() ?? 1.0,
        prompt: j['prompt'] as String?,
        promptEnglish: j['promptEnglish'] as String?,
        audioText: j['audioText'] as String?,
        options: ((j['options'] as List?) ?? []).cast<String>(),
        correctIndex: (j['correctIndex'] as num?)?.toInt(),
        accept: ((j['accept'] as List?) ?? []).cast<String>(),
        requireAny: ((j['requireAny'] as List?) ?? [])
            .map((g) => (g as List).cast<String>())
            .toList(),
        icon: j['icon'] as String?,
        level: j['level'] == null
            ? ProficiencyLevel.a1
            : ProficiencyLevel.fromId(j['level'] as String?),
      );
}

class ExamBank {
  const ExamBank({required this.languageCode, required this.questions});

  final String languageCode;
  final List<ExamQuestion> questions;

  double get totalWeight =>
      questions.fold(0.0, (sum, q) => sum + q.weight);

  /// The bands this bank has items for, lowest first.
  List<ProficiencyLevel> get bands {
    final seen = {for (final q in questions) q.level};
    return [for (final level in ProficiencyLevel.values) if (seen.contains(level)) level];
  }

  factory ExamBank.fromJson(Map<String, dynamic> j) => ExamBank(
        languageCode: j['language'] as String? ?? 'es',
        questions: ((j['questions'] as List?) ?? [])
            .map((e) => ExamQuestion.fromJson((e as Map).cast<String, dynamic>()))
            .toList(),
      );
}
