import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:voxel_lingo/art/voxel_characters.dart';
import 'package:voxel_lingo/data/content_repository.dart';
import 'package:voxel_lingo/data/models/dialogue.dart';
import 'package:voxel_lingo/data/models/progress.dart';
import 'package:voxel_lingo/data/models/user_profile.dart';
import 'package:voxel_lingo/data/progress_repository.dart';
import 'package:voxel_lingo/data/store/memory_store.dart';
import 'package:voxel_lingo/features/map/country_shapes.dart';
import 'package:voxel_lingo/features/map/geography.dart';
import 'package:voxel_lingo/services/auth/local_auth_service.dart';
import 'package:voxel_lingo/services/auth/password_hasher.dart';
import 'package:voxel_lingo/services/judging/answer_judge.dart';
import 'package:voxel_lingo/services/judging/fuzzy_answer_judge.dart';
import 'package:voxel_lingo/services/judging/text_normalizer.dart';
import 'package:voxel_lingo/services/placement_scorer.dart';
import 'package:voxel_lingo/services/service_locator.dart';
import 'package:voxel_lingo/services/speech/speech_provider.dart';
import 'package:voxel_lingo/state/session.dart';
import 'package:voxel_lingo/widgets/backgrounds/flag_palette.dart';

class _SilentTts implements TextToSpeechProvider {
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

Conversation _conversation(String id) => Conversation.fromJson(
  (jsonDecode(
            File('assets/content/sv/conversations/$id.json').readAsStringSync(),
          )
          as Map)
      .cast<String, dynamic>(),
);

/// Swedish: the language itself, its map and flag, its cast, how answers are
/// judged, and keeping it apart from Spanish.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  group('the language', () {
    test('Swedish is offered and German is held back', () {
      expect(LearningLanguage.swedish.code, 'sv');
      expect(LearningLanguage.swedish.bcp47, 'sv-SE');
      expect(LearningLanguage.swedish.countryId, 'sweden');
      expect(LearningLanguage.swedish.isAvailable, isTrue);
      expect(LearningLanguage.spanish.isAvailable, isTrue);
      expect(LearningLanguage.german.isAvailable, isFalse);
      expect(LearningLanguage.fromCode('sv'), LearningLanguage.swedish);
    });

