import '../../data/models/world.dart';

/// A chunk of speech. Splitting an utterance into segments is how we deliver
/// the "emphasise the corrected word" effect without SSML support.
class SpeechSegment {
  const SpeechSegment({required this.text, this.emphasised = false});

  final String text;
  final bool emphasised;
}

class SpeechRequest {
  const SpeechRequest({
    required this.text,
    required this.languageTag,
    this.voice = VoiceProfile.player,
    this.emphasize,
    this.rateScale = 1.0,
  });

  final String text;

  /// BCP-47 tag, e.g. 'es-ES'.
  final String languageTag;

  final VoiceProfile voice;

  /// Word to stress. The correction mechanic depends on this landing audibly.
  final String? emphasize;

  /// Global multiplier applied on top of the voice's own rate (the learner's
  /// speed setting).
  final double rateScale;
}

/// Text-to-speech behind an interface so the provider can be swapped.
///
/// Two implementations ship: on-device (free, default) and Google Cloud
/// (higher quality, needs a key). Nothing above this layer knows which is in
/// use — see `service_locator.dart`.
abstract class TextToSpeechProvider {
  Future<void> init();

  /// Completes when the utterance has finished playing.
  Future<void> speak(SpeechRequest request);

  Future<void> stop();

  Future<void> dispose();

  bool get isSpeaking;
}

class SttResult {
  const SttResult({
    required this.transcript,
    required this.isFinal,
    this.confidence = 0,
  });

  final String transcript;
  final bool isFinal;
  final double confidence;
}

/// Speech-to-text behind an interface, same reasoning as above.
abstract class SpeechToTextProvider {
  /// Returns false when the device has no recogniser or the mic was denied.
  Future<bool> init();

  bool get isAvailable;

  bool get isListening;

  Future<void> listen({
    required String languageTag,
    required void Function(SttResult) onResult,
    Duration? pauseFor,
    Duration? listenFor,
  });

  Future<void> stop();

  Future<void> cancel();

  Future<void> dispose();
}
