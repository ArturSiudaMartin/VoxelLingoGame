import 'user_profile.dart';

/// How well a station went. Completion alone unlocks the next thing (per the
/// brief) — stars are recognition layered on top, never a gate.
enum StationRank {
  completed(0),
  good(1), // >= 75%
  great(2), // >= 90%
  perfect(3); // 100%

  const StationRank(this.stars);

  final int stars;

  static StationRank fromAccuracy(double accuracy) {
    if (accuracy >= 0.999) return StationRank.perfect;
    if (accuracy >= 0.90) return StationRank.great;
    if (accuracy >= 0.75) return StationRank.good;
    return StationRank.completed;
  }
}

class StationResult {
  const StationResult({
    required this.stationId,
    required this.accuracy,
    required this.turnsTaken,
    required this.completedAt,
  });

  final String stationId;

  /// Mean per-turn match score across the conversation, 0..1.
  final double accuracy;
  final int turnsTaken;
  final DateTime completedAt;

  StationRank get rank => StationRank.fromAccuracy(accuracy);

  Map<String, dynamic> toJson() => {
    'stationId': stationId,
    'accuracy': accuracy,
    'turnsTaken': turnsTaken,
    'completedAt': completedAt.toIso8601String(),
  };

  factory StationResult.fromJson(Map<String, dynamic> j) => StationResult(
    stationId: j['stationId'] as String,
    accuracy: (j['accuracy'] as num?)?.toDouble() ?? 0,
    turnsTaken: (j['turnsTaken'] as num?)?.toInt() ?? 0,
    completedAt:
        DateTime.tryParse(j['completedAt'] as String? ?? '') ?? DateTime.now(),
  );
}

/// How the placement exam went, kept with the rest of the game state.
///
/// The level itself also lives on the profile (it's what pacing reads), but
/// the per-band breakdown is progress — the first thing the learner did —
/// and travels with the progress document.
class PlacementRecord {
  const PlacementRecord({
    required this.level,
    required this.score,
    required this.bands,
    required this.takenAt,
  });

  final ProficiencyLevel level;

  /// Weighted fraction correct overall, 0..1.
  final double score;

  /// Band id (`a1`, `a2`...) -> fraction correct in that band.
  final Map<String, double> bands;
  final DateTime takenAt;

  Map<String, dynamic> toJson() => {
    'level': level.id,
    'score': score,
    'bands': bands,
    'takenAt': takenAt.toIso8601String(),
  };

  factory PlacementRecord.fromJson(Map<String, dynamic> j) => PlacementRecord(
    level: ProficiencyLevel.fromId(j['level'] as String?),
    score: (j['score'] as num?)?.toDouble() ?? 0,
    bands: ((j['bands'] as Map?)?.cast<String, dynamic>() ?? {}).map(
      (k, v) => MapEntry(k, (v as num).toDouble()),
    ),
    takenAt: DateTime.tryParse(j['takenAt'] as String? ?? '') ?? DateTime.now(),
  );
}

/// Where the learner stands in one language: what the placement check said
/// and whether they've done that language's first conversation.
///
/// The profile carries these for the language being studied right now (it's
/// what pacing and routing read). Switching language parks the current
/// values here and brings the other language's back, so Spanish and Swedish
/// each keep their own level and their own beginner test.
class LanguageState {
  const LanguageState({
    required this.level,
    required this.placementTaken,
    required this.introCompleted,
    this.placement,
  });

  final ProficiencyLevel level;
  final bool placementTaken;
  final bool introCompleted;
  final PlacementRecord? placement;

  Map<String, dynamic> toJson() => {
    'level': level.id,
    'placementTaken': placementTaken,
    'introCompleted': introCompleted,
    if (placement != null) 'placement': placement!.toJson(),
  };

  factory LanguageState.fromJson(Map<String, dynamic> j) => LanguageState(
    level: ProficiencyLevel.fromId(j['level'] as String?),
    placementTaken: j['placementTaken'] as bool? ?? false,
    introCompleted: j['introCompleted'] as bool? ?? false,
    placement: j['placement'] == null
        ? null
        : PlacementRecord.fromJson(
            (j['placement'] as Map).cast<String, dynamic>(),
          ),
  );
}

