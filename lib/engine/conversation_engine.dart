import 'package:flutter/foundation.dart';

import '../data/models/dialogue.dart';
import '../data/models/user_profile.dart';
import '../data/models/world.dart';
import '../services/judging/answer_judge.dart';
import '../services/judging/text_normalizer.dart';
import '../services/speech/speech_provider.dart';

enum EnginePhase {
  idle,
  avatarSpeaking,

  /// Avatar has finished; waiting for the learner to open the mic.
  awaitingUser,
  listening,

  /// Judging just happened; brief beat before the avatar replies.
  thinking,
  finished,
}

/// One line in the on-screen conversation log.
class TranscriptEntry {
  const TranscriptEntry({
    required this.speakerName,
    required this.text,
    required this.isUser,
    this.english,
    this.cues = const [],
    this.highlightWord,
    this.isCorrection = false,
  });

  final String speakerName;
  final String text;
  final bool isUser;
  final String? english;
  final List<TeachingCue> cues;

  /// Word to glow. On a learner line this is the word they got wrong; the
  /// avatar's reply glows the same word in its correct form, which is the
  /// whole visual-link mechanic.
  final String? highlightWord;

  /// True for the avatar line that models a fix.
  final bool isCorrection;
}

/// Drives one scripted conversation: speak, listen, judge, branch.
///
/// Deliberately owns no widgets and no navigation — the screen watches
/// [phase] and [transcript] and draws whatever it likes.
class ConversationEngine extends ChangeNotifier {
  ConversationEngine({
    required this.conversation,
    required this.world,
    required this.level,
    required this.settings,
    required this.languageTag,
    required this.tts,
    required this.stt,
    required this.judge,
  });

  final Conversation conversation;
  final WorldDef world;
  final ProficiencyLevel level;
  final AppSettings settings;
  final String languageTag;

  final TextToSpeechProvider tts;
  final SpeechToTextProvider stt;
  final AnswerJudge judge;

  /// After this many unusable answers on one node we move the learner along
  /// rather than let them get stuck repeating themselves.
  static const int _maxStuckAttempts = 3;

  final List<TranscriptEntry> transcript = [];
  final List<double> _turnScores = [];
  final Set<String> _awardedCosmetics = {};

  EnginePhase _phase = EnginePhase.idle;
  DialogueNode? _node;
  String _partialTranscript = '';
  int _attemptsOnNode = 0;
  bool _disposed = false;
  bool _micAvailable = true;
  bool _spokeBefore = false;
  int _hintsUsed = 0;
  final Set<String> _answeredNodes = {};

  EnginePhase get phase => _phase;

  DialogueNode? get currentNode => _node;

  /// Live partial recognition, shown as the learner speaks.
  String get partialTranscript => _partialTranscript;

  bool get micAvailable => _micAvailable;

  bool get isFinished => _phase == EnginePhase.finished;

  int get turnsTaken => _turnScores.length;

  /// Mean match quality across scored turns, 0..1. Drives the star rating.
  double get accuracy {
    if (_turnScores.isEmpty) return 1;
    final sum = _turnScores.fold(0.0, (a, b) => a + b);
    return (sum / _turnScores.length).clamp(0.0, 1.0);
  }

  /// Cosmetic handed out by this conversation, if any.
  String? get awardedCosmeticId =>
      _awardedCosmetics.isEmpty ? null : _awardedCosmetics.first;

  NpcDef? speakerFor(String speakerId) => world.npc(speakerId);

  String speakerName(String speakerId) =>
      world.npc(speakerId)?.name ?? speakerId;

  /// The NPC doing most of the talking — used for the big avatar on screen.
  NpcDef? get primarySpeaker {
    final speakerId = conversation.start.line.speakerId;
    return world.npc(speakerId);
  }

  // --- lifecycle -----------------------------------------------------------

  Future<void> start() async {
    _micAvailable = await stt.init();
    await _enterNode(conversation.startNodeId);
  }

  Future<void> _enterNode(String nodeId) async {
    final node = conversation.node(nodeId);
    if (node == null) {
      // A bad id in content shouldn't hang the learner mid-conversation.
      debugPrint('ConversationEngine: unknown node "$nodeId" — ending.');
      _finish();
      return;
    }

    _node = node;
    _attemptsOnNode = 0;

    final cosmetic = node.awardsCosmeticId;
    if (cosmetic != null) _awardedCosmetics.add(cosmetic);

    await _speakLine(node.line, isCorrection: false);
    if (_disposed) return;

    if (node.isEnd) {
      _finish();
      return;
    }

    final next = node.autoAdvanceTo;
    if (next != null) {
      await _enterNode(next);
      return;
    }

    if (!node.waitsForUser) {
      _finish();
      return;
    }

    _setPhase(EnginePhase.awaitingUser);
    if (settings.autoListen && _micAvailable) {
      await beginListening();
    }
  }

