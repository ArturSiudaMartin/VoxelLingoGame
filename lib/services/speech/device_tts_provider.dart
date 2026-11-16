import 'package:flutter/foundation.dart';
import 'package:flutter_tts/flutter_tts.dart';

import 'speech_provider.dart';
import 'voice_casting.dart';

/// On-device text-to-speech. Free, offline-capable, and — cast properly —
/// natural enough for conversation practice.
///
/// What makes the platform voices sound robotic is mostly how they're
/// driven, not the voices themselves:
///  * one voice pitch-shifted up and down to fake a cast (chipmunks/robots),
///  * a rate well below the engine's natural pace (stretched vowels, no tune),
///  * sentences chopped into separate utterances for emphasis.
/// This provider avoids all three: every character is cast to a real
/// installed voice ([VoiceCaster]), pace stays close to natural, and each
/// line is spoken in one breath with punctuation doing the phrasing.
class DeviceTtsProvider implements TextToSpeechProvider {
  DeviceTtsProvider();

  final FlutterTts _tts = FlutterTts();
  bool _ready = false;
  bool _speaking = false;
  VoiceCaster _caster = VoiceCaster(const []);

  /// What the engine is currently set to, so unchanged settings aren't
  /// re-sent before every line (each call is a platform round trip).
  String? _language;
  String? _voiceName;
  double? _pitch;
  double? _rate;

  /// The engine's natural speaking rate. flutter_tts uses 0.5 on Android and
  /// iOS, but hands the number straight to the browser on web, where 1.0 is
  /// normal.
  static const double _naturalRate = kIsWeb ? 1.0 : 0.5;

  @override
  bool get isSpeaking => _speaking;

  @override
  Future<void> init() async {
    if (_ready) return;
    _ready = true;
    // Makes `speak` a real future that completes when audio ends — without
    // this the conversation flow would race ahead of the audio.
    await _tts.awaitSpeakCompletion(true);
    if (!kIsWeb) {
      try {
        await _tts.setIosAudioCategory(
          IosTextToSpeechAudioCategory.playback,
          [
            IosTextToSpeechAudioCategoryOptions.defaultToSpeaker,
            IosTextToSpeechAudioCategoryOptions.duckOthers,
          ],
        );
      } catch (_) {
        // Non-iOS platforms throw here; harmless.
      }
    }
    try {
      final raw = await _tts.getVoices;
      final voices = <InstalledVoice>[
        if (raw is List)
          for (final entry in raw)
            ?InstalledVoice.fromPlatform(entry),
      ];
      _caster = VoiceCaster(voices);
    } catch (_) {
      // No voice list (some web browsers before first use). Default voice.
    }
  }

  @override
  Future<void> speak(SpeechRequest request) async {
    await init();
    final text = SpokenText.prepare(request.text, emphasize: request.emphasize);
    if (text.isEmpty) return;

    final cast = _caster.cast(
      characterId: request.characterId,
      profile: request.voice,
      languageTag: request.languageTag,
    );

    // A line that models a correction is said a touch more deliberately, the
    // way a patient speaker repeats something back.
    final care = request.emphasize == null ? 1.0 : 0.94;
    final rate = (_naturalRate * cast.pace * request.rateScale * care)
        .clamp(_naturalRate * 0.7, _naturalRate * 1.2);

    _speaking = true;
    try {
      await _configure(request.languageTag, cast, rate);
      if (!_speaking) return;
      await _tts.speak(text);
    } finally {
      _speaking = false;
    }
  }

  Future<void> _configure(String language, CastVoice cast, double rate) async {
    if (_language != language) {
      await _tts.setLanguage(language);
      _language = language;
      _voiceName = null; // setLanguage resets the voice on Android
    }
    final voice = cast.voice;
    if (voice != null && voice.name != _voiceName) {
      try {
        await _tts.setVoice({'name': voice.name, 'locale': voice.locale});
        _voiceName = voice.name;
      } catch (_) {
        // Voice vanished (uninstalled mid-session); the language default
        // still speaks.
      }
    }
    if (_pitch != cast.pitch) {
      try {
        await _tts.setPitch(cast.pitch);
        _pitch = cast.pitch;
      } catch (_) {}
    }
    if (_rate != rate) {
      await _tts.setSpeechRate(rate);
      _rate = rate;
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
