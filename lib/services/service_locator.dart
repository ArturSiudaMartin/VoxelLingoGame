import 'dart:io' show Platform;

import 'package:flutter/foundation.dart';

import '../data/content_repository.dart';
import '../data/conversation_history.dart';
import '../data/progress_repository.dart';
import '../data/sql_progress_repository.dart';
import '../data/store/app_database.dart';
import '../data/store/memory_store.dart';
import 'auth/auth_service.dart';
import 'auth/local_auth_service.dart';
import 'auth/sql_auth_service.dart';
import 'cloud/cloud_account.dart';
import 'cloud/firebase_cloud_account.dart';
import 'judging/answer_judge.dart';
import 'judging/fuzzy_answer_judge.dart';
import 'speech/device_stt_provider.dart';
import 'speech/device_tts_provider.dart';
import 'speech/speech_provider.dart';
import 'update/app_updater.dart';
import 'update/update_config.dart';

/// Every swappable piece of the app is constructed here, once.
///
/// This is the file to edit when you want to change a provider:
///   * online accounts    -> replace `FirebaseCloudAccount`
///   * Google Cloud speech-> replace the two device providers
///   * LLM judging        -> replace `FuzzyAnswerJudge` with `LlmAnswerJudge`
///
/// Plain constructor injection rather than a DI package: with this few
/// dependencies, a registry would be more machinery than it saves.
class Services {
  Services._({
    required this.auth,
    required this.content,
    required this.progress,
    required this.tts,
    required this.stt,
    required this.judge,
    this.database,
    this.history,
    this.updater,
    this.cloud,
  });

  final AuthService auth;
  final ContentRepository content;
  final ProgressRepository progress;
  final TextToSpeechProvider tts;
  final SpeechToTextProvider stt;
  final AnswerJudge judge;

  /// Null on web, where sqflite has no implementation.
  final AppDatabase? database;

  /// Saved conversation transcripts. Null on web for the same reason.
  final ConversationHistoryRepository? history;

  /// In-app updates. Android only: the web reloads itself, and iOS installs
  /// only through the App Store.
  final AppUpdater? updater;

  /// Google sign-in and progress saved online. Android only for now, and null
  /// until `cloud_config.dart` is filled in.
  final CloudAccount? cloud;

  /// Builds a bundle from explicitly supplied parts.
  ///
  /// Used by tests to run the real screens against fake speech and a
  /// throwaway database. Production code should call [boot].
  factory Services.withParts({
    required AuthService auth,
    required ContentRepository content,
    required ProgressRepository progress,
    required TextToSpeechProvider tts,
    required SpeechToTextProvider stt,
    required AnswerJudge judge,
    AppDatabase? database,
    AppUpdater? updater,
    CloudAccount? cloud,
  }) {
    return Services._(
      cloud: cloud,
      updater: updater,
      history: database == null ? null : ConversationHistoryRepository(database),
      auth: auth,
      content: content,
      progress: progress,
      tts: tts,
      stt: stt,
      judge: judge,
      database: database,
    );
  }

  static Future<Services> boot() async {
    final tts = DeviceTtsProvider();
    await tts.init();

    // Not awaited on purpose: initialising the recogniser triggers the
    // microphone permission prompt, and we don't want that on the splash
    // screen. It's initialised on first use inside the conversation screen.
    final stt = DeviceSttProvider();

    final content = ContentRepository();

    late final AuthService auth;
    late final ProgressRepository progress;
    AppDatabase? database;
    ConversationHistoryRepository? history;

    if (kIsWeb) {
      // sqflite has no web implementation. Accounts therefore last only for
      // the tab's lifetime — fine for a quick look in Chrome, and the reason
      // Android is the real target.
      final store = MemoryStore();
      await store.init();
      auth = LocalAuthService(store);
      progress = KeyValueProgressRepository(store);
    } else {
      database = AppDatabase();
      await database.open();
      auth = SqlAuthService(database);
      progress = SqlProgressRepository(database);
      history = ConversationHistoryRepository(database);
    }

    return Services._(
      auth: auth,
      content: content,
      progress: progress,
      tts: tts,
      stt: stt,
      judge: const FuzzyAnswerJudge(),
      database: database,
      history: history,
      updater: !kIsWeb && Platform.isAndroid
          ? AppUpdater(
              feed: GithubReleaseFeed(releasesRepository),
              platform: AndroidUpdatePlatform(),
            )
          : null,
      cloud: !kIsWeb && Platform.isAndroid
          ? await FirebaseCloudAccount.start()
          : null,
    );
  }
}
