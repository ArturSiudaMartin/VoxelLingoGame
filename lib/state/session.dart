import 'dart:async';

import 'package:flutter/foundation.dart';

import '../data/models/avatar.dart';
import '../data/models/progress.dart';
import '../data/models/user_profile.dart';
import '../data/models/world.dart';
import '../services/auth/auth_service.dart';
import '../services/cloud/cloud_save.dart';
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
      // Pick up what another phone did, but don't hold up a slow or offline
      // start for it: after this, a late answer only adds progress.
      if (isSavedOnline) {
        await syncNow().timeout(
          const Duration(seconds: 2),
          onTimeout: () => false,
        );
      }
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

  /// Whether progress is being saved to the Google account it's tied to. An
  /// account opened with its password isn't, until Google is connected again.
  bool get isSavedOnline {
    final uid = _profile?.cloudUid;
    return uid != null && services.cloud?.current?.uid == uid;
  }

  /// Signs in with Google and brings back anything saved online. Returns
  /// false if the person backs out of Google's account picker.
  Future<bool> signInWithGoogle() async {
    final cloud = services.cloud!;
    final user = await cloud.signIn();
    if (user == null) return false;
    try {
      // Read first: if it can't be reached, stop here rather than start
      // someone who has progress saved from the beginning.
      final saved = await cloud.read();
      final profile = await services.auth.signInWithCloudUser(user);
      final progress = await services.progress.load(profile.id);
      if (saved != null) {
        final mine = CloudSave(profile, progress);
        await _store(mine.merge(CloudSave.decode(saved, owner: profile)));
      }
      await _adopt((await services.auth.restoreSession())!);
    } catch (e) {
      await cloud.signOut();
      await services.auth.signOut();
      throw _readable(e);
    }
    notifyListeners();
    unawaited(syncNow());
    return true;
  }

  /// Ties the account in use to a Google account, keeping its progress.
  /// Returns false if the person backs out.
  Future<bool> connectGoogle() async {
    final cloud = services.cloud!;
    final profile = requireProfile;
    final user = await cloud.signIn();
    if (user == null) return false;
    try {
      if (profile.cloudUid != null && profile.cloudUid != user.uid) {
        throw const AuthFailure(
          'This account is connected to a different Google account.',
        );
      }
      final linked = await services.auth.setCloudUid(profile, user.uid);
      _profile = requireProfile.withCloudUid(linked.cloudUid);
      if (!await syncNow()) {
        throw const AuthFailure(
          "Connected, but your progress isn't saved yet. It will be the next time you're online.",
        );
      }
    } catch (e) {
      if (!isSavedOnline) await cloud.signOut();
      throw _readable(e);
    } finally {
      notifyListeners();
    }
    return true;
  }

  /// Deletes what's saved online. Everything on this phone stays. Returns
  /// false if the person backs out.
  Future<bool> deleteOnlineCopy() async {
    _syncTimer?.cancel();
    await _syncing;
    if (!await services.cloud!.delete()) return false;
    await services.auth.setCloudUid(requireProfile, null);
    _profile = requireProfile.withCloudUid(null);
    notifyListeners();
    return true;
  }

  Timer? _syncTimer;
  Future<bool>? _syncing;

  /// Combines this phone's progress with what's saved online, both ways.
  /// Returns false if it couldn't; the next change or launch tries again.
  Future<bool> syncNow() async {
    _syncTimer?.cancel();
    // One at a time, and always with the latest progress.
    while (_syncing != null) {
      await _syncing;
    }
    if (!isSavedOnline) return false;
    final running = _sync();
    _syncing = running;
    try {
      return await running;
    } finally {
      _syncing = null;
    }
  }

  Future<bool> _sync() async {
    final userId = requireProfile.id;
    try {
      CloudSave? online;
      await services.cloud!.update((saved) {
        final mine = CloudSave(requireProfile, _progress);
        online = saved == null
            ? null
            : CloudSave.decode(saved, owner: requireProfile);
        return (online == null ? mine : mine.merge(online!)).encode();
      });
      // Signed out, or someone else signed in, while waiting.
      if (_profile?.id != userId) return false;
      if (online != null) {
        // Changing language or character under an open screen would be
        // startling, so those wait for the next launch.
        final merged = CloudSave(
          requireProfile,
          _progress,
        ).merge(online!, preferMine: !_loading);
        final language = requireProfile.language;
        if (merged.profile.language != language) {
          await services.content.loadLanguage(merged.profile.language);
        }
        _profile = merged.profile;
        _progress = merged.progress;
        await _store(merged);
        notifyListeners();
      }
      return true;
    } catch (e) {
      if (kDebugMode) debugPrint('Sync failed: $e');
      return false;
    }
  }

  Future<void> _store(CloudSave save) async {
    await services.auth.saveProfile(save.profile);
    await services.progress.save(save.profile.id, save.progress);
  }

  /// Several things often change at once, so saving online waits for a pause.
  void _syncSoon() {
    if (!isSavedOnline) return;
    _syncTimer?.cancel();
    _syncTimer = Timer(const Duration(seconds: 2), syncNow);
  }

  static AuthFailure _readable(Object error) => switch (error) {
    AuthFailure() => error,
    FormatException() => const AuthFailure(
      'Your saved progress needs a newer version of the app. Update it, then try again.',
    ),
    _ => const AuthFailure('Something went wrong. Please try again.'),
  };

  Future<void> _saveProgress({bool choice = false}) async {
    if (choice) _progress.choicesChangedAt = DateTime.now();
    await services.progress.save(requireProfile.id, _progress);
    _syncSoon();
  }

  @override
  void dispose() {
    _syncTimer?.cancel();
    super.dispose();
  }

  Future<void> signOut() async {
    if (isSavedOnline) {
      await syncNow().timeout(
        const Duration(seconds: 3),
        onTimeout: () => false,
      );
    }
    _syncTimer?.cancel();
    await services.cloud?.signOut();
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
    await _saveProgress(choice: true);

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
    await _saveProgress(choice: true);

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
    await _saveProgress(choice: true);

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

    await _saveProgress();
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
    await _saveProgress(choice: true);
    notifyListeners();
  }

  Future<void> _adopt(UserProfile profile) async {
    _profile = profile;
    _progress = await services.progress.load(profile.id);
    await services.content.loadLanguage(profile.language);
  }
}
