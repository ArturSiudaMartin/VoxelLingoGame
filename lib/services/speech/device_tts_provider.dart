import 'package:flutter/foundation.dart';
import 'package:flutter_tts/flutter_tts.dart';

import 'speech_provider.dart';

/// On-device text-to-speech. This is the default provider.
///
/// Why not Google Cloud TTS by default: the brief makes budget a hard
/// constraint, and the platform voices for es-ES and de-DE are good enough for
/// A1 material at exactly zero cost and zero setup. The Cloud provider exists
/// behind the same interface if you later decide the voices matter more than
/// the bill — see `google_cloud_tts_provider.dart`.
class DeviceTtsProvider implements TextToSpeechProvider {
  DeviceTtsProvider();

  final FlutterTts _tts = FlutterTts();
  bool _ready = false;
  bool _speaking = false;

  @override
  bool get isSpeaking => _speaking;

  @override
  Future<void> init() async {
    if (_ready) return;
    // Makes `speak` a real future that completes when audio ends — without
    // this the whole conversation flow would race ahead of the audio.
    await _tts.awaitSpeakCompletion(true);
    if (!kIsWeb) {
      // Keeps the avatar audible when the phone is on silent (iOS).
      try {
        await _tts.setIosAudioCategory(
          IosTextToSpeechAudioCategory.playback,
          [IosTextToSpeechAudioCategoryOptions.defaultToSpeaker],
        );
      } catch (_) {
        // Non-iOS platforms throw here; harmless.
      }
    }
    _ready = true;
  }

  @override
  Future<void> speak(SpeechRequest request) async {
    await init();
    if (request.text.trim().isEmpty) return;

    _speaking = true;
    try {
      await _tts.setLanguage(request.languageTag);
      await _applyVoice(request);

      final segments = _segment(request.text, request.emphasize);
      for (final segment in segments) {
        if (!_speaking) break; // stopped mid-utterance
        await _applySegmentProsody(request, segment);
        await _tts.speak(segment.text);
      }
    } finally {
      _speaking = false;
      // Leave prosody in a neutral state for the next speaker.
      await _safeSetPitch(1.0);
    }
  }

  /// Splits an utterance around the word to stress. Platform TTS engines don't
  /// give us reliable SSML, so emphasis is produced by speaking the target
  /// word as its own utterance, slower and slightly higher — which is roughly
  /// what a patient native speaker does when modelling a correction.
  List<SpeechSegment> _segment(String text, String? emphasize) {
    if (emphasize == null || emphasize.trim().isEmpty) {
      return [SpeechSegment(text: text)];
    }
    final pattern = RegExp(
      r'(?<![\wáéíóúüñ])' + RegExp.escape(emphasize) + r'(?![\wáéíóúüñ])',
      caseSensitive: false,
      unicode: true,
    );
    final match = pattern.firstMatch(text);
    if (match == null) return [SpeechSegment(text: text)];

    final before = text.substring(0, match.start).trim();
    final target = text.substring(match.start, match.end);
    final after = text.substring(match.end).trim();

    return [
      if (before.isNotEmpty) SpeechSegment(text: before),
      SpeechSegment(text: target, emphasised: true),
      if (after.isNotEmpty) SpeechSegment(text: after),
    ];
  }

  Future<void> _applyVoice(SpeechRequest request) async {
    final name = request.voice.voiceName;
    if (name != null && name.isNotEmpty) {
      try {
        await _tts.setVoice({'name': name, 'locale': request.languageTag});
      } catch (_) {
        // Device doesn't have that voice; pitch/rate alone still differentiate
        // the characters.
      }
    }
  }

  Future<void> _applySegmentProsody(
    SpeechRequest request,
    SpeechSegment segment,
  ) async {
    final voice = request.voice;
    var pitch = voice.pitch;
    var rate = voice.rate * request.rateScale;

    if (voice.stylised) pitch *= 0.75; // non-human characters sit lower
    if (segment.emphasised) {
      pitch *= 1.12;
      rate *= 0.7;
    }

    await _safeSetPitch(pitch.clamp(0.5, 2.0));
    await _tts.setSpeechRate(rate.clamp(0.1, 1.0));
  }

  Future<void> _safeSetPitch(double pitch) async {
    try {
      await _tts.setPitch(pitch);
    } catch (_) {
      // Some platforms reject extreme values; ignore rather than break speech.
    }
  }

  @override
  Future<void> stop() async {
    _speaking = false;
    await _tts.stop();
  }

  @override
  Future<void> dispose() async {
    await stop();
  }
}
