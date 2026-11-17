import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart' hide EnginePhase;
import 'package:voxel_lingo/data/models/dialogue.dart';
import 'package:voxel_lingo/data/models/user_profile.dart';
import 'package:voxel_lingo/data/models/world.dart';
import 'package:voxel_lingo/engine/conversation_engine.dart';
import 'package:voxel_lingo/services/judging/fuzzy_answer_judge.dart';
import 'package:voxel_lingo/services/speech/speech_provider.dart';

class _RecordingTts implements TextToSpeechProvider {
  final List<SpeechRequest> said = [];

  @override
  Future<void> init() async {}

  @override
  Future<void> speak(SpeechRequest request) async => said.add(request);

  @override
  Future<void> stop() async {}

  @override
  Future<void> dispose() async {}

  @override
  bool get isSpeaking => false;
}

class _NoMic implements SpeechToTextProvider {
  @override
  Future<bool> init() async => false;

  @override
  bool get isAvailable => false;

  @override
  bool get isListening => false;

  @override
  Future<void> listen({
    required String languageTag,
    required void Function(SttResult) onResult,
    Duration? pauseFor,
    Duration? listenFor,
  }) async {}

  @override
  Future<void> stop() async {}

  @override
  Future<void> cancel() async {}

  @override
  Future<void> dispose() async {}
}

/// The intro conversation, run end to end through the real engine and judge.
void main() {
  Map<String, dynamic> read(String path) =>
      (jsonDecode(File('assets/content/es/$path').readAsStringSync()) as Map).cast<String, dynamic>();
  final world = WorldDef.fromJson(read('world.json'));
  final intro = Conversation.fromJson(read('conversations/intro_basics.json'));

  ConversationEngine engine(_RecordingTts tts, {double pace = 0.9}) => ConversationEngine(
        conversation: intro,
        world: world,
        level: ProficiencyLevel.beginner,
        settings: AppSettings(speechPace: pace, autoListen: false),
        languageTag: 'es-ES',
        tts: tts,
        stt: _NoMic(),
        judge: const FuzzyAnswerJudge(),
      );

  test('speaks to the learner and waits for an answer', () async {
    final tts = _RecordingTts();
    final e = engine(tts);
    await e.start();
    expect(tts.said, isNotEmpty);
    expect(e.phase, EnginePhase.awaitingUser);
    expect(e.micAvailable, isFalse);
  });

  test('every line carries who said it and the learner\'s pace', () async {
    final tts = _RecordingTts();
    final e = engine(tts, pace: 1.05);
    await e.start();
    for (final request in tts.said) {
      expect(request.characterId, isNot('narrator'));
      expect(request.rateScale, 1.05);
      expect(request.languageTag, 'es-ES');
    }
  });

  test('a full, correct run finishes with good accuracy', () async {
    final e = engine(_RecordingTts());
    await e.start();
    await e.submitUtterance('me llamo Ana');
    await e.submitUtterance('tengo veinte años');
    await e.submitUtterance('adiós');
    expect(e.isFinished, isTrue);
    expect(e.accuracy, greaterThan(0.6));
    expect(e.turnsAnswered, e.plannedTurns);
  });

  test('a slip is understood and modelled back, never failed', () async {
    final tts = _RecordingTts();
    final e = engine(tts);
    await e.start();
    await e.submitUtterance('yo mi llamo Ana');
    final mine = e.transcript.lastWhere((t) => t.isUser);
    expect(mine.text, 'yo mi llamo Ana');
    expect(e.transcript.any((t) => t.isCorrection || !t.isUser), isTrue);
    expect(e.phase, isNot(EnginePhase.finished));
  });

  test('suggestions are full but short phrases', () async {
    final e = engine(_RecordingTts());
    await e.start();
    final hint = e.suggestion!;
    expect(hint.split(' ').length, inInclusiveRange(2, 6));
  });

  test('hints are counted and can be heard', () async {
    final tts = _RecordingTts();
    final e = engine(tts);
    await e.start();
    final before = tts.said.length;
    e.noteHintShown();
    await e.speakSuggestion();
    expect(e.hintsUsed, 1);
    expect(tts.said.length, before + 1);
    expect(tts.said.last.characterId, 'coach');
    expect(e.phase, EnginePhase.awaitingUser);
  });

  test('getting stuck moves the conversation on instead of trapping you', () async {
    final e = engine(_RecordingTts());
    await e.start();
    final node = e.currentNode!.id;
    for (var i = 0; i < 4; i++) {
      await e.submitUtterance('xyz qwerty');
    }
    expect(e.currentNode!.id, isNot(node));
  });

  test('empty and absurdly long answers are handled', () async {
    final e = engine(_RecordingTts());
    await e.start();
    await e.submitUtterance('');
    await e.submitUtterance('blah ' * 5000);
    expect(e.phase, isNot(EnginePhase.thinking));
  });

  test('a slip glows the word the learner said, not the correct one', () async {
    const slip = CommonSlip(
      id: 's',
      triggers: ['mi llamo', 'yo mi llamo'],
      correctedNodeId: 'x',
      targetWord: 'me',
    );
    expect(ConversationEngine.slipWordIn('Yo mi llamo Ana', slip), 'mi');
    // Nothing recognisable: fall back to the target rather than nothing.
    expect(ConversationEngine.slipWordIn('hola', slip), 'me');

    final e = engine(_RecordingTts());
    await e.start();
    await e.submitUtterance('yo mi llamo Ana');
    final mine = e.transcript.firstWhere((t) => t.isUser);
    expect(mine.highlightWord, 'mi');
  });

  test('plans the right number of turns for the progress bar', () {
    expect(engine(_RecordingTts()).plannedTurns, 3);
  });
}
