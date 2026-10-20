import 'user_profile.dart';

/// Kinds of on-screen teaching cue. The brief is explicit that corrections are
/// shown, never explained in words — so every cue here is visual.
enum CueType {
  /// A name badge pops up over the speaker's head (used for introductions).
  nameBadge,

  /// The target word glows/underlines inside the caption, in both the
  /// learner's line and the avatar's corrected line, so the link is obvious.
  highlight,

  /// A small voxel icon for a concrete noun (coffee, ticket, paella...).
  icon;

  static CueType fromId(String? id) =>
      values.firstWhere((c) => c.name == id, orElse: () => CueType.highlight);
}

class TeachingCue {
  const TeachingCue({
    required this.type,
    this.word,
    this.icon,
    this.badgeText,
  });

  final CueType type;

  /// The exact word inside the line that should glow. Matched case- and
  /// accent-insensitively at render time.
  final String? word;

  /// Icon id for [CueType.icon].
  final String? icon;

  /// Text for [CueType.nameBadge]; defaults to the speaker's name.
  final String? badgeText;

  factory TeachingCue.fromJson(Map<String, dynamic> j) => TeachingCue(
        type: CueType.fromId(j['type'] as String?),
        word: j['word'] as String?,
        icon: j['icon'] as String?,
        badgeText: j['badgeText'] as String?,
      );
}

/// One spoken avatar line, with a phrasing variant per level.
class AvatarLine {
  const AvatarLine({
    required this.speakerId,
    required this.simple,
    required this.standard,
    this.english,
    this.cues = const [],
    this.emphasize,
  });

  final String speakerId;

  /// Slower / shorter phrasing for beginner and A1 learners.
  final String simple;

  /// Normal phrasing for A2 and above.
  final String standard;

  /// Optional English gloss, shown only if the learner enabled clues.
  final String? english;

  final List<TeachingCue> cues;

  /// Word given extra stress by the TTS layer — this is how a correction is
  /// delivered audibly without ever saying "you were wrong".
  final String? emphasize;

  String textFor(ProficiencyLevel level) =>
      level.isBeginnerPaced ? simple : standard;

  factory AvatarLine.fromJson(Map<String, dynamic> j) {
    final standard = j['standard'] as String? ?? j['text'] as String? ?? '';
    return AvatarLine(
      speakerId: j['speaker'] as String? ?? 'npc',
      simple: j['simple'] as String? ?? standard,
      standard: standard,
      english: j['english'] as String?,
      cues: ((j['cues'] as List?) ?? [])
          .map((e) => TeachingCue.fromJson((e as Map).cast<String, dynamic>()))
          .toList(),
      emphasize: j['emphasize'] as String?,
    );
  }
}

/// A specific mistake we expect learners to make, e.g. "yo mi llamo" instead
/// of "yo me llamo". When detected we still treat the answer as understood,
/// but route to a node whose reply models the correct form.
class CommonSlip {
  const CommonSlip({
    required this.id,
    required this.triggers,
    required this.correctedNodeId,
    required this.targetWord,
  });

  final String id;

  /// Normalised substrings that reveal the slip.
  final List<String> triggers;

  /// Node whose avatar line demonstrates the fix by repetition.
  final String correctedNodeId;

  /// The word to glow in both the learner's caption and the reply.
  final String targetWord;

  factory CommonSlip.fromJson(Map<String, dynamic> j) => CommonSlip(
        id: j['id'] as String? ?? 'slip',
        triggers: ((j['triggers'] as List?) ?? []).cast<String>(),
        correctedNodeId: j['correctedNodeId'] as String,
        targetWord: j['targetWord'] as String? ?? '',
      );
}

/// One acceptable thing the learner could say at this point in the tree.
class ExpectedResponse {
  const ExpectedResponse({
    required this.id,
    required this.accept,
    required this.nextNodeId,
    this.requireAny = const [],
    this.slips = const [],
    this.teaches,
  });

  final String id;

  /// Full acceptable phrasings. Fuzzy-matched, so near-misses still pass.
  final List<String> accept;

  /// Concept gate: each inner list is a group of synonyms, and the learner
  /// must hit at least one word from every group. This is what lets word
  /// order and filler words vary freely while still checking meaning.
  final List<List<String>> requireAny;

  final String nextNodeId;
  final List<CommonSlip> slips;

  /// Grammar/vocab point this turn is drilling — surfaced to the cue system.
  final String? teaches;

