import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:voxel_lingo/app.dart';
import 'package:voxel_lingo/data/content_repository.dart';
import 'package:voxel_lingo/data/models/user_profile.dart';
import 'package:voxel_lingo/data/progress_repository.dart';
import 'package:voxel_lingo/data/store/memory_store.dart';
import 'package:voxel_lingo/features/conversation/conversation_screen.dart';
import 'package:voxel_lingo/features/onboarding/onboarding_flow.dart';
import 'package:voxel_lingo/features/profile/profile_screen.dart';
import 'package:voxel_lingo/features/settings/settings_screen.dart';
import 'package:voxel_lingo/features/street/street_screen.dart';
import 'package:voxel_lingo/services/auth/local_auth_service.dart';
import 'package:voxel_lingo/services/auth/password_hasher.dart';
import 'package:voxel_lingo/services/cloud/cloud_account.dart';
import 'package:voxel_lingo/services/judging/fuzzy_answer_judge.dart';
import 'package:voxel_lingo/services/service_locator.dart';
import 'package:voxel_lingo/services/speech/speech_provider.dart';
import 'package:voxel_lingo/state/session.dart';
import 'package:voxel_lingo/theme/app_theme.dart';

import 'fake_cloud.dart';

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

/// Every screen, at every size the app will meet: a small phone, a modern
/// phone, a big phone, a tablet and a desktop browser. A layout overflow
/// (the yellow-and-black stripes) or any exception fails the test.
void main() {
  const sizes = <String, Size>{
    'small phone': Size(320, 568),
    'phone': Size(390, 844),
    'large phone': Size(430, 932),
    'tablet': Size(820, 1180),
    'desktop': Size(1440, 900),
  };

  Future<Services> services({
    bool onboarded = true,
    bool avatarChosen = true,
    LearningLanguage language = LearningLanguage.spanish,
    CloudAccount? cloud,
  }) async {
    final store = MemoryStore();
    final auth = LocalAuthService(
      store,
      hasher: const PasswordHasher(iterations: 1000),
    );
    final s = Services.withParts(
      auth: auth,
      content: ContentRepository(),
      progress: KeyValueProgressRepository(store),
      tts: _SilentTts(),
      stt: _NoMic(),
      judge: const FuzzyAnswerJudge(),
      cloud: cloud,
    );
    final profile = await auth.signUpWithEmail(
      email: 'test@example.com',
      password: 'testpassword',
      displayName: 'Tester',
    );
    await auth.saveProfile(
      profile.copyWith(
        language: language,
        avatarChosen: avatarChosen,
        placementTaken: onboarded,
        introCompleted: onboarded,
      ),
    );
    return s;
  }

  // rootBundle caches each load as a Future created inside the test that
  // first asked for it; a later test's fake clock never completes it.
  setUp(rootBundle.clear);

  Future<void> setSize(WidgetTester tester, Size size) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
  }

  /// Hosts [screen] with a signed-in session, as the app would.
  Future<void> host(WidgetTester tester, Services s, Widget screen) async {
    final session = Session(s);
    await tester.runAsync(session.restore);
    await tester.pumpWidget(
      MultiProvider(
        providers: [
          Provider<Services>.value(value: s),
          ChangeNotifierProvider<Session>.value(value: session),
        ],
        child: MaterialApp(theme: AppTheme.build(), home: screen),
      ),
    );
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pump(const Duration(milliseconds: 400));
  }

  for (final entry in sizes.entries) {
    group(entry.key, () {
      testWidgets('sign-in screen fits', (tester) async {
        await setSize(tester, entry.value);
        final store = MemoryStore();
        await tester.pumpWidget(
          VoxelLingoApp(
            services: Services.withParts(
              auth: LocalAuthService(store),
              content: ContentRepository(),
              progress: KeyValueProgressRepository(store),
              tts: _SilentTts(),
              stt: _NoMic(),
              judge: const FuzzyAnswerJudge(),
              cloud: FakeCloud(FakeServer()),
            ),
          ),
        );
        await tester.pump(const Duration(milliseconds: 500));
        expect(find.text('Continue with Google'), findsOneWidget);
        expect(find.text('Voxel Lingo'), findsOneWidget);
        // Switch to sign-up: the extra field must still fit.
        await tester.tap(find.text('Create account'));
        await tester.pump(const Duration(milliseconds: 400));
        expect(find.text('Your name'), findsOneWidget);
        expect(tester.takeException(), isNull);
      });

      for (final course in const [
        (LearningLanguage.spanish, 'Madrid', 'Barcelona'),
        (LearningLanguage.swedish, 'Stockholm', 'Malmö'),
      ]) {
        final (language, hub, locked) = course;
        testWidgets('${language.englishName}: map, city card and street fit', (
          tester,
        ) async {
          await setSize(tester, entry.value);
          final s = await tester.runAsync(() => services(language: language));
          await tester.pumpWidget(VoxelLingoApp(services: s!));
          // Content loads from the asset bundle for real; give it time.
          for (
            var i = 0;
            i < 50 && find.textContaining('Walk into').evaluate().isEmpty;
            i++
          ) {
            await tester.runAsync(
              () => Future<void>.delayed(const Duration(milliseconds: 100)),
            );
            await tester.pump(const Duration(milliseconds: 100));
          }
          expect(find.text(hub), findsWidgets);
          expect(find.textContaining('Walk into'), findsOneWidget);

          // Pick a locked city: the card explains instead of failing.
          await tester.tap(find.text(locked).first);
          await tester.pump(const Duration(milliseconds: 400));
          expect(find.textContaining('Earn the'), findsOneWidget);

          // Into the hub's street.
          await tester.tap(find.text(hub).first);
          await tester.pump(const Duration(milliseconds: 400));
          await tester.tap(find.textContaining('Walk into'));
          for (var i = 0; i < 10; i++) {
            await tester.pump(const Duration(milliseconds: 100));
          }
          expect(find.byType(StreetScreen), findsOneWidget);

          // Walk to the next person by itself.
          final go = find.textContaining('Go to');
          if (go.evaluate().isNotEmpty) {
            await tester.tap(go);
            for (var i = 0; i < 40; i++) {
              await tester.pump(const Duration(milliseconds: 100));
            }
          }
          // Hold to walk, then step back.
          final forward = find.bySemanticsLabel('Hold to walk forward');
          final gesture = await tester.startGesture(tester.getCenter(forward));
          for (var i = 0; i < 10; i++) {
            await tester.pump(const Duration(milliseconds: 100));
          }
          await gesture.up();
          for (var i = 0; i < 10; i++) {
            await tester.pump(const Duration(milliseconds: 100));
          }
          // Switch to first person and back.
          await tester.tap(find.byTooltip('First-person view'));
          await tester.pump(const Duration(milliseconds: 300));
          await tester.tap(find.byTooltip('Third-person view'));
          await tester.pump(const Duration(milliseconds: 300));
          expect(tester.takeException(), isNull);
        });
      }

      testWidgets('conversation fits, with hints and the log', (tester) async {
        await setSize(tester, entry.value);
        final s = await tester.runAsync(services);
        await tester.runAsync(
          () => s!.content.loadLanguage(LearningLanguage.spanish),
        );
        await host(
          tester,
          s!,
          const ConversationScreen(
            conversationId: 'madrid_hotel',
            stationId: 'madrid_hotel',
          ),
        );
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 200)),
        );
        for (var i = 0; i < 5; i++) {
          await tester.pump(const Duration(milliseconds: 200));
        }
        expect(find.byType(ConversationScreen), findsOneWidget);
        await tester.tap(find.text('Hint'));
        await tester.pump(const Duration(milliseconds: 400));
        await tester.tap(find.text('Conversation so far'));
        for (var i = 0; i < 4; i++) {
          await tester.pump(const Duration(milliseconds: 150));
        }
        expect(find.text('So far'), findsOneWidget);
        expect(tester.takeException(), isNull);
      });

      testWidgets('intro conversation (no station) fits', (tester) async {
        await setSize(tester, entry.value);
        final s = await tester.runAsync(services);
        await tester.runAsync(
          () => s!.content.loadLanguage(LearningLanguage.spanish),
        );
        await host(
          tester,
          s!,
          const ConversationScreen(conversationId: 'intro_basics'),
        );
        for (var i = 0; i < 5; i++) {
          await tester.pump(const Duration(milliseconds: 200));
        }
        expect(tester.takeException(), isNull);
      });

      testWidgets('onboarding: language and character steps fit', (
        tester,
      ) async {
        await setSize(tester, entry.value);
        final s = await tester.runAsync(
          () => services(onboarded: false, avatarChosen: false),
        );
        await host(tester, s!, const OnboardingFlow());
        expect(find.text('What are you here to speak?'), findsOneWidget);
        await tester.tap(find.text('Spanish'));
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 200)),
        );
        for (var i = 0; i < 5; i++) {
          await tester.pump(const Duration(milliseconds: 150));
        }
        expect(find.text('Make your character'), findsOneWidget);
        await tester.tap(find.text('Feminine'));
        await tester.pump(const Duration(milliseconds: 300));
        expect(tester.takeException(), isNull);
      });

      testWidgets('Swedish conversation fits, with hints and the log', (
        tester,
      ) async {
        await setSize(tester, entry.value);
        final s = await tester.runAsync(
          () => services(language: LearningLanguage.swedish),
        );
        await tester.runAsync(
          () => s!.content.loadLanguage(LearningLanguage.swedish),
        );
        await host(
          tester,
          s!,
          const ConversationScreen(
            conversationId: 'sto_hotel',
            stationId: 'sto_hotel',
          ),
        );
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 200)),
        );
        for (var i = 0; i < 5; i++) {
          await tester.pump(const Duration(milliseconds: 200));
        }
        expect(find.byType(ConversationScreen), findsOneWidget);
        await tester.tap(find.text('Hint'));
        await tester.pump(const Duration(milliseconds: 400));
        await tester.tap(find.text('Conversation so far'));
        for (var i = 0; i < 4; i++) {
          await tester.pump(const Duration(milliseconds: 150));
        }
        expect(find.text('So far'), findsOneWidget);
        expect(tester.takeException(), isNull);
      });

      testWidgets('Swedish intro and beginner check fit', (tester) async {
        await setSize(tester, entry.value);
        final s = await tester.runAsync(
          () => services(onboarded: false, language: LearningLanguage.swedish),
        );
        await host(tester, s!, const OnboardingFlow());
        // Linnea offers the Swedish placement check.
        expect(find.text('Where should we start?'), findsOneWidget);
        await tester.tap(find.text('Take the quick check'));
        for (var i = 0; i < 6; i++) {
          await tester.pump(const Duration(milliseconds: 150));
        }
        expect(find.textContaining('God morgon'), findsWidgets);
        expect(tester.takeException(), isNull);

        await host(
          tester,
          s,
          const ConversationScreen(conversationId: 'sv_intro_basics'),
        );
        for (var i = 0; i < 5; i++) {
          await tester.pump(const Duration(milliseconds: 200));
        }
        expect(tester.takeException(), isNull);
      });

      testWidgets('language pickers offer Swedish and hold German back', (
        tester,
      ) async {
        await setSize(tester, entry.value);
        final s = await tester.runAsync(
          () => services(onboarded: false, avatarChosen: false),
        );
        await host(tester, s!, const OnboardingFlow());
        expect(find.text('Swedish'), findsOneWidget);
        expect(find.textContaining('Coming soon'), findsOneWidget);
        // German does nothing when tapped.
        await tester.tap(find.text('German'));
        await tester.pump(const Duration(milliseconds: 300));
        expect(find.text('What are you here to speak?'), findsOneWidget);
        await tester.tap(find.text('Swedish'));
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 200)),
        );
        for (var i = 0; i < 5; i++) {
          await tester.pump(const Duration(milliseconds: 150));
        }
        expect(find.text('Make your character'), findsOneWidget);
        expect(tester.takeException(), isNull);
      });

      testWidgets('profile and settings fit', (tester) async {
        await setSize(tester, entry.value);
        final s = await tester.runAsync(services);
        await host(tester, s!, const ProfileScreen());
        expect(find.text('Tester'), findsOneWidget);
        await tester.scrollUntilVisible(find.text('Sign out'), 300);
        expect(find.text('Sign out'), findsOneWidget);
        await host(tester, s, const SettingsScreen());
        expect(find.text('Speaking speed'), findsOneWidget);
        await tester.drag(find.byType(Slider), const Offset(60, 0));
        await tester.pump(const Duration(milliseconds: 200));
        // Without Firebase set up, nothing offers what can't work.
        expect(find.text('Connect Google', skipOffstage: false), findsNothing);
        expect(tester.takeException(), isNull);
      });

      testWidgets('connecting Google and deleting the online copy fit', (
        tester,
      ) async {
        await setSize(tester, entry.value);
        final server = FakeServer();
        final cloud = FakeCloud(
          server,
          picks: const CloudUser(
            uid: 'g1',
            email: 'a.rather.long.address.indeed@example-university.com',
            displayName: 'Tester',
          ),
        );
        final s = await tester.runAsync(() => services(cloud: cloud));
        await host(tester, s!, const SettingsScreen());
        Future<void> press(String label) async {
          await tester.scrollUntilVisible(
            find.text(label),
            200,
            scrollable: find.byType(Scrollable).first,
          );
          await tester.pumpAndSettle();
          await tester.tap(find.text(label));
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);
        }

        await press('Connect Google');
        expect(find.text('Saved online'), findsOneWidget);
        expect(server.saves, hasLength(1));
        await press('Delete online copy');
        await press('Delete');
        expect(find.text('Only on this phone'), findsOneWidget);
        expect(server.saves, isEmpty);
      });
    });
  }
}