  Future<void> _speakLine(AvatarLine line, {required bool isCorrection}) async {
    final text = line.textFor(level);
    if (text.isEmpty) return;

    transcript.add(
      TranscriptEntry(
        speakerName: speakerName(line.speakerId),
        text: text,
        isUser: false,
        english: line.english,
        cues: line.cues,
        highlightWord: line.emphasize ?? _cueWord(line),
        isCorrection: isCorrection,
      ),
    );
    _setPhase(EnginePhase.avatarSpeaking);

    // A short breath between consecutive lines, like a person collecting
    // their next thought. Back-to-back utterances are a big part of why
    // synthetic speech sounds machine-made.
    if (_spokeBefore) {
      await Future<void>.delayed(const Duration(milliseconds: 260));
      if (_disposed) return;
    }
    _spokeBefore = true;
    await _say(line.speakerId, text, emphasize: line.emphasize);
  }

  Future<void> _say(String speakerId, String text, {String? emphasize}) {
    return tts.speak(
      SpeechRequest(
        text: text,
        languageTag: languageTag,
        voice: world.npc(speakerId)?.voice ?? const VoiceProfile(),
        characterId: speakerId,
        emphasize: emphasize,
        rateScale: settings.speechPace,
      ),
    );
  }

  // --- help for the learner ------------------------------------------------

  /// Something the learner could say right now — the first phrasing of the
  /// first expected answer. Null when nothing is being asked.
  String? get suggestion {
    final node = _node;
    if (node == null || !node.waitsForUser) return null;
    for (final option in node.expected) {
      if (option.accept.isEmpty) continue;
      // The fullest phrasing that's still short: "yo me llamo" teaches more
      // than "soy", but a ten-word variant is a lot to repeat back.
      String? best;
      var bestWords = 0;
      for (final phrase in option.accept) {
        final words = phrase.trim().split(RegExp(r'\s+')).length;
        if (words > bestWords && words <= 6) {
          best = phrase;
          bestWords = words;
        }
      }
      return best ?? option.accept.first;
    }
    return null;
  }

  /// The learner opened the suggestion card.
  void noteHintShown() => _hintsUsed++;

  /// Reads [suggestion] aloud in a neutral coach voice, so the learner can
  /// hear how it's said before trying. The mic stays shut meanwhile.
  Future<void> speakSuggestion() async {
    final hint = suggestion;
    if (hint == null) return;
    if (_phase != EnginePhase.awaitingUser && _phase != EnginePhase.listening) return;
    if (_phase == EnginePhase.listening) await stt.cancel();
    _setPhase(EnginePhase.avatarSpeaking);
    await tts.speak(
      SpeechRequest(
        text: hint,
        languageTag: languageTag,
        characterId: 'coach',
        rateScale: settings.speechPace * 0.95,
      ),
    );
    if (_disposed) return;
    _setPhase(EnginePhase.awaitingUser);
  }

  /// How many times the learner asked for a suggestion. Shown on the result
  /// card — not a penalty, just honest.
  int get hintsUsed => _hintsUsed;

  /// Answers the learner gives on the main route through this conversation,
  /// for the progress dots. Walks the authored happy path once.
  late final int plannedTurns = _countPlannedTurns();

  /// Answers given so far that moved the conversation on.
  int get turnsAnswered => _answeredNodes.length;

  int _countPlannedTurns() {
    final seen = <String>{};
    var id = conversation.startNodeId;
    var turns = 0;
    while (seen.add(id)) {
      final node = conversation.node(id);
      if (node == null || node.isEnd) break;
      if (node.autoAdvanceTo != null) {
        id = node.autoAdvanceTo!;
        continue;
      }
      if (!node.waitsForUser) break;
      turns++;
      id = node.expected.first.nextNodeId;
    }
    return turns == 0 ? 1 : turns;
  }

  String? _cueWord(AvatarLine line) {
    for (final cue in line.cues) {
      if (cue.type == CueType.highlight && cue.word != null) return cue.word;
    }
    return null;
  }

  // --- listening -----------------------------------------------------------

  Future<void> beginListening() async {
    if (_phase != EnginePhase.awaitingUser) return;
    if (!_micAvailable) return;

    _partialTranscript = '';
    _setPhase(EnginePhase.listening);

    await stt.listen(
      languageTag: languageTag,
      onResult: (result) {
        if (_disposed) return;
        _partialTranscript = result.transcript;
        if (result.isFinal) {
          submitUtterance(result.transcript);
        } else {
          notifyListeners();
        }
      },
    );
  }

  Future<void> stopListening() async {
    await stt.stop();
    if (_phase == EnginePhase.listening) {
      // Nothing final came back — treat whatever we have as the answer.
      final said = _partialTranscript;
      if (said.trim().isEmpty) {
        _setPhase(EnginePhase.awaitingUser);
      } else {
        await submitUtterance(said);
      }
    }
  }

