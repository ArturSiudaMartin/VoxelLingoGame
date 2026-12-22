import 'dart:convert';

import '../../data/models/progress.dart';
import '../../data/models/user_profile.dart';

/// Everything about a learner that follows them to a new phone.
///
/// The email address and what was said in conversations are left out on
/// purpose: neither is needed to carry on, so neither leaves the phone.
class CloudSave {
  const CloudSave(this.profile, this.progress);

  final UserProfile profile;
  final Progress progress;

  static const _version = 1;
  static const _identity = ['id', 'email', 'provider', 'cloudUid', 'createdAt'];

  String encode() => jsonEncode({
    'version': _version,
    'profile': profile.toJson()..removeWhere((k, _) => _identity.contains(k)),
    'progress': progress.toJson(),
  });

  /// Reads a saved document as [owner]'s. Throws [FormatException] for one
  /// this version can't read, which must then be left alone, not replaced.
  factory CloudSave.decode(String saved, {required UserProfile owner}) {
    try {
      final json = (jsonDecode(saved) as Map).cast<String, dynamic>();
      if (json['version'] != _version) {
        throw const FormatException('Saved by a newer version of the app');
      }
      final identity = owner.toJson()
        ..removeWhere((k, _) => !_identity.contains(k));
      return CloudSave(
        UserProfile.fromJson({...json['profile'] as Map, ...identity}),
        Progress.fromJson((json['progress'] as Map).cast<String, dynamic>()),
      );
    } on TypeError {
      throw const FormatException('Not a saved game');
    }
  }

  /// Combines two copies so that nothing earned on either is lost.
  ///
  /// Stations, badges and clothes add up. Things that can only be one way,
  /// such as the language, the character and the settings, come from the copy
  /// that changed them last, or from this one if [preferMine].
  CloudSave merge(CloudSave other, {bool preferMine = false}) {
    final mine = progress.choicesChangedAt;
    final theirs = other.progress.choicesChangedAt;
    final otherIsNewer =
        !preferMine && theirs != null && (mine == null || theirs.isAfter(mine));
    final (newer, older) = otherIsNewer ? (other, this) : (this, other);

    final languages = older._allLanguages;
    newer._allLanguages.forEach((code, state) {
      final before = languages[code];
      languages[code] = before == null ? state : _mergeLanguage(state, before);
    });
    final current = languages.remove(newer.profile.language.code)!;

    final stations = {...older.progress.stations};
    newer.progress.stations.forEach((id, result) {
      final before = stations[id];
      stations[id] = before == null ? result : _mergeStation(result, before);
    });

    return CloudSave(
      profile.copyWith(
        displayName: newer.profile.displayName,
        settings: newer.profile.settings,
        avatar: newer.profile.avatarChosen || !older.profile.avatarChosen
            ? newer.profile.avatar
            : older.profile.avatar,
        avatarChosen: newer.profile.avatarChosen || older.profile.avatarChosen,
        language: newer.profile.language,
        level: current.level,
        placementTaken: current.placementTaken,
        introCompleted: current.introCompleted,
      ),
      Progress(
        stations: stations,
        badges: {...older.progress.badges, ...newer.progress.badges},
        cosmetics: {...older.progress.cosmetics, ...newer.progress.cosmetics},
        equipped: {...newer.progress.equipped},
        languages: languages,
        placement: current.placement,
        choicesChangedAt: newer.progress.choicesChangedAt,
      ),
    );
  }

  /// The language being studied now, back alongside the parked ones.
  Map<String, LanguageState> get _allLanguages => {
    ...progress.languages,
    profile.language.code: LanguageState(
      level: profile.level,
      placementTaken: profile.placementTaken,
      introCompleted: profile.introCompleted,
      placement: progress.placement,
    ),
  };

  static LanguageState _mergeLanguage(
    LanguageState newer,
    LanguageState older,
  ) {
    // A language only just started on one phone has nothing to say about the
    // level reached on the other.
    final source = newer.placementTaken || !older.placementTaken
        ? newer
        : older;
    return LanguageState(
      level: source.level,
      placement: source.placement,
      placementTaken: source.placementTaken,
      introCompleted: newer.introCompleted || older.introCompleted,
    );
  }

  static StationResult _mergeStation(StationResult a, StationResult b) {
    final best = b.accuracy > a.accuracy ? b : a;
    return StationResult(
      stationId: best.stationId,
      accuracy: best.accuracy,
      turnsTaken: best.turnsTaken,
      completedAt: a.completedAt.isAfter(b.completedAt)
          ? a.completedAt
          : b.completedAt,
    );
  }
}
