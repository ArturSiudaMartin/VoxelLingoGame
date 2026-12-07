/// Text clean-up shared by the judge and the caption highlighter.
///
/// Speech-to-text output is messy: no punctuation, inconsistent accents,
/// stray filler words, and the odd mis-heard syllable. Everything here exists
/// to strip that noise *without* destroying meaning-bearing differences —
/// notably "mi" vs "me", which the correction system depends on.
class TextNormalizer {
  const TextNormalizer._();

  /// Accents are folded rather than kept: STT is unreliable about them, and
  /// no minimal pair we teach at A1 depends on one. That includes Swedish
  /// å, ä and ö: the Swedish content is written so that no answer hinges on
  /// them (the glossary keys are folded the same way).
  static const Map<String, String> _foldings = {
    'á': 'a',
    'à': 'a',
    'ä': 'a',
    'â': 'a',
    'ã': 'a',
    'å': 'a',
    'é': 'e',
    'è': 'e',
    'ë': 'e',
    'ê': 'e',
    'í': 'i',
    'ì': 'i',
    'ï': 'i',
    'î': 'i',
    'ó': 'o',
    'ò': 'o',
    'ö': 'o',
    'ô': 'o',
    'õ': 'o',
    'ú': 'u',
    'ù': 'u',
    'ü': 'u',
    'û': 'u',
    'ñ': 'n',
    'ç': 'c',
    'ß': 'ss',
  };

  /// Hesitation noise. Includes English fillers because learners code-switch
  /// when they stall, and the STT engine will happily transcribe "um".
  static const Set<String> fillers = {
    // Spanish
    'eh', 'ehh', 'este', 'esto', 'pues', 'bueno', 'o', 'sea', 'mmm', 'mm',
    'vale', 'venga', 'a', 'ver',
    // Swedish (å/ä/ö are folded before this check, so 'asså' is 'assa')
    'oh', 'oeh', 'typ', 'liksom', 'alltsa', 'assa', 'aa',
    // German
    'ah', 'ahm', 'aeh', 'also', 'halt', 'naja', 'tja', 'hm',
    // English
    'um', 'uh', 'erm', 'like', 'so', 'well', 'okay', 'ok', 'hmm',
  };

  /// Lowercase, fold accents, drop punctuation, collapse whitespace.
  static String normalize(String input) {
    final lower = input.toLowerCase().trim();
    final buffer = StringBuffer();
    var lastWasSpace = true;
    for (final rune in lower.runes) {
      final isAsciiWord =
          (rune >= 0x61 && rune <= 0x7A) || (rune >= 0x30 && rune <= 0x39);
      final folded = isAsciiWord ? null : _foldings[String.fromCharCode(rune)];
      if (isAsciiWord) {
        buffer.writeCharCode(rune);
        lastWasSpace = false;
      } else if (folded != null) {
        buffer.write(folded);
        lastWasSpace = false;
      } else if (!lastWasSpace) {
        // Whitespace and punctuation alike become one space, so
        // "hola,que tal" still splits and runs collapse.
        buffer.write(' ');
        lastWasSpace = true;
      }
    }
    return buffer.toString().trim();
  }

  /// Normalised tokens with hesitation noise removed.
  ///
  /// Guard: if a phrase is *entirely* fillers (e.g. the expected answer is the
  /// single word "vale"), we keep the tokens rather than return nothing.
  static List<String> tokenize(String input, {bool dropFillers = true}) {
    final tokens = normalize(
      input,
    ).split(' ').where((t) => t.isNotEmpty).toList();
    if (!dropFillers) return tokens;
    final kept = tokens.where((t) => !fillers.contains(t)).toList();
    return kept.isEmpty ? tokens : kept;
  }

  /// Levenshtein edit distance, used for "did they nearly say this word".
  static int editDistance(String a, String b) {
    if (a == b) return 0;
    if (a.isEmpty) return b.length;
    if (b.isEmpty) return a.length;

    var previous = List<int>.generate(b.length + 1, (i) => i);
    var current = List<int>.filled(b.length + 1, 0);

    for (var i = 0; i < a.length; i++) {
      current[0] = i + 1;
      for (var j = 0; j < b.length; j++) {
        final cost = a.codeUnitAt(i) == b.codeUnitAt(j) ? 0 : 1;
        final deletion = previous[j + 1] + 1;
        final insertion = current[j] + 1;
        final substitution = previous[j] + cost;
        current[j + 1] = deletion < insertion
            ? (deletion < substitution ? deletion : substitution)
            : (insertion < substitution ? insertion : substitution);
      }
      final swap = previous;
      previous = current;
      current = swap;
    }
    return previous[b.length];
  }

  /// 1.0 = identical, 0.0 = nothing in common.
  static double similarity(String a, String b) {
    if (a.isEmpty && b.isEmpty) return 1;
    final longest = a.length > b.length ? a.length : b.length;
    if (longest == 0) return 1;
    return 1 - (editDistance(a, b) / longest);
  }

  /// Whether two words are close enough to count as the same word.
  ///
  /// Short words need to match exactly — at three letters or fewer a single
  /// edit is the difference between "me" and "mi", which is precisely the
  /// mistake we want to notice rather than forgive.
  static bool wordsMatch(String a, String b, {double threshold = 0.75}) {
    if (a == b) return true;
    final shortest = a.length < b.length ? a.length : b.length;
    if (shortest <= 3) return false;
    if (shortest <= 5) return editDistance(a, b) <= 1;
    return similarity(a, b) >= threshold;
  }
}
