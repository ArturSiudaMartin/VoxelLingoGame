import '../../data/models/world.dart';

/// Which kind of voice a character should have.
enum VoiceGender { feminine, masculine, any }

/// One installed platform voice, as `flutter_tts.getVoices` describes it.
class InstalledVoice {
  const InstalledVoice({
    required this.name,
    required this.locale,
    this.gender = VoiceGender.any,
    this.quality = 0,
    this.needsNetwork = false,
  });

  final String name;
  final String locale;
  final VoiceGender gender;

  /// Higher is better. Android reports 100..500, iOS default/enhanced/premium
  /// (mapped to 300/400/500 here).
  final int quality;

  /// Android's cloud voices sound best but go silent offline, so they only
  /// win when nothing local is as good.
  final bool needsNetwork;

  /// Reads one entry of `getVoices`. Platforms disagree on the keys, so
  /// everything is optional.
  static InstalledVoice? fromPlatform(Object? raw) {
    if (raw is! Map) return null;
    final name = raw['name']?.toString();
    final locale = raw['locale']?.toString();
    if (name == null || locale == null) return null;

    final quality = switch (raw['quality']?.toString().toLowerCase()) {
      'premium' => 500,
      'enhanced' => 400,
      'default' || 'normal' => 300,
      final String q => int.tryParse(q) ?? 300,
      null => 300,
    };
    final network = raw['network_required']?.toString();

    return InstalledVoice(
      name: name,
      locale: locale,
      gender: _genderOf(name, raw['gender']?.toString()),
      quality: quality,
      needsNetwork:
          network == '1' || network == 'true' || name.endsWith('-network'),
    );
  }

  /// Google's Android voices don't report a gender, but their short codes are
  /// stable: `es-es-x-eea-local` is always the same woman. These are the ones
  /// shipped for the languages this app teaches.
  static const Map<String, VoiceGender> _knownGoogleVoices = {
    // Spanish (Spain)
    'eea': VoiceGender.feminine,
    'eec': VoiceGender.feminine,
    'eed': VoiceGender.masculine,
    'eee': VoiceGender.feminine,
    'eef': VoiceGender.masculine,
    // Swedish (Sweden)
    'lfs': VoiceGender.feminine,
    'cmh': VoiceGender.feminine,
    'afp': VoiceGender.feminine,
    'dmc': VoiceGender.masculine,
    // German (Germany)
    'dea': VoiceGender.feminine,
    'deb': VoiceGender.feminine,
    'deg': VoiceGender.masculine,
    'nfh': VoiceGender.masculine,
  };

  static VoiceGender _genderOf(String name, String? reported) {
    final r = reported?.toLowerCase();
    if (r == 'female') return VoiceGender.feminine;
    if (r == 'male') return VoiceGender.masculine;
    final lower = name.toLowerCase();
    final code = RegExp(r'-x-([a-z]{3})').firstMatch(lower)?.group(1);
    if (code != null && _knownGoogleVoices.containsKey(code)) {
      return _knownGoogleVoices[code]!;
    }
    if (lower.contains('female')) return VoiceGender.feminine;
    if (lower.contains('male')) return VoiceGender.masculine;
    return VoiceGender.any;
  }
}

/// What a character actually sounds like on this phone.
class CastVoice {
  const CastVoice({this.voice, this.pitch = 1.0, this.pace = 1.0});

  /// Null when the platform has no named voices (web, tests); the engine's
  /// default for the language is used.
  final InstalledVoice? voice;

  /// Kept close to 1.0. Pitch shifting one voice into "different people" is
  /// what made the old cast sound like chipmunks and robots — characters are
  /// told apart by genuinely different voices instead, with only a touch of
  /// pitch for personality.
  final double pitch;

  /// The character's own pace relative to natural, around 0.92..1.08.
  final double pace;
}

/// Gives every character their own real voice.
///
/// The content files describe voices the old way (pitch 1.24 for a woman,
/// 0.9 for a man). That's still useful as intent: it says who should sound
/// feminine or masculine, and roughly how lively. Casting turns the intent
/// into a choice among the voices actually installed, spreading characters
/// across them so two neighbours on a street rarely share one.
class VoiceCaster {
  VoiceCaster(List<InstalledVoice> installed) : _installed = installed;

  final List<InstalledVoice> _installed;
  final Map<String, CastVoice> _cache = {};

  bool get hasVoices => _installed.isNotEmpty;

  /// Content pitch above this reads as "this character is feminine".
  static const double _feminineFrom = 1.05;
  static const double _masculineBelow = 0.99;

  static VoiceGender intendedGender(VoiceProfile profile) {
    if (profile.pitch >= _feminineFrom) return VoiceGender.feminine;
    if (profile.pitch < _masculineBelow) return VoiceGender.masculine;
    return VoiceGender.any;
  }

