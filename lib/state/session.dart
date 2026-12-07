import 'package:flutter/foundation.dart';

import '../data/models/avatar.dart';
import '../data/models/progress.dart';
import '../data/models/user_profile.dart';
import '../data/models/world.dart';
import '../services/placement_scorer.dart';
import '../services/progression_service.dart';
import '../services/service_locator.dart';

/// The signed-in user, their progress, and their settings.
///
/// One notifier for all of it: these three things change together (finishing a
/// station updates progress and may change the profile), and splitting them
/// would mean coordinating writes across notifiers for no benefit at this
/// size.
class Session extends ChangeNotifier {
  Session(this.services) : progression = ProgressionService(services.content);

  final Services services;
  final ProgressionService progression;

  UserProfile? _profile;
  Progress _progress = Progress();
  bool _loading = true;

  UserProfile? get profile => _profile;

  /// Convenience for screens that only run when signed in.
  UserProfile get requireProfile => _profile!;

  Progress get progress => _progress;

  bool get isLoading => _loading;

  bool get isSignedIn => _profile != null;

  AppSettings get settings => _profile?.settings ?? const AppSettings();

  /// The player's character. Safe before sign-in, so backgrounds and previews
  /// can render a default.
  AvatarConfig get avatar => _profile?.avatar ?? const AvatarConfig();

  /// Sprite keys of everything currently worn, in draw order.
  List<String> get equippedSprites => [
    for (final id in _progress.equipped.values)
      if (services.content.cosmetic(id) != null)
        services.content.cosmetic(id)!.sprite,
  ];

  LearningLanguage get language =>
      _profile?.language ?? LearningLanguage.spanish;

  ProficiencyLevel get level => _profile?.level ?? ProficiencyLevel.beginner;

  WorldDef get world => services.content.world(language);

  /// Called once at startup.
  Future<void> restore() async {
    _loading = true;
    notifyListeners();
    final restored = await services.auth.restoreSession();
    if (restored != null) {
      await _adopt(restored);
    }
    _loading = false;
    notifyListeners();
  }

  Future<void> signUp({
    required String email,
    required String password,
    required String displayName,
  }) async {
    final profile = await services.auth.signUpWithEmail(
      email: email,
      password: password,
      displayName: displayName,
    );
    await _adopt(profile);
    notifyListeners();
  }

  Future<void> signIn({required String email, required String password}) async {
    final profile = await services.auth.signInWithEmail(
      email: email,
      password: password,
    );
    await _adopt(profile);
    notifyListeners();
  }

  Future<void> signInWithProvider(AuthProvider provider) async {
    final profile = await services.auth.signInWithProvider(provider);
    await _adopt(profile);
    notifyListeners();
  }

  Future<void> signOut() async {
    await services.auth.signOut();
    _profile = null;
    _progress = Progress();
    notifyListeners();
  }

  /// Applies a change to the profile and persists it.
  Future<void> updateProfile(UserProfile Function(UserProfile) change) async {
    final current = _profile;
    if (current == null) return;
    final updated = change(current);
    _profile = updated;
    await services.auth.saveProfile(updated);

    // Switching language needs that language's content in memory.
    if (updated.language != current.language) {
      await services.content.loadLanguage(updated.language);
    }
    notifyListeners();
  }

  /// Moves the learner to another language.
  ///
  /// Each language keeps its own level, beginner test and first conversation:
  /// the current language's are parked in the progress document and the new
  /// one's brought back. A language never studied before starts fresh, so the
  /// router sends the learner through its placement check and intro.
  Future<void> switchLanguage(LearningLanguage language) async {
    final current = _profile;
    if (current == null || current.language == language) return;
    if (!language.isAvailable) {
      throw StateError('${language.englishName} has no content yet.');
    }
    // Load first: if the content is missing, nothing has changed yet.
    await services.content.loadLanguage(language);

    _progress.languages[current.language.code] = LanguageState(
      level: current.level,
      placementTaken: current.placementTaken,
      introCompleted: current.introCompleted,
      placement: _progress.placement,
    );
    final saved = _progress.languages.remove(language.code);
    _progress.placement = saved?.placement;
    await services.progress.save(current.id, _progress);

    await updateProfile(
      (p) => p.copyWith(
        language: language,
        level: saved?.level ?? ProficiencyLevel.beginner,
        placementTaken: saved?.placementTaken ?? false,
        introCompleted: saved?.introCompleted ?? false,
      ),
    );
  }

  /// Badges earned in the language being studied now.
  int get badgeCount => services.content
      .badgesFor(language)
      .where((b) => _progress.hasBadge(b.id))
      .length;

  Future<void> updateSettings(AppSettings Function(AppSettings) change) {
    return updateProfile((p) => p.copyWith(settings: change(p.settings)));
  }

  /// Stores a placement result: the level on the profile (where pacing reads
  /// it) and the band breakdown in the progress document (where everything
  /// else the learner has done lives). The speaking-speed default follows
  /// the level, as it always has; the learner can still move the slider.
  Future<void> recordPlacement(PlacementOutcome outcome) async {
    final profile = _profile;
    if (profile == null) return;

    _progress.placement = PlacementRecord(
      level: outcome.level,
      score: outcome.score,
      bands: {for (final e in outcome.bands.entries) e.key.id: e.value},
      takenAt: DateTime.now(),
    );
    await services.progress.save(profile.id, _progress);

    await updateProfile(
      (p) => p.copyWith(
        level: outcome.level,
        placementTaken: true,
        settings: p.settings.copyWith(
          speechPace: outcome.level.defaultSpeechPace,
        ),
      ),
    );
  }

  /// Records a finished conversation and returns whatever it unlocked.
  Future<ProgressionReward> completeStation({
    required String stationId,
    required double accuracy,
    required int turnsTaken,
    String? awardedCosmeticId,
  }) async {
    final profile = _profile;
    if (profile == null) return const ProgressionReward();

    final reward = progression.applyStationResult(
      progress: _progress,
      world: world,
      result: StationResult(
        stationId: stationId,
        accuracy: accuracy,
        turnsTaken: turnsTaken,
        completedAt: DateTime.now(),
      ),
      awardedCosmeticId: awardedCosmeticId,
    );

    await services.progress.save(profile.id, _progress);
    notifyListeners();
    return reward;
  }

  Future<void> equip(String slotId, String? cosmeticId) async {
    final profile = _profile;
    if (profile == null) return;
    if (cosmeticId == null) {
      _progress.equipped.remove(slotId);
    } else {
      _progress.equipped[slotId] = cosmeticId;
    }
    await services.progress.save(profile.id, _progress);
    notifyListeners();
  }

  Future<void> _adopt(UserProfile profile) async {
    _profile = profile;
    _progress = await services.progress.load(profile.id);
    await services.content.loadLanguage(profile.language);
  }
}
