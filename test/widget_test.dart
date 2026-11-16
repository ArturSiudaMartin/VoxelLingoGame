import 'package:flutter_test/flutter_test.dart';

import 'package:voxel_lingo/app.dart';
import 'package:voxel_lingo/data/content_repository.dart';
import 'package:voxel_lingo/data/progress_repository.dart';
import 'package:voxel_lingo/data/store/memory_store.dart';
import 'package:voxel_lingo/services/auth/local_auth_service.dart';
import 'package:voxel_lingo/services/judging/fuzzy_answer_judge.dart';
import 'package:voxel_lingo/services/service_locator.dart';
import 'package:voxel_lingo/services/speech/speech_provider.dart';

/// Silent stand-ins for the device speech plugins, which have no test
/// implementation.
class _FakeTts implements TextToSpeechProvider {
  @override
  Future<void> init() async {}

  @override
  Future<void> speak(SpeechRequest request) async {}

  @override
  Future<void> stop() async {}

  @override
  Future<void> dispose() async {}

  @override
  bool get isSpeaking => false;
}

class _FakeStt implements SpeechToTextProvider {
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

void main() {
  testWidgets('a fresh install lands on the sign-in screen', (tester) async {
    final store = MemoryStore();
    final services = Services.withParts(
      auth: LocalAuthService(store),
      content: ContentRepository(),
      progress: KeyValueProgressRepository(store),
      tts: _FakeTts(),
      stt: _FakeStt(),
      judge: const FuzzyAnswerJudge(),
    );

    await tester.pumpWidget(VoxelLingoApp(services: services));

    // Backgrounds animate forever, so pumpAndSettle would never return.
    await tester.pump(const Duration(milliseconds: 500));

    expect(find.text('Voxel Lingo'), findsOneWidget);
    // The mode tab and the button.
    expect(find.text('Sign in'), findsNWidgets(2));
    expect(find.text('Create account'), findsOneWidget);
  });
}