  CastVoice cast({
    required String characterId,
    required VoiceProfile profile,
    required String languageTag,
  }) {
    final key = '$languageTag/$characterId';
    return _cache[key] ??= _choose(characterId, profile, languageTag);
  }

  CastVoice _choose(
    String characterId,
    VoiceProfile profile,
    String languageTag,
  ) {
    final wanted = intendedGender(profile);
    final pool = _poolFor(languageTag);
    final pace = (profile.rate / 0.45).clamp(0.92, 1.08);

    if (pool.isEmpty) {
      // No named voices to choose from: the only lever left is pitch, so use
      // a little more of it — still far short of the old chipmunk range.
      return CastVoice(
        pitch: _residualPitch(profile, strength: 0.45),
        pace: pace,
      );
    }

    final matching = wanted == VoiceGender.any
        ? pool
        : pool.where((v) => v.gender == wanted).toList();
    final candidates = matching.isNotEmpty ? matching : pool;

    // Only the best tier: a character shouldn't be stuck with a low-quality
    // voice because of where their name hashed.
    final best = candidates.map(_score).reduce((a, b) => a > b ? a : b);
    final tier = candidates.where((v) => _score(v) >= best - 50).toList()
      ..sort((a, b) => a.name.compareTo(b.name));
    final voice = tier[_stableHash(characterId) % tier.length];

    // A gender we couldn't match gets a little more pitch to compensate.
    final matched = wanted == VoiceGender.any || voice.gender == wanted;
    return CastVoice(
      voice: voice,
      pitch: _residualPitch(profile, strength: matched ? 0.18 : 0.4),
      pace: pace,
    );
  }

  List<InstalledVoice> _poolFor(String languageTag) {
    final tag = _norm(languageTag);
    final language = tag.split('-').first;
    final exact = _installed.where((v) => _norm(v.locale) == tag).toList();
    if (exact.isNotEmpty) return exact;
    return _installed
        .where((v) => _norm(v.locale).split('-').first == language)
        .toList();
  }

  /// Local voices beat network ones of equal quality; a network voice still
  /// wins if it's a whole quality band better.
  static int _score(InstalledVoice v) => v.quality - (v.needsNetwork ? 60 : 0);

  /// Keeps a hint of the authored pitch (a lively character is still a bit
  /// brighter) without bending the voice out of shape.
  static double _residualPitch(
    VoiceProfile profile, {
    required double strength,
  }) {
    final base = profile.stylised ? 0.88 : 1.0;
    final gendered = profile.pitch >= _feminineFrom
        ? profile.pitch - 0.18
        : profile.pitch;
    return (base + (gendered - 1.0) * strength).clamp(0.9, 1.1);
  }

  static String _norm(String locale) =>
      locale.replaceAll('_', '-').toLowerCase();

  /// `String.hashCode` isn't stable across runs; a character should keep the
  /// same voice every time you meet them.
  static int _stableHash(String s) {
    var h = 7;
    for (final unit in s.codeUnits) {
      h = (h * 31 + unit) & 0x7fffffff;
    }
    return h;
  }
}

/// Prepares a line so the engine reads it like a person would.
class SpokenText {
  const SpokenText._();

  /// Adds a closing full stop when a line has none (engines read an
  /// unterminated line with a flat, unfinished tune), tidies spacing, and
  /// gives a word being modelled a beat of its own.
  ///
  /// The old approach spoke the stressed word as a separate utterance at a
  /// higher pitch, which chopped every correction into three robotic pieces.
  /// A comma before the word does what a patient speaker does — a tiny pause,
  /// then the word — while the sentence keeps one natural melody.
  static String prepare(String text, {String? emphasize}) {
    var out = text.replaceAll(RegExp(r'\s+'), ' ').trim();
    if (out.isEmpty) return out;

    final word = emphasize?.trim();
    if (word != null && word.isNotEmpty) {
      final pattern = RegExp(
        r'(?<![\wáéíóúüñ])' + RegExp.escape(word) + r'(?![\wáéíóúüñ])',
        caseSensitive: false,
        unicode: true,
      );
      final match = pattern.firstMatch(out);
      if (match != null && match.start > 0) {
        final before = out.substring(0, match.start).trimRight();
        final last = before.isEmpty ? '' : before[before.length - 1];
        if ('¿¡'.contains(last)) return _terminate(out);
        final hasPause = ',;:.!?'.contains(last);
        out = '$before${hasPause ? ' ' : ', '}${out.substring(match.start)}';
      }
    }

    return _terminate(out);
  }

  static String _terminate(String out) =>
      RegExp(r'[.!?…]["»”]?$').hasMatch(out) ? out : '$out.';
}
