import '../../data/models/dialogue.dart';

/// What the judge decided about one spoken turn.
class JudgeResult {
  const JudgeResult({
    required this.score,
    required this.outcome,
    this.matched,
    this.slip,
    this.matchedKeywords = const [],
  });

  /// 0..1 confidence that the learner said the intended thing.
  final double score;

  final JudgeOutcome outcome;

  /// Which expected response won, if any.
  final ExpectedResponse? matched;

  /// A recognised mistake inside an otherwise-understood answer. When set, the
  /// engine routes to a reply that models the correct form.
  final CommonSlip? slip;

  final List<String> matchedKeywords;

  bool get accepted => outcome == JudgeOutcome.accepted;

  static const empty = JudgeResult(score: 0, outcome: JudgeOutcome.noMatch);
}

enum JudgeOutcome {
  /// Understood — move on.
  accepted,

  /// Understood, but contains a slip worth modelling back.
  acceptedWithSlip,

  /// Roughly on topic but not close enough; the engine offers a flexible reply.
  offScript,

  /// Nothing usable (silence, gibberish, wrong language).
  noMatch,
}

/// Contract for grading a spoken turn.
///
/// EXTENSION POINT — this is the seam the brief asks for. Swapping in a
/// smarter judge later means writing one more implementation of this interface
/// and changing the single construction site in `service_locator.dart`.
/// Nothing else in the app talks to a judge directly.
/// See `llm_answer_judge.dart` for the sketch of that upgrade path.
abstract class AnswerJudge {
  JudgeResult judge({
    required String transcript,
    required List<ExpectedResponse> options,
  });

  /// Picks an off-script reply when nothing matched. Kept on the judge because
  /// choosing it is the same "what did they mean" problem.
  FlexibleFallback? chooseFallback({
    required String transcript,
    required List<FlexibleFallback> fallbacks,
  });
}
