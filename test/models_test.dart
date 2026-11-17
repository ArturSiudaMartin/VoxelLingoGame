import 'package:flutter_test/flutter_test.dart';
import 'package:voxel_lingo/data/models/progress.dart';
import 'package:voxel_lingo/data/models/user_profile.dart';
import 'package:voxel_lingo/services/judging/text_normalizer.dart';

void main() {
  group('streak', () {
    StationResult played(String id, DateTime at, {double accuracy = 0.9}) =>
        StationResult(stationId: id, accuracy: accuracy, turnsTaken: 3, completedAt: at);

    test('counts consecutive days back from today', () {
      final p = Progress()
        ..recordStation(played('a', DateTime(2026, 11, 16, 9)))
        ..recordStation(played('b', DateTime(2026, 11, 15, 22)))
        ..recordStation(played('c', DateTime(2026, 11, 14, 8)));
      expect(p.streakDays(DateTime(2026, 11, 16, 20)), 3);
    });

    test('is not lost before you have played today', () {
      final p = Progress()..recordStation(played('a', DateTime(2026, 11, 15)));
      expect(p.streakDays(DateTime(2026, 11, 16, 7)), 1);
    });

    test('a missed day breaks it', () {
      final p = Progress()
        ..recordStation(played('a', DateTime(2026, 11, 16)))
        ..recordStation(played('b', DateTime(2026, 11, 14)));
      expect(p.streakDays(DateTime(2026, 11, 16)), 1);
      expect(Progress().streakDays(DateTime(2026, 11, 16)), 0);
    });

    test('crosses month boundaries', () {
      final p = Progress()
        ..recordStation(played('a', DateTime(2026, 12, 1)))
        ..recordStation(played('b', DateTime(2026, 11, 30)));
      expect(p.streakDays(DateTime(2026, 12, 1)), 2);
    });

    test('replaying keeps the best score but counts for today', () {
      final p = Progress()
        ..recordStation(played('a', DateTime(2026, 11, 10), accuracy: 0.95))
        ..recordStation(played('a', DateTime(2026, 11, 16), accuracy: 0.6));
      expect(p.stations['a']!.accuracy, 0.95);
      expect(p.streakDays(DateTime(2026, 11, 16)), 1);
    });
  });

  group('speech pace setting', () {
    test('old raw rates are migrated to a natural pace', () {
      // The beginner default used to be 0.30, about 60% of natural speed.
      final beginner = AppSettings.fromJson({'speechRate': 0.30});
      expect(beginner.speechPace, closeTo(0.82, 0.02));
      final natural = AppSettings.fromJson({'speechRate': 0.45});
      expect(natural.speechPace, closeTo(0.92, 0.02));
      final fast = AppSettings.fromJson({'speechRate': 0.70});
      expect(fast.speechPace, closeTo(1.10, 0.02));
    });

    test('new values round-trip and are clamped', () {
      final s = const AppSettings(speechPace: 1.02);
      expect(AppSettings.fromJson(s.toJson()).speechPace, 1.02);
      expect(AppSettings.fromJson({'speechPace': 9.0}).speechPace, AppSettings.maxPace);
      expect(AppSettings.fromJson({'speechPace': 0.1}).speechPace, AppSettings.minPace);
      expect(AppSettings.fromJson({}).speechPace, 0.9);
    });

    test('no level defaults to a robotic crawl', () {
      for (final level in ProficiencyLevel.values) {
        expect(level.defaultSpeechPace, inInclusiveRange(0.8, 1.1));
      }
    });
  });

  group('text normaliser', () {
    test('lowercases, folds accents and strips punctuation', () {
      expect(TextNormalizer.normalize('¡Hola, María!  ¿Qué tal?'), 'hola maria que tal');
      expect(TextNormalizer.normalize('  Straße\tÄpfel\n'), 'strasse apfel');
      expect(TextNormalizer.normalize('...'), '');
      expect(TextNormalizer.normalize(''), '');
    });

    test('keeps the difference between me and mi', () {
      expect(TextNormalizer.wordsMatch('me', 'mi'), isFalse);
      expect(TextNormalizer.wordsMatch('habitacion', 'habitacio'), isTrue);
    });

    test('drops fillers unless that is all there is', () {
      expect(TextNormalizer.tokenize('eh pues un café'), ['un', 'cafe']);
      expect(TextNormalizer.tokenize('vale'), ['vale']);
    });

    test('handles a very long answer quickly', () {
      final long = 'un café con leche por favor ' * 2000;
      final watch = Stopwatch()..start();
      TextNormalizer.normalize(long);
      expect(watch.elapsedMilliseconds, lessThan(500));
    });
  });
}