/// All mutable per-user game state. Kept as one document so a future cloud
/// sync is a single read/write rather than a fan-out of tables.
class Progress {
  Progress({
    Map<String, StationResult>? stations,
    Set<String>? badges,
    Set<String>? cosmetics,
    Map<String, String>? equipped,
    Map<String, LanguageState>? languages,
    this.placement,
    this.choicesChangedAt,
  }) : stations = stations ?? {},
       badges = badges ?? {},
       cosmetics = cosmetics ?? {},
       equipped = equipped ?? {},
       languages = languages ?? {};

  /// Best result per station id.
  final Map<String, StationResult> stations;

  /// Earned badge ids. Badges drive unlocks (see [BadgeDef.unlocks]).
  final Set<String> badges;

  /// Cosmetic item ids the player owns.
  final Set<String> cosmetics;

  /// slot id -> cosmetic id currently worn in the open world.
  final Map<String, String> equipped;

  /// The placement exam result for the language being studied now, or null
  /// if it was skipped or not yet taken.
  PlacementRecord? placement;

  /// When the learner last changed something that can only be one way: their
  /// language, character, clothes or settings. Decides which phone's choice
  /// wins when two copies are combined (see `CloudSave.merge`).
  DateTime? choicesChangedAt;

  /// Language code -> that language's level and onboarding, for every
  /// language the learner has studied and then switched away from.
  final Map<String, LanguageState> languages;

  bool hasCompleted(String stationId) => stations.containsKey(stationId);

  bool hasBadge(String badgeId) => badges.contains(badgeId);

  /// Records a result, keeping the best accuracy if the station is replayed.
  void recordStation(StationResult result) {
    final existing = stations[result.stationId];
    if (existing == null || result.accuracy > existing.accuracy) {
      stations[result.stationId] = result;
    } else {
      // Keep the best score, but remember that it was played again today —
      // the daily streak reads these dates.
      stations[result.stationId] = StationResult(
        stationId: existing.stationId,
        accuracy: existing.accuracy,
        turnsTaken: existing.turnsTaken,
        completedAt: result.completedAt,
      );
    }
  }

  int get totalStars => stations.values.fold(0, (sum, r) => sum + r.rank.stars);

  /// Days in a row with at least one finished conversation, counting back
  /// from [today] (or from yesterday, so the streak isn't lost before you've
  /// had a chance to play today). Read from the results already stored, so
  /// it needs no extra state.
  int streakDays(DateTime today) {
    final days = {
      for (final r in stations.values)
        DateTime(r.completedAt.year, r.completedAt.month, r.completedAt.day),
    };
    var day = DateTime(today.year, today.month, today.day);
    if (!days.contains(day)) day = day.subtract(const Duration(days: 1));
    var streak = 0;
    while (days.contains(day)) {
      streak++;
      day = DateTime(day.year, day.month, day.day - 1);
    }
    return streak;
  }

  Map<String, dynamic> toJson() => {
    'stations': stations.map((k, v) => MapEntry(k, v.toJson())),
    'badges': badges.toList(),
    'cosmetics': cosmetics.toList(),
    'equipped': equipped,
    if (languages.isNotEmpty)
      'languages': languages.map((k, v) => MapEntry(k, v.toJson())),
    if (placement != null) 'placement': placement!.toJson(),
    if (choicesChangedAt != null)
      'choicesChangedAt': choicesChangedAt!.toUtc().toIso8601String(),
  };

  factory Progress.fromJson(Map<String, dynamic> j) => Progress(
    stations: ((j['stations'] as Map?)?.cast<String, dynamic>() ?? {}).map(
      (k, v) => MapEntry(
        k,
        StationResult.fromJson((v as Map).cast<String, dynamic>()),
      ),
    ),
    badges: ((j['badges'] as List?) ?? []).map((e) => e as String).toSet(),
    cosmetics: ((j['cosmetics'] as List?) ?? [])
        .map((e) => e as String)
        .toSet(),
    equipped: ((j['equipped'] as Map?)?.cast<String, dynamic>() ?? {}).map(
      (k, v) => MapEntry(k, v as String),
    ),
    languages: ((j['languages'] as Map?)?.cast<String, dynamic>() ?? {}).map(
      (k, v) => MapEntry(
        k,
        LanguageState.fromJson((v as Map).cast<String, dynamic>()),
      ),
    ),
    placement: j['placement'] == null
        ? null
        : PlacementRecord.fromJson(
            (j['placement'] as Map).cast<String, dynamic>(),
          ),
    choicesChangedAt: DateTime.tryParse(j['choicesChangedAt'] as String? ?? ''),
  );
}
