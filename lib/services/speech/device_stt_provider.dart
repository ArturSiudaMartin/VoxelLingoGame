import 'package:speech_to_text/speech_recognition_result.dart';
import 'package:speech_to_text/speech_to_text.dart' as stt;

import 'speech_provider.dart';

/// On-device speech recognition (the platform recogniser). Free, and on
/// Android it can run offline once the language pack is downloaded.
///
/// Same reasoning as the TTS provider: this is the zero-cost default, with the
/// Google Cloud implementation available behind the same interface.
class DeviceSttProvider implements SpeechToTextProvider {
  DeviceSttProvider();

  final stt.SpeechToText _speech = stt.SpeechToText();
  bool _available = false;
  bool _initialised = false;
  String? _lastError;

  String? get lastError => _lastError;

  @override
  bool get isAvailable => _available;

  @override
  bool get isListening => _speech.isListening;

  @override
  Future<bool> init() async {
    if (_initialised) return _available;
    _initialised = true;
    try {
      _available = await _speech.initialize(
        onError: (e) => _lastError = e.errorMsg,
        onStatus: (_) {},
        debugLogging: false,
      );
    } catch (e) {
      _lastError = e.toString();
      _available = false;
    }
    return _available;
  }

  @override
  Future<void> listen({
    required String languageTag,
    required void Function(SttResult) onResult,
    Duration? pauseFor,
    Duration? listenFor,
  }) async {
    if (!await init()) return;
    if (_speech.isListening) await _speech.stop();

    await _speech.listen(
      onResult: (SpeechRecognitionResult r) => onResult(
        SttResult(
          transcript: r.recognizedWords,
          isFinal: r.finalResult,
          confidence: r.confidence,
        ),
      ),
      listenOptions: stt.SpeechListenOptions(
        localeId: _toLocaleId(languageTag),
        partialResults: true,
        cancelOnError: true,
        listenMode: stt.ListenMode.dictation,
        // A learner mid-sentence pauses a lot. Three seconds of silence before
        // we call it done is roughly right for A1 speakers; shorter cuts them
        // off mid-thought.
        pauseFor: pauseFor ?? const Duration(seconds: 3),
        listenFor: listenFor ?? const Duration(seconds: 20),
      ),
    );
  }

  /// speech_to_text wants `es_ES`, the rest of the app carries `es-ES`.
  String _toLocaleId(String tag) => tag.replaceAll('-', '_');

  @override
  Future<void> stop() async {
    if (_speech.isListening) await _speech.stop();
  }

  @override
  Future<void> cancel() async {
    if (_speech.isListening) await _speech.cancel();
  }

  @override
  Future<void> dispose() async {
    await cancel();
  }
}
