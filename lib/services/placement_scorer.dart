import '../data/models/exam.dart';
import '../data/models/user_profile.dart';
import 'judging/answer_judge.dart';

/// One answered placement item and how much of it the learner got.
class PlacementAnswer {
  const PlacementAnswer({required this.question, required this.credit});

  final ExamQuestion question;

  /// 0..1. Multiple choice is all or nothing; spoken items get partial
  /// credit from the judge, see [PlacementScorer.creditFor].
  final double credit;
}

/// What the placement exam decided.
class PlacementOutcome {
  const PlacementOutcome({
    required this.level,
    required this.score,
    required this.bands,
    required this.courseCeiling,
    required this.passMark,
  });

  /// Where the learner starts.
  final ProficiencyLevel level;

  /// Weighted fraction correct across the whole bank, 0..1.
  final double score;

  /// Weighted fraction correct per band the bank tests, lowest band first.
  final Map<ProficiencyLevel, double> bands;

  /// The highest band the course has content for.
  final ProficiencyLevel courseCeiling;

  final double passMark;

  bool passed(ProficiencyLevel band) => (bands[band] ?? 0) >= passMark;
}

/// Turns answers into a starting level by scoring each CEFR band of the
/// course separately.
///
/// The bank's items are tagged with the band they test, matching the
/// `level` on the course's conversations. A band is passed when the learner
/// gets [passMark] of its weight; the starting level is the highest band
/// passed with every band below it also passed — you can't place into A2
/// by fluking the one B1 item. The result is capped at the course's own
/// ceiling, since a level the content can't serve is meaningless here; the
/// one exception is a near-perfect run ([aceMark]), which is allowed one
/// band above the ceiling so a fluent speaker is at least paced like one.
///
/// Unanswered items (the learner finished early) simply score nothing.
class PlacementScorer {
  const PlacementScorer({this.passMark = 0.6, this.aceMark = 0.92});

  /// Fraction of a band's weight needed to pass it.
  final double passMark;

  /// Overall fraction that counts as acing the bank.
  final double aceMark;

  PlacementOutcome score({
    required ExamBank bank,
    required List<PlacementAnswer> answers,
    required ProficiencyLevel courseCeiling,
  }) {
    final total = <ProficiencyLevel, double>{};
    final earned = <ProficiencyLevel, double>{};
    for (final question in bank.questions) {
      total[question.level] = (total[question.level] ?? 0) + question.weight;
    }
    for (final answer in answers) {
      final band = answer.question.level;
      earned[band] = (earned[band] ?? 0) +
          answer.question.weight * answer.credit.clamp(0.0, 1.0);
    }

    final tested = bank.bands;
    final bands = <ProficiencyLevel, double>{
      for (final band in tested)
        band: total[band]! == 0 ? 0 : (earned[band] ?? 0) / total[band]!,
    };
    final overall = bank.totalWeight == 0
        ? 0.0
        : earned.values.fold(0.0, (a, b) => a + b) / bank.totalWeight;

    // Climb while each band is passed. The exam never places below A1 —
    // "beginner" is for someone who chose not to take it at all.
    var level = ProficiencyLevel.a1;
    var allPassed = tested.isNotEmpty;
    for (final band in tested) {
      if (bands[band]! >= passMark) {
        if (band.index > level.index) level = band;
      } else {
        allPassed = false;
        break;
      }
    }

    final aced = allPassed && overall >= aceMark;
    if (aced && tested.isNotEmpty && level == tested.last) {
      level = _above(level);
    }
    final cap = aced ? _above(courseCeiling) : courseCeiling;
    if (level.index > cap.index) level = cap;
    if (level == ProficiencyLevel.beginner) level = ProficiencyLevel.a1;

    return PlacementOutcome(
      level: level,
      score: overall.clamp(0.0, 1.0),
      bands: bands,
      courseCeiling: courseCeiling,
      passMark: passMark,
    );
  }

  /// Credit for a spoken item from the judge's verdict. The judge's
  /// similarity score is not reused as a grade — extra words like your own
  /// name lower it without making the answer any less right — so credit
  /// follows the outcome: understood is full marks, understood with a known
  /// slip is most of them, on-topic-but-wrong is a little, nothing is
  /// nothing.
  static double creditFor(JudgeResult result) => switch (result.outcome) {
        JudgeOutcome.accepted => 1.0,
        JudgeOutcome.acceptedWithSlip => 0.6,
        JudgeOutcome.offScript => 0.25,
        JudgeOutcome.noMatch => 0.0,
      };

  static ProficiencyLevel _above(ProficiencyLevel level) {
    final next = level.index + 1;
    return next < ProficiencyLevel.values.length
        ? ProficiencyLevel.values[next]
        : level;
  }
}
