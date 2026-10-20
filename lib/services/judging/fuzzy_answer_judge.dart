import '../../data/models/dialogue.dart';
import 'answer_judge.dart';
import 'text_normalizer.dart';

/// Local, rule-based judging. No network, no cost, no API key.
///
/// The design goal from the brief is "match meaning/intent, not wording", so
/// scoring is deliberately order-independent and forgiving of extra words:
///
///  1. Normalise + strip filler words from both sides.
///  2. Score each acceptable phrasing with a fuzzy Dice coefficient over token
///     sets — word order is irrelevant, and near-miss words still count.
///  3. Independently check the `requireAny` concept gates. A learner who hits
///     every required concept passes even if the surrounding phrasing is
///     nothing like the scripted variant.
///  4. Look for known slips ("mi llamo") inside answers we already understood.
class FuzzyAnswerJudge implements AnswerJudge {
  const FuzzyAnswerJudge({
    this.acceptThreshold = 0.62,
    this.keywordAssistThreshold = 0.32,
    this.offScriptThreshold = 0.18,
  });

  /// Phrase similarity at or above this is accepted outright.
  final double acceptThreshold;

  /// With all concept gates satisfied, this much similarity is enough. Set low
  /// on purpose: "un cafe con leche por favor gracias" against the scripted
  /// "un cafe con leche" should sail through.
  final double keywordAssistThreshold;

  /// Below this we assume we didn't understand at all.
  final double offScriptThreshold;

  @override
  JudgeResult judge({
    required String transcript,
    required List<ExpectedResponse> options,
  }) {
    final said = TextNormalizer.tokenize(transcript);
    if (said.isEmpty || options.isEmpty) return JudgeResult.empty;

    ExpectedResponse? best;
    var bestScore = 0.0;
    var bestKeywords = <String>[];
    var bestGatesPassed = false;

    for (final option in options) {
      final phraseScore = _bestPhraseScore(said, option.accept);
      final gate = _checkGates(said, option.requireAny);

      // A satisfied concept gate lifts a loosely-worded answer up to the
      // acceptance line; it can never drag a good phrase match down.
      final effective = gate.passed && option.requireAny.isNotEmpty
          ? (phraseScore > acceptThreshold ? phraseScore : acceptThreshold)
          : phraseScore;

      if (effective > bestScore) {
        bestScore = effective;
        best = option;
        bestKeywords = gate.hits;
        bestGatesPassed = gate.passed;
      }
    }

    if (best == null) return JudgeResult.empty;

    final understood = bestScore >= acceptThreshold ||
        (bestGatesPassed &&
            best.requireAny.isNotEmpty &&
            bestScore >= keywordAssistThreshold);

    if (!understood) {
      return JudgeResult(
        score: bestScore,
        outcome: bestScore >= offScriptThreshold
            ? JudgeOutcome.offScript
            : JudgeOutcome.noMatch,
        matchedKeywords: bestKeywords,
      );
    }

    final slip = _findSlip(transcript, best.slips);
    return JudgeResult(
      score: bestScore,
      outcome: slip == null ? JudgeOutcome.accepted : JudgeOutcome.acceptedWithSlip,
      matched: best,
      slip: slip,
      matchedKeywords: bestKeywords,
    );
  }

  @override
  FlexibleFallback? chooseFallback({
    required String transcript,
    required List<FlexibleFallback> fallbacks,
  }) {
    if (fallbacks.isEmpty) return null;
    final said = TextNormalizer.tokenize(transcript);

    // Prefer a fallback that reacts to something the learner actually said.
    for (final fb in fallbacks) {
      if (fb.keywords.isEmpty) continue;
      for (final keyword in fb.keywords) {
        if (_containsPhrase(said, TextNormalizer.tokenize(keyword))) {
          return fb;
        }
      }
    }
    // Otherwise the generic one.
    for (final fb in fallbacks) {
      if (fb.keywords.isEmpty) return fb;
    }
    return fallbacks.first;
  }

  // --- internals -----------------------------------------------------------

  double _bestPhraseScore(List<String> said, List<String> accepted) {
    var best = 0.0;
    for (final phrase in accepted) {
      final want = TextNormalizer.tokenize(phrase);
      if (want.isEmpty) continue;
      final score = _diceCoefficient(said, want);
      if (score > best) best = score;
    }
    return best;
  }

  /// Order-independent overlap. Each expected token may be consumed once, so
  /// repeating a word doesn't inflate the score.
  double _diceCoefficient(List<String> said, List<String> want) {
    final unclaimed = List<String>.from(want);
    var matches = 0;
    for (final token in said) {
      final idx = unclaimed.indexWhere((w) => TextNormalizer.wordsMatch(w, token));
      if (idx >= 0) {
        unclaimed.removeAt(idx);
        matches++;
      }
    }
    return (2 * matches) / (said.length + want.length);
  }

  _GateResult _checkGates(List<String> said, List<List<String>> gates) {
    if (gates.isEmpty) return const _GateResult(passed: false, hits: []);
    final hits = <String>[];
    for (final group in gates) {
      String? hit;
      for (final candidate in group) {
        if (_containsPhrase(said, TextNormalizer.tokenize(candidate))) {
          hit = candidate;
          break;
        }
      }
      if (hit == null) return _GateResult(passed: false, hits: hits);
      hits.add(hit);
    }
    return _GateResult(passed: true, hits: hits);
  }

  /// True if every token of [phrase] appears somewhere in [said]. For a
  /// single-word phrase this is just "was this word said"; for multi-word
  /// phrases it stays order-tolerant, matching the rest of the scoring.
  bool _containsPhrase(List<String> said, List<String> phrase) {
    if (phrase.isEmpty) return false;
    for (final want in phrase) {
      if (!said.any((t) => TextNormalizer.wordsMatch(want, t))) return false;
    }
    return true;
  }

  /// Slips are checked against the raw normalised string, not the filler-
  /// stripped tokens, because a trigger like "mi llamo" relies on adjacency.
  CommonSlip? _findSlip(String transcript, List<CommonSlip> slips) {
    if (slips.isEmpty) return null;
    final normalized = TextNormalizer.normalize(transcript);
    for (final slip in slips) {
      for (final trigger in slip.triggers) {
        if (normalized.contains(TextNormalizer.normalize(trigger))) {
          return slip;
        }
      }
    }
    return null;
  }
}

class _GateResult {
  const _GateResult({required this.passed, required this.hits});

  final bool passed;
  final List<String> hits;
}
