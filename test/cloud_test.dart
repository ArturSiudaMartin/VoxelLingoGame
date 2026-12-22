import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:voxel_lingo/data/content_repository.dart';
import 'package:voxel_lingo/data/models/progress.dart';
import 'package:voxel_lingo/data/models/user_profile.dart';
import 'package:voxel_lingo/data/progress_repository.dart';
import 'package:voxel_lingo/data/store/memory_store.dart';
import 'package:voxel_lingo/services/auth/auth_service.dart';
import 'package:voxel_lingo/services/auth/local_auth_service.dart';
import 'package:voxel_lingo/services/auth/password_hasher.dart';
import 'package:voxel_lingo/services/cloud/cloud_account.dart';
import 'package:voxel_lingo/services/cloud/cloud_save.dart';
import 'package:voxel_lingo/services/judging/fuzzy_answer_judge.dart';
import 'package:voxel_lingo/services/service_locator.dart';
import 'package:voxel_lingo/services/speech/speech_provider.dart';
import 'package:voxel_lingo/state/session.dart';

import 'fake_cloud.dart';

class _Tts extends Fake implements TextToSpeechProvider {}

class _Stt extends Fake implements SpeechToTextProvider {}

const _ana = CloudUser(uid: 'g1', email: 'Ana@Example.com', displayName: 'Ana');

/// One installed copy of the app, with its own storage.
class _Phone {
  _Phone(FakeServer server) : cloud = FakeCloud(server, picks: _ana);

  final MemoryStore store = MemoryStore();
  final FakeCloud cloud;

