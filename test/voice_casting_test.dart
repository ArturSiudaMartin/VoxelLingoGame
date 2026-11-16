import 'package:flutter_test/flutter_test.dart';
import 'package:voxel_lingo/data/models/world.dart';
import 'package:voxel_lingo/services/speech/voice_casting.dart';

/// The voice fixes: real voices instead of pitch-shifting, natural pace, and
/// whole-sentence corrections.
void main() {
  const woman = VoiceProfile(pitch: 1.24, rate: 0.45);
  const man = VoiceProfile(pitch: 0.9, rate: 0.47);

  // A typical Android phone's Spanish voices, as getVoices reports them.
  final android = [
    for (final raw in [
      {'name': 'es-es-x-eea-local', 'locale': 'es-ES', 'quality': '400', 'network_required': '0'},
      {'name': 'es-es-x-eec-local', 'locale': 'es-ES', 'quality': '400', 'network_required': '0'},
      {'name': 'es-es-x-eed-local', 'locale': 'es-ES', 'quality': '400', 'network_required': '0'},
      {'name': 'es-es-x-eef-local', 'locale': 'es-ES', 'quality': '400', 'network_required': '0'},
      {'name': 'es-es-x-eea-network', 'locale': 'es-ES', 'quality': '400', 'network_required': '1'},
      {'name': 'es-us-x-esc-local', 'locale': 'es-US', 'quality': '400', 'network_required': '0'},
      {'name': 'de-de-x-deg-local', 'locale': 'de-DE', 'quality': '400', 'network_required': '0'},
    ])
      InstalledVoice.fromPlatform(raw)!,
  ];

  group('reading platform voices', () {
    test('knows the gender of Google voices by their code', () {
      expect(android[0].gender, VoiceGender.feminine);
      expect(android[2].gender, VoiceGender.masculine);
    });

    test('reads iOS quality and reported gender', () {
      final v = InstalledVoice.fromPlatform(
        {'name': 'Mónica', 'locale': 'es-ES', 'quality': 'enhanced', 'gender': 'female'},
      )!;
      expect(v.quality, 400);
      expect(v.gender, VoiceGender.feminine);
    });

    test('flags voices that need the network', () {
      expect(android[4].needsNetwork, isTrue);
      expect(android[0].needsNetwork, isFalse);
    });

    test('ignores malformed entries instead of crashing', () {
      expect(InstalledVoice.fromPlatform(null), isNull);
      expect(InstalledVoice.fromPlatform('voice'), isNull);
      expect(InstalledVoice.fromPlatform({'name': 'x'}), isNull);
    });
  });

  group('casting', () {
    final caster = VoiceCaster(android);

    test('women get women\'s voices and men get men\'s', () {
      for (var i = 0; i < 20; i++) {
        final w = caster.cast(characterId: 'woman$i', profile: woman, languageTag: 'es-ES');
        final m = caster.cast(characterId: 'man$i', profile: man, languageTag: 'es-ES');
        expect(w.voice!.gender, VoiceGender.feminine);
        expect(m.voice!.gender, VoiceGender.masculine);
      }
    });

    test('stays in the right language and region', () {
      final v = caster.cast(characterId: 'sol', profile: woman, languageTag: 'es-ES');
      expect(v.voice!.locale, 'es-ES');
    });

    test('prefers offline voices of equal quality', () {
      for (var i = 0; i < 30; i++) {
        final v = caster.cast(characterId: 'c$i', profile: woman, languageTag: 'es-ES');
        expect(v.voice!.needsNetwork, isFalse);
      }
    });

    test('a character always gets the same voice', () {
      final a = VoiceCaster(android).cast(characterId: 'marta', profile: woman, languageTag: 'es-ES');
      final b = VoiceCaster(android).cast(characterId: 'marta', profile: woman, languageTag: 'es-ES');
      expect(a.voice!.name, b.voice!.name);
    });

    test('a cast of women is spread across the available voices', () {
      final names = {
        for (var i = 0; i < 12; i++)
          caster.cast(characterId: 'person$i', profile: woman, languageTag: 'es-ES').voice!.name,
      };
      expect(names.length, greaterThan(1));
    });

    test('pitch stays natural — no chipmunks, no robots', () {
      for (final profile in [woman, man, const VoiceProfile(pitch: 1.4), const VoiceProfile(pitch: 0.6)]) {
        final v = caster.cast(characterId: 'p${profile.pitch}', profile: profile, languageTag: 'es-ES');
        expect(v.pitch, inInclusiveRange(0.9, 1.1));
        expect(v.pace, inInclusiveRange(0.92, 1.08));
      }
    });

    test('with no named voices it still speaks, with gentle pitch', () {
      final v = VoiceCaster(const []).cast(characterId: 'x', profile: woman, languageTag: 'es-ES');
      expect(v.voice, isNull);
      expect(v.pitch, inInclusiveRange(0.9, 1.1));
    });

    test('falls back to the language when the region is missing', () {
      final v = caster.cast(characterId: 'x', profile: woman, languageTag: 'es-MX');
      expect(v.voice!.locale.startsWith('es'), isTrue);
    });
  });

  group('preparing lines', () {
    test('adds a full stop so the tune falls naturally', () {
      expect(SpokenText.prepare('Hola Artur'), 'Hola Artur.');
      expect(SpokenText.prepare('¿Cómo te llamas?'), '¿Cómo te llamas?');
      expect(SpokenText.prepare('¡Hola!'), '¡Hola!');
    });

    test('gives a corrected word a beat of its own, in one sentence', () {
      expect(
        SpokenText.prepare('Hola Artur, yo me llamo Andrés', emphasize: 'me'),
        'Hola Artur, yo, me llamo Andrés.',
      );
    });

    test('does not double an existing pause', () {
      expect(SpokenText.prepare('Bien, gracias', emphasize: 'gracias'), 'Bien, gracias.');
    });

    test('leaves inverted punctuation attached to its word', () {
      expect(SpokenText.prepare('¡Hola amigo!', emphasize: 'hola'), '¡Hola amigo!');
    });

    test('collapses stray whitespace and ignores empty input', () {
      expect(SpokenText.prepare('  Un   café  '), 'Un café.');
      expect(SpokenText.prepare('   '), '');
    });

    test('a word that is not there changes nothing', () {
      expect(SpokenText.prepare('Un café', emphasize: 'té'), 'Un café.');
    });
  });
}