  factory ExpectedResponse.fromJson(Map<String, dynamic> j) => ExpectedResponse(
        id: j['id'] as String? ?? 'r',
        accept: ((j['accept'] as List?) ?? []).cast<String>(),
        requireAny: ((j['requireAny'] as List?) ?? [])
            .map((g) => (g as List).cast<String>())
            .toList(),
        nextNodeId: j['next'] as String,
        slips: ((j['slips'] as List?) ?? [])
            .map((e) => CommonSlip.fromJson((e as Map).cast<String, dynamic>()))
            .toList(),
        teaches: j['teaches'] as String?,
      );
}

/// A "the learner went somewhere reasonable but off-script" reply. The brief
/// asks for gentle tolerance rather than hard redirection, so each station
/// carries a handful of these and we pick one before nudging back on path.
class FlexibleFallback {
  const FlexibleFallback({
    required this.id,
    required this.line,
    this.keywords = const [],
    this.returnToNodeId,
  });

  final String id;
  final AvatarLine line;

  /// If non-empty, this fallback only fires when the learner mentions one of
  /// these. Empty means it's a generic catch-all.
  final List<String> keywords;

  /// Where to resume. Null = re-ask the current node.
  final String? returnToNodeId;

  factory FlexibleFallback.fromJson(Map<String, dynamic> j) => FlexibleFallback(
        id: j['id'] as String? ?? 'fb',
        line: AvatarLine.fromJson((j['line'] as Map).cast<String, dynamic>()),
        keywords: ((j['keywords'] as List?) ?? []).cast<String>(),
        returnToNodeId: j['returnTo'] as String?,
      );
}

class DialogueNode {
  const DialogueNode({
    required this.id,
    required this.line,
    this.expected = const [],
    this.isEnd = false,
    this.autoAdvanceTo,
    this.awardsCosmeticId,
  });

  final String id;
  final AvatarLine line;

  /// Empty on nodes that don't ask anything (e.g. a correction beat).
  final List<ExpectedResponse> expected;

  final bool isEnd;

  /// For nodes that just say something and move on without a user turn.
  final String? autoAdvanceTo;

  /// Lets a single conversation hand out an item (e.g. the name badge from
  /// the very first chat).
  final String? awardsCosmeticId;

  bool get waitsForUser => expected.isNotEmpty && !isEnd;

  factory DialogueNode.fromJson(Map<String, dynamic> j) => DialogueNode(
        id: j['id'] as String,
        line: AvatarLine.fromJson((j['line'] as Map).cast<String, dynamic>()),
        expected: ((j['expected'] as List?) ?? [])
            .map((e) => ExpectedResponse.fromJson((e as Map).cast<String, dynamic>()))
            .toList(),
        isEnd: j['end'] as bool? ?? false,
        autoAdvanceTo: j['autoAdvanceTo'] as String?,
        awardsCosmeticId: j['awardsCosmeticId'] as String?,
      );
}

/// One station's scripted conversation.
class Conversation {
  const Conversation({
    required this.id,
    required this.title,
    required this.languageCode,
    required this.startNodeId,
    required this.nodes,
    this.fallbacks = const [],
    this.level = ProficiencyLevel.a1,
  });

  final String id;
  final String title;
  final String languageCode;
  final String startNodeId;
  final Map<String, DialogueNode> nodes;
  final List<FlexibleFallback> fallbacks;

  /// The CEFR band this conversation is pitched at. Together these say how
  /// far the course goes, which is the ceiling the placement exam places
  /// against — there's no point grading someone C1 into a course that stops
  /// at B1.
  final ProficiencyLevel level;

  DialogueNode? node(String id) => nodes[id];

  DialogueNode get start => nodes[startNodeId]!;

  factory Conversation.fromJson(Map<String, dynamic> j) {
    final nodeList = ((j['nodes'] as List?) ?? [])
        .map((e) => DialogueNode.fromJson((e as Map).cast<String, dynamic>()));
    return Conversation(
      id: j['id'] as String,
      title: j['title'] as String? ?? '',
      languageCode: j['language'] as String? ?? 'es',
      startNodeId: j['start'] as String,
      nodes: {for (final n in nodeList) n.id: n},
      fallbacks: ((j['fallbacks'] as List?) ?? [])
          .map((e) => FlexibleFallback.fromJson((e as Map).cast<String, dynamic>()))
          .toList(),
      level: j['level'] == null
          ? ProficiencyLevel.a1
          : ProficiencyLevel.fromId(j['level'] as String?),
    );
  }
}