  Future<Session> launch() async {
    final session = Session(
      Services.withParts(
        auth: LocalAuthService(
          store,
          hasher: const PasswordHasher(iterations: 10),
        ),
        content: ContentRepository(),
        progress: KeyValueProgressRepository(store),
        tts: _Tts(),
        stt: _Stt(),
        judge: const FuzzyAnswerJudge(),
        cloud: cloud,
      ),
    );
    await session.restore();
    return session;
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late FakeServer server;
  late _Phone old;
  late _Phone fresh;
  setUp(() {
    server = FakeServer();
    old = _Phone(server);
    fresh = _Phone(server);
  });

  Future<void> play(Session s, String station, [double accuracy = 0.8]) =>
      s.completeStation(stationId: station, accuracy: accuracy, turnsTaken: 4);

  Future<void> signUp(Session s, {String email = 'ana@example.com'}) =>
      s.signUp(email: email, password: 'longenough', displayName: 'Ana');

  group('a new phone', () {
    test('brings everything back', () async {
      final a = await old.launch();
      await a.signInWithGoogle();
      await a.updateProfile(
        (p) => p.copyWith(
          displayName: 'Anita',
          avatarChosen: true,
          placementTaken: true,
          introCompleted: true,
          level: ProficiencyLevel.b1,
        ),
      );
      await a.switchLanguage(LearningLanguage.swedish);
      await play(a, 'sto_central');
      expect(await a.syncNow(), isTrue);

      final b = await fresh.launch();
      expect(await b.signInWithGoogle(), isTrue);
      expect(b.requireProfile.displayName, 'Anita');
      expect(b.language, LearningLanguage.swedish);
      expect(b.progress.hasCompleted('sto_central'), isTrue);
      await b.switchLanguage(LearningLanguage.spanish);
      expect(b.level, ProficiencyLevel.b1);
      expect(b.requireProfile.introCompleted, isTrue);
    });

    test("doesn't start over when the saved copy can't be read", () async {
      final a = await old.launch();
      await a.signInWithGoogle();
      await play(a, 'mad_sol');
      await a.syncNow();

      final b = await fresh.launch();
      server.reachable = false;
      await expectLater(b.signInWithGoogle(), throwsA(isA<AuthFailure>()));
      expect(b.isSignedIn, isFalse);
      server.reachable = true;
      await b.signInWithGoogle();
      expect(b.progress.hasCompleted('mad_sol'), isTrue);
    });

    test('leaves a save from a newer app version alone', () async {
      server.saves['g1'] = '{"version": 99}';
      final b = await fresh.launch();
      await expectLater(b.signInWithGoogle(), throwsA(isA<AuthFailure>()));
      expect(b.isSignedIn, isFalse);
      expect(server.saves['g1'], '{"version": 99}');
    });
  });

  group('an account already on the phone', () {
    test('keeps its progress when its owner signs in with Google', () async {
      final a = await old.launch();
      await signUp(a);
      await play(a, 'mad_sol');
      final id = a.requireProfile.id;
      await a.signOut();

      await a.signInWithGoogle();
      expect(a.requireProfile.id, id);
      expect(a.progress.hasCompleted('mad_sol'), isTrue);
      await a.syncNow();
      expect(server.saves['g1'], contains('mad_sol'));
    });

    test('can connect a Google account with another address', () async {
      final a = await old.launch();
      await signUp(a, email: 'other@example.com');
      await play(a, 'mad_sol');
      expect(a.isSavedOnline, isFalse);
      expect(await a.connectGoogle(), isTrue);
      expect(a.isSavedOnline, isTrue);

      final b = await fresh.launch();
      await b.signInWithGoogle();
      expect(b.progress.hasCompleted('mad_sol'), isTrue);
    });

    test("can't take a Google account another one is using", () async {
      final a = await old.launch();
      await a.signInWithGoogle();
      await a.signOut();
      await signUp(a, email: 'other@example.com');
      await expectLater(a.connectGoogle(), throwsA(isA<AuthFailure>()));
      expect(a.isSavedOnline, isFalse);
      expect(a.requireProfile.email, 'other@example.com');
    });

    test("isn't saved to whoever's Google is signed in", () async {
      final a = await old.launch();
      await signUp(a, email: 'other@example.com');
      await old.cloud.signIn();
      await play(a, 'mad_sol');
      expect(await a.syncNow(), isFalse);
      expect(server.saves, isEmpty);
    });

    test('backing out of the picker changes nothing', () async {
      final a = await old.launch();
      old.cloud.picks = null;
      expect(await a.signInWithGoogle(), isFalse);
      expect(a.isSignedIn, isFalse);
    });
  });

  group('two phones', () {
    test('playing offline on both loses nothing', () async {
      final a = await old.launch();
      final b = await fresh.launch();
      await a.signInWithGoogle();
      await b.signInWithGoogle();
      server.reachable = false;
      await play(a, 'mad_sol', 0.6);
      await play(b, 'mad_sol', 0.9);
      await play(b, 'mad_hotel');
      expect(await a.syncNow(), isFalse);
      server.reachable = true;
      await a.syncNow();
      await b.syncNow();
      await a.syncNow();
      for (final s in [a, b]) {
        expect(s.progress.stations['mad_sol']!.accuracy, 0.9);
        expect(s.progress.hasCompleted('mad_hotel'), isTrue);
      }
    });

    test('a language switch arrives at launch, not mid-screen', () async {
      final a = await old.launch();
      final b = await fresh.launch();
      await a.signInWithGoogle();
      await b.signInWithGoogle();
      await b.syncNow();
      await a.switchLanguage(LearningLanguage.swedish);
      await a.syncNow();

      await b.syncNow();
      expect(b.language, LearningLanguage.spanish);
      final relaunched = await fresh.launch();
      expect(relaunched.language, LearningLanguage.swedish);
    });
  });

  test('launching offline still opens with everything on the phone', () async {
    final a = await old.launch();
    await a.signInWithGoogle();
    await play(a, 'mad_sol');
    server.reachable = false;
    final again = await old.launch();
    expect(again.isLoading, isFalse);
    expect(again.progress.hasCompleted('mad_sol'), isTrue);
  });

  test('deleting the online copy keeps the phone and stops saving', () async {
    final a = await old.launch();
    await a.signInWithGoogle();
    await play(a, 'mad_sol');
    await a.syncNow();
    expect(await a.deleteOnlineCopy(), isTrue);
    expect(server.saves, isEmpty);
    await play(a, 'mad_hotel');
    expect(await a.syncNow(), isFalse);
    expect(server.saves, isEmpty);
    expect(a.progress.hasCompleted('mad_sol'), isTrue);

    // And they can change their mind.
    await a.signOut();
    await a.signInWithGoogle();
    expect(a.progress.hasCompleted('mad_sol'), isTrue);
  });

  group('what is saved', () {
    final profile = UserProfile(
      id: 'u_1',
      email: 'ana@example.com',
      displayName: 'Ana',
      provider: AuthProvider.google,
      language: LearningLanguage.spanish,
      level: ProficiencyLevel.a2,
      createdAt: DateTime(2026),
      cloudUid: 'g1',
    );

    test('leaves out the email address and account ids', () {
      final saved = CloudSave(profile, Progress()).encode();
      expect(saved, isNot(contains('ana@example.com')));
      final fields = (jsonDecode(saved) as Map)['profile'] as Map;
      for (final key in ['id', 'email', 'cloudUid', 'provider', 'createdAt']) {
        expect(fields.containsKey(key), isFalse, reason: key);
      }
    });

    test('merging with itself changes nothing', () {
      final save = CloudSave(
        profile,
        Progress(
          badges: {'b'},
          equipped: {'hat': 'h'},
          choicesChangedAt: DateTime.utc(2026, 5),
        ),
      );
      expect(save.merge(save).encode(), save.encode());
    });

    test('clothes taken off on the newer phone stay off', () {
      final before = CloudSave(
        profile,
        Progress(
          equipped: {'hat': 'h'},
          choicesChangedAt: DateTime.utc(2026, 5),
        ),
      );
      final after = CloudSave(
        profile,
        Progress(choicesChangedAt: DateTime.utc(2026, 6)),
      );
      expect(before.merge(after).progress.equipped, isEmpty);
      expect(after.merge(before).progress.equipped, isEmpty);
    });

    test('nonsense is refused, not treated as empty', () {
      for (final bad in ['', '[]', '{"version":1}', 'x']) {
        expect(
          () => CloudSave.decode(bad, owner: profile),
          throwsFormatException,
          reason: bad,
        );
      }
    });
  });
}
