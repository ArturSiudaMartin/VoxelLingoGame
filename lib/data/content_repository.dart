import 'dart:convert';

import 'package:flutter/services.dart';

import 'models/dialogue.dart';
import 'models/exam.dart';
import 'models/rewards.dart';
import 'models/user_profile.dart';
import 'models/world.dart';
import '../services/judging/text_normalizer.dart';

/// Loads all authored content from bundled JSON.
///
/// Layout, and the reason it looks like this:
///
///   assets/content/common/badges.json      language-independent rewards
///   assets/content/common/cosmetics.json
///   assets/content/<code>/world.json       cities, NPCs, stations
///   assets/content/<code>/exam.json        placement bank
///   assets/content/<code>/manifest.json    list of conversation files
///   assets/content/<code>/conversations/*.json
///
/// Adding a language (Swedish was added this way) is copying the `es` folder, translating the strings, and
/// adding `de` to [LearningLanguage] — no code changes here. The manifest
/// exists because an app can't list an asset directory at runtime.
class ContentRepository {
  ContentRepository({AssetBundle? bundle}) : _bundle = bundle ?? rootBundle;

  final AssetBundle _bundle;

  final Map<String, WorldDef> _worlds = {};
  final Map<String, ExamBank> _exams = {};
  final Map<String, Map<String, Conversation>> _conversations = {};

  /// language code -> normalised word -> English. Backs the tap-a-word
  /// translations in the conversation chat log.
  final Map<String, Map<String, String>> _glossaries = {};

  List<BadgeDef> _badges = const [];
  Map<String, CosmeticItem> _cosmetics = const {};
  bool _commonLoaded = false;

  /// Every badge in every language. Most screens want [badgesFor].
  List<BadgeDef> get badges => _badges;

  /// The badges of one language's course, in authored order.
  List<BadgeDef> badgesFor(LearningLanguage language) => [
    for (final b in _badges)
      if (b.belongsTo(language.code)) b,
  ];

  Map<String, CosmeticItem> get cosmetics => _cosmetics;

  BadgeDef? badge(String id) {
    for (final b in _badges) {
      if (b.id == id) return b;
    }
    return null;
  }

  CosmeticItem? cosmetic(String id) => _cosmetics[id];

  /// Loads everything for one language. Cheap enough (a few hundred KB of
  /// JSON) to do eagerly at startup rather than lazily per screen.
  Future<void> loadLanguage(LearningLanguage language) async {
    await _loadCommon();
    final code = language.code;
    if (_worlds.containsKey(code)) return;

    _worlds[code] = WorldDef.fromJson(
      await _readJson('content/$code/world.json'),
    );
    _exams[code] = ExamBank.fromJson(
      await _readJson('content/$code/exam.json'),
    );

    final manifest = await _readJson('content/$code/manifest.json');
    final files = ((manifest['conversations'] as List?) ?? []).cast<String>();
    final loaded = <String, Conversation>{};
    for (final file in files) {
      final json = await _readJson('content/$code/conversations/$file');
      final conversation = Conversation.fromJson(json);
      loaded[conversation.id] = conversation;
    }
    _conversations[code] = loaded;

    final glossary = await _readJson('content/$code/glossary.json');
    _glossaries[code] =
        ((glossary['words'] as Map?)?.cast<String, dynamic>() ?? {}).map(
          (word, english) => MapEntry(word, english as String),
        );
  }

  /// English for a single word, or null if it isn't in the glossary.
  ///
  /// [word] is matched after normalisation, so punctuation and accents on the
  /// tapped word don't matter.
  String? translate(LearningLanguage language, String word) {
    final key = TextNormalizer.normalize(word);
    if (key.isEmpty) return null;
    return _glossaries[language.code]?[key];
  }

  Map<String, String> glossary(LearningLanguage language) =>
      _glossaries[language.code] ?? const {};

  WorldDef world(LearningLanguage language) {
    final world = _worlds[language.code];
    if (world == null) {
      throw StateError(
        'World for ${language.code} not loaded. '
        'Call loadLanguage() first.',
      );
    }
    return world;
  }

  ExamBank exam(LearningLanguage language) {
    final bank = _exams[language.code];
    if (bank == null) {
      throw StateError('Exam bank for ${language.code} not loaded.');
    }
    return bank;
  }

  Conversation? conversation(LearningLanguage language, String id) =>
      _conversations[language.code]?[id];

  /// The highest band any of this language's conversations is pitched at:
  /// how far the authored course goes.
  ProficiencyLevel courseCeiling(LearningLanguage language) {
    var ceiling = ProficiencyLevel.a1;
    for (final conversation
        in _conversations[language.code]?.values ?? const <Conversation>[]) {
      if (conversation.level.index > ceiling.index) {
        ceiling = conversation.level;
      }
    }
    return ceiling;
  }

  Future<void> _loadCommon() async {
    if (_commonLoaded) return;
    final badgeJson = await _readJson('content/common/badges.json');
    _badges = ((badgeJson['badges'] as List?) ?? [])
        .map((e) => BadgeDef.fromJson((e as Map).cast<String, dynamic>()))
        .toList();

    final cosmeticJson = await _readJson('content/common/cosmetics.json');
    final items = ((cosmeticJson['items'] as List?) ?? []).map(
      (e) => CosmeticItem.fromJson((e as Map).cast<String, dynamic>()),
    );
    _cosmetics = {for (final item in items) item.id: item};
    _commonLoaded = true;
  }

  Future<Map<String, dynamic>> _readJson(String path) async {
    final raw = await _bundle.loadString('assets/$path');
    return (jsonDecode(raw) as Map).cast<String, dynamic>();
  }
}
