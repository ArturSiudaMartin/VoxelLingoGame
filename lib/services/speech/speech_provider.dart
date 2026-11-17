import '../../data/models/world.dart';

class SpeechRequest {
  const SpeechRequest({
    required this.text,
    required this.languageTag,
    this.voice = VoiceProfile.player,
    this.characterId = 'narrator',
    this.emphasize,
    this.rateScale = 1.0,
  });

  final String text;

  /// BCP-47 tag, e.g. 'es-ES'.
  final String languageTag;

  /// The authored voice intent (pitch/rate hints) for this character.
  final VoiceProfile voice;

  /// Who is talking. The same character is always cast to the same voice.
  final String characterId;

  /// Word to stress. The correction mechanic depends on this landing audibly.
  final String? emphasize;

  /// The learner's pace setting: a multiple of natural speed.
  final double rateScale;
}

/// Text-to-speech behind an interface so the provider can be swapped.
///
/// On-device is the default (free, offline). A cloud provider with neural
/// voices can be dropped in behind this interface later; nothing above this
/// layer knows which is in use — see `service_locator.dart`.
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