  /// Entry point for a finished utterance. Also used by the type-instead-of-
  /// speak fallback, which keeps the app usable on a device with no working
  /// recogniser (and makes the whole flow testable without a microphone).
  Future<void> submitUtterance(String said) async {
    final node = _node;
    if (node == null || _phase == EnginePhase.finished) return;
    if (_phase == EnginePhase.thinking || _phase == EnginePhase.avatarSpeaking) {
      return;
    }

    await stt.stop();
    _partialTranscript = '';
    _setPhase(EnginePhase.thinking);

    final result = judge.judge(transcript: said, options: node.expected);
    _attemptsOnNode++;

    transcript.add(
      TranscriptEntry(
        speakerName: 'You',
        text: said,
        isUser: true,
        // Glow the learner's mistaken word so the avatar's corrected version
        // reads as a direct answer to it.
        highlightWord: result.slip == null ? null : slipWordIn(said, result.slip!),
      ),
    );
    notifyListeners();

    if (result.outcome == JudgeOutcome.accepted ||
        result.outcome == JudgeOutcome.acceptedWithSlip) {
      _answeredNodes.add(node.id);
    }

    switch (result.outcome) {
      case JudgeOutcome.accepted:
        _turnScores.add(result.score);
        await _enterNode(result.matched!.nextNodeId);

      case JudgeOutcome.acceptedWithSlip:
        // Understood, so it counts as a pass — but capped, because the star
        // rating should still reflect that something needed fixing.
        _turnScores.add(result.score.clamp(0.0, 0.85));
        await _enterNode(result.slip!.correctedNodeId);

      case JudgeOutcome.offScript:
      case JudgeOutcome.noMatch:
        _turnScores.add(result.score);
        await _handleOffScript(said, node);
    }
  }

  /// The word the learner actually got wrong, as they said it.
  ///
  /// A slip names the *correct* word ("me"), which the reply glows. The
  /// learner's own line should glow what they said instead ("mi"), or the
  /// highlight points at a word that isn't there. That's the trigger word
  /// closest in spelling to the target without being it; when nothing
  /// fits, the target itself.
  @visibleForTesting
  static String slipWordIn(String said, CommonSlip slip) {
    final target = TextNormalizer.normalize(slip.targetWord);
    final spoken = TextNormalizer.tokenize(said, dropFillers: false).toSet();
    String? best;
    var bestDistance = 1 << 30;
    for (final trigger in slip.triggers) {
      for (final token in TextNormalizer.tokenize(trigger, dropFillers: false)) {
        if (token == target || !spoken.contains(token)) continue;
        final d = TextNormalizer.editDistance(token, target);
        if (d < bestDistance) {
          bestDistance = d;
          best = token;
        }
      }
    }
    return best ?? slip.targetWord;
  }

  /// Gentle tolerance rather than hard redirection: acknowledge what they
  /// said, then return to the thread.
  Future<void> _handleOffScript(String said, DialogueNode node) async {
    final fallback = judge.chooseFallback(
      transcript: said,
      fallbacks: conversation.fallbacks,
    );

    if (fallback != null) {
      await _speakLine(fallback.line, isCorrection: false);
      if (_disposed) return;

      final returnTo = fallback.returnToNodeId;
      if (returnTo != null) {
        await _enterNode(returnTo);
        return;
      }
    }

    // Stuck for too long: take the intended branch anyway so the learner sees
    // the rest of the conversation instead of a dead end.
    if (_attemptsOnNode >= _maxStuckAttempts && node.expected.isNotEmpty) {
      await _enterNode(node.expected.first.nextNodeId);
      return;
    }

    // Otherwise re-ask, without repeating the whole line as a new transcript
    // entry — just re-open the mic.
    _setPhase(EnginePhase.awaitingUser);
    if (settings.autoListen && _micAvailable) {
      await beginListening();
    }
  }

  /// Lets the learner hear the current line again.
  Future<void> replayCurrentLine() async {
    final node = _node;
    if (node == null) return;
    if (_phase == EnginePhase.avatarSpeaking) return;

    final wasListening = _phase == EnginePhase.listening;
    if (wasListening) await stt.cancel();

    _setPhase(EnginePhase.avatarSpeaking);
    await _say(node.line.speakerId, node.line.textFor(level), emphasize: node.line.emphasize);
    if (_disposed) return;
    _setPhase(EnginePhase.awaitingUser);
  }

  void _finish() {
    _setPhase(EnginePhase.finished);
  }

  void _setPhase(EnginePhase phase) {
    if (_disposed) return;
    _phase = phase;
    notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    tts.stop();
    stt.cancel();
    super.dispose();
  }
}