    test('å, ä and ö fold so speech engines that drop them still match', () {
      expect(
        TextNormalizer.normalize('Hej då! Vad är klockan?'),
        'hej da vad ar klockan',
      );
      expect(
        TextNormalizer.normalize('Smörgås på Södermalm'),
        'smorgas pa sodermalm',
      );
      expect(TextNormalizer.tokenize('typ, alltså, jag heter Linnea'), [
        'jag',
        'heter',
        'linnea',
      ]);
    });
  });

  group('the map', () {
    final sweden = CountryGeography.of('sweden');

    test('the cities land inside the frame and on Swedish soil', () {
      expect(sweden.id, 'sweden');
      expect(
        sweden.cities.keys,
        containsAll(['stockholm', 'goteborg', 'malmo']),
      );
      for (final entry in sweden.cities.entries) {
        final (x, y) = sweden.projection.project(entry.value);
        expect(x, inInclusiveRange(0.05, 0.95), reason: entry.key);
        expect(y, inInclusiveRange(0.05, 0.95), reason: entry.key);
        expect(
          _inside(entry.value, swedenOutline),
          isTrue,
          reason: '${entry.key} is at sea',
        );
      }
    });

    test('Stockholm is east of Göteborg and Malmö is the furthest south', () {
      final (sx, sy) = sweden.projection.project(sweden.cities['stockholm']!);
      final (gx, gy) = sweden.projection.project(sweden.cities['goteborg']!);
      final (_, my) = sweden.projection.project(sweden.cities['malmo']!);
      expect(sx, greaterThan(gx));
      expect(my, greaterThan(gy));
      expect(my, greaterThan(sy));
    });

    test('Sweden has a shape and the right city coordinates are used', () {
      expect(countryShape('sweden'), isNotNull);
      expect(countryShape('Sweden'), isNotNull);
      expect(projectedCity('stockholm', countryId: 'sweden'), isNotNull);
      expect(
        projectedCity('stockholm'),
        isNull,
        reason: 'Stockholm is not in Spain',
      );
      expect(projectedCity('madrid'), isNotNull);
    });

    test('an unknown country falls back to Spain rather than crashing', () {
      expect(CountryGeography.of('atlantis').id, 'spain');
    });

    test('every backdrop landmark has an icon', () {
      for (final mark in sweden.landmarks) {
        expect(mark.icon, isNotEmpty);
      }
    });
  });

  group('the flag', () {
    test('a yellow cross on blue, off-centre towards the hoist', () {
      expect(FlagColours.colorAt('sweden', 0.1, 0.1), FlagColours.swedenBlue);
      expect(FlagColours.colorAt('sweden', 0.9, 0.9), FlagColours.swedenBlue);
      expect(
        FlagColours.colorAt('sweden', 0.375, 0.1),
        FlagColours.swedenYellow,
      );
      expect(FlagColours.colorAt('sweden', 0.8, 0.5), FlagColours.swedenYellow);
      expect(
        FlagColours.colorAt('sweden', 0.5, 0.2),
        FlagColours.swedenBlue,
        reason: 'the upright sits left of centre',
      );
    });

    test('Spain still has its double-height middle band', () {
      expect(FlagColours.colorAt('spain', 0.5, 0.1), FlagColours.spainRed);
      expect(FlagColours.colorAt('spain', 0.5, 0.3), FlagColours.spainYellow);
      expect(FlagColours.colorAt('spain', 0.5, 0.7), FlagColours.spainYellow);
      expect(FlagColours.colorAt('spain', 0.5, 0.9), FlagColours.spainRed);
    });
  });

  group('the cast', () {
    test('every Swedish character is drawn on the shared 12x14 body', () {
      for (final key in [
        'greeter_linnea',
        'guide_erik',
        'hotel_ingrid',
        'taxi_olle',
        'barista_maja',
        'fish_lasse',
        'baker_karin',
        'train_gustav',
        'local_royal_guard',
        'local_blonde',
        'local_blonde_bun',
        'local_beanie',
        'local_parka',
        'local_scarf',
        'local_sailor',
      ]) {
        final c = voxelCharacters[key];
        expect(c, isNotNull, reason: key);
        expect(c!.height, 14, reason: key);
        for (final row in c.rows) {
          expect(row.length, 12, reason: '$key row "$row"');
        }
      }
    });

    test('the new wearables line up with the body', () {
      for (final key in ['wool_hat', 'bun_tray']) {
        final overlay = voxelCosmetics[key]!;
        expect(overlay.length, 14);
        expect(overlay.every((r) => r.length == 12), isTrue, reason: key);
      }
    });
  });

  group('judging Swedish answers', () {
    const judge = FuzzyAnswerJudge();
    final intro = _conversation('sv_intro_basics');

    JudgeResult answer(Conversation c, String node, String said) =>
        judge.judge(transcript: said, options: c.nodes[node]!.expected);

    test('a name is understood however it is said', () {
      for (final said in [
        'Jag heter Artur',
        'jag heter Maria',
        'Mitt namn är Sam',
        'heter Jo',
      ]) {
        final r = answer(intro, 'ask_name', said);
        expect(r.outcome, JudgeOutcome.accepted, reason: said);
      }
    });

    test('"jag är heter" is understood and gently corrected', () {
      final r = answer(intro, 'ask_name', 'jag är heter Artur');
      expect(r.outcome, JudgeOutcome.acceptedWithSlip);
      expect(r.slip!.correctedNodeId, 'correct_heter');
      expect(intro.nodes['correct_heter']!.line.emphasize, 'heter');
    });

    test('an age with "har" is understood and answered with "är"', () {
      final ok = answer(intro, 'ask_age', 'jag är tjugo år');
      expect(ok.outcome, JudgeOutcome.accepted);
      final slip = answer(intro, 'ask_age', 'jag har tjugo år');
      expect(slip.outcome, JudgeOutcome.acceptedWithSlip);
      expect(slip.slip!.correctedNodeId, 'correct_ar');
    });

    test('speech without å/ä/ö still counts', () {
      expect(
        answer(intro, 'teach_bye', 'hej da').outcome,
        JudgeOutcome.accepted,
      );
      final fika = _conversation('gbg_fika');
      expect(
        answer(fika, 'ask_sweet', 'en kanelbulle tack').outcome,
        JudgeOutcome.accepted,
      );
    });

    test('en/ett slips are caught on ordering', () {
      final cafe = _conversation('gbg_saluhallen');
      final r = answer(cafe, 'greet', 'ett kaffe tack');
      expect(r.outcome, JudgeOutcome.acceptedWithSlip);
      expect(r.slip!.targetWord, 'en');
    });

    test(
      'yesterday in the present tense is understood and put in the past',
      () {
        final bake = _conversation('gbg_kanelbulle');
        final r = answer(bake, 'oven', 'igår jag går i Haga');
        expect(r.matched, isNotNull);
        expect(r.slip?.correctedNodeId, 'correct_gick');
        final right = answer(bake, 'oven', 'jag gick i Haga');
        expect(right.outcome, JudgeOutcome.accepted);
      },
    );

    test('off-topic English is not mistaken for an answer', () {
      final r = answer(intro, 'ask_name', 'what time does the train leave');
      expect(r.outcome, isNot(JudgeOutcome.accepted));
    });
  });

  group('Spanish and Swedish stay apart', () {
    setUp(rootBundle.clear);

    Future<(Services, Session)> signedIn() async {
      final store = MemoryStore();
      final auth = LocalAuthService(
        store,
        hasher: const PasswordHasher(iterations: 1000),
      );
      final services = Services.withParts(
        auth: auth,
        content: ContentRepository(),
        progress: KeyValueProgressRepository(store),
        tts: _SilentTts(),
        stt: _NoMic(),
        judge: const FuzzyAnswerJudge(),
      );
      final profile = await auth.signUpWithEmail(
        email: 'lang@example.com',
        password: 'testpassword',
        displayName: 'Lang',
      );
      await auth.saveProfile(
        profile.copyWith(
          avatarChosen: true,
          placementTaken: true,
          introCompleted: true,
        ),
      );
      final session = Session(services);
      await session.restore();
      return (services, session);
    }

    test(
      'switching to Swedish starts its own beginner check, and switching back restores Spanish',
      () async {
        final (_, session) = await signedIn();
        await session.recordPlacement(
          const PlacementOutcome(
            level: ProficiencyLevel.a2,
            score: 0.7,
            bands: {ProficiencyLevel.a1: 1.0, ProficiencyLevel.a2: 0.7},
            courseCeiling: ProficiencyLevel.b1,
            passMark: 0.6,
          ),
        );
        expect(session.language, LearningLanguage.spanish);

        await session.switchLanguage(LearningLanguage.swedish);
        expect(session.language, LearningLanguage.swedish);
        expect(session.world.countryId, 'sweden');
        expect(
          session.requireProfile.placementTaken,
          isFalse,
          reason: 'Swedish gets its own check',
        );
        expect(session.requireProfile.introCompleted, isFalse);
        expect(session.level, ProficiencyLevel.beginner);
        expect(session.progress.placement, isNull);

        await session.recordPlacement(
          const PlacementOutcome(
            level: ProficiencyLevel.a1,
            score: 0.4,
            bands: {ProficiencyLevel.a1: 0.8},
            courseCeiling: ProficiencyLevel.b1,
            passMark: 0.6,
          ),
        );
        await session.updateProfile((p) => p.copyWith(introCompleted: true));

        await session.switchLanguage(LearningLanguage.spanish);
        expect(
          session.level,
          ProficiencyLevel.a2,
          reason: 'Spanish level came back',
        );
        expect(session.requireProfile.placementTaken, isTrue);
        expect(session.requireProfile.introCompleted, isTrue);
        expect(session.progress.placement!.level, ProficiencyLevel.a2);

        await session.switchLanguage(LearningLanguage.swedish);
        expect(
          session.level,
          ProficiencyLevel.a1,
          reason: 'Swedish level came back too',
        );
        expect(session.requireProfile.introCompleted, isTrue);
      },
    );

    test('German cannot be switched to', () async {
      final (_, session) = await signedIn();
      await expectLater(
        session.switchLanguage(LearningLanguage.german),
        throwsStateError,
      );
      expect(session.language, LearningLanguage.spanish);
    });

    test('a Swedish travel badge opens Swedish cities only', () async {
      final (services, session) = await signedIn();
      await session.switchLanguage(LearningLanguage.swedish);
      ProgressionRewardCheck? last;
      for (final id in ['sto_sergels', 'sto_hotel', 'sto_taxi']) {
        final reward = await session.completeStation(
          stationId: id,
          accuracy: 1,
          turnsTaken: 3,
        );
        last = ProgressionRewardCheck(
          reward.badges.map((b) => b.id).toList(),
          reward.unlockedCities.map((c) => c.id).toList(),
        );
      }
      expect(last!.badges, ['badge_sv_travel']);
      expect(last.cities, containsAll(['goteborg', 'malmo']));
      expect(
        session.progress.hasBadge('badge_travel'),
        isFalse,
        reason: "Spain's badge is separate",
      );
      expect(session.badgeCount, 1);
      final world = session.world;
      expect(
        session.progression.isCityUnlocked(
          world.city('malmo')!,
          session.progress,
        ),
        isTrue,
      );

      await session.switchLanguage(LearningLanguage.spanish);
      expect(
        session.badgeCount,
        0,
        reason: 'the Spanish profile shows Spanish badges',
      );
      expect(
        session.progression.isCityUnlocked(
          session.world.city('barcelona')!,
          session.progress,
        ),
        isFalse,
      );
      expect(
        services.content
            .badgesFor(LearningLanguage.swedish)
            .every((b) => b.languageCode == 'sv'),
        isTrue,
      );
    });

    test('per-language state survives a save and reload', () async {
      final progress = Progress(
        languages: {
          'es': const LanguageState(
            level: ProficiencyLevel.b1,
            placementTaken: true,
            introCompleted: true,
          ),
        },
      );
      final back = Progress.fromJson(
        jsonDecode(jsonEncode(progress.toJson())) as Map<String, dynamic>,
      );
      expect(back.languages['es']!.level, ProficiencyLevel.b1);
      expect(back.languages['es']!.introCompleted, isTrue);
      // Old documents without the map still load.
      expect(Progress.fromJson(const {}).languages, isEmpty);
    });
  });
}

class ProgressionRewardCheck {
  ProgressionRewardCheck(this.badges, this.cities);
  final List<String> badges;
  final List<String> cities;
}

bool _inside(LatLng p, List<LatLng> polygon) {
  var inside = false;
  for (var i = 0, j = polygon.length - 1; i < polygon.length; j = i++) {
    final a = polygon[i];
    final b = polygon[j];
    if ((a.lat > p.lat) != (b.lat > p.lat) &&
        p.lon < (b.lon - a.lon) * (p.lat - a.lat) / (b.lat - a.lat) + a.lon) {
      inside = !inside;
    }
  }
  return inside;
}
