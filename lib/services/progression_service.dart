import '../data/content_repository.dart';
import '../data/models/progress.dart';
import '../data/models/rewards.dart';
import '../data/models/world.dart';

/// What the learner just earned, so the UI can celebrate it.
class ProgressionReward {
  const ProgressionReward({
    this.badges = const [],
    this.cosmetics = const [],
    this.unlockedCities = const [],
    this.unlockedStations = const [],
  });

  final List<BadgeDef> badges;
  final List<CosmeticItem> cosmetics;
  final List<CityDef> unlockedCities;
  final List<StationDef> unlockedStations;

  bool get isEmpty =>
      badges.isEmpty &&
      cosmetics.isEmpty &&
      unlockedCities.isEmpty &&
      unlockedStations.isEmpty;
}

/// All the "what does finishing this open up" rules in one place.
///
/// The rules themselves live in the badge JSON, not in this code: a badge
/// lists the stations that earn it and the cities/stations it opens. Adding a
/// path is therefore a content edit.
class ProgressionService {
  const ProgressionService(this._content);

  final ContentRepository _content;

  /// Applies a finished station to [progress] and returns what was unlocked.
  /// Mutates [progress] — the caller persists it.
  ProgressionReward applyStationResult({
    required Progress progress,
    required WorldDef world,
    required StationResult result,
    String? awardedCosmeticId,
  }) {
    progress.recordStation(result);

    final newBadges = <BadgeDef>[];
    final newCosmetics = <CosmeticItem>[];

    // A conversation can hand over an item directly (the name badge from the
    // very first chat works this way).
    if (awardedCosmeticId != null &&
        progress.cosmetics.add(awardedCosmeticId)) {
      final item = _content.cosmetic(awardedCosmeticId);
      if (item != null) {
        newCosmetics.add(item);
        progress.equipped.putIfAbsent(item.slot.id, () => item.id);
      }
    }

    // Grant any badge whose station list is now fully complete.
    for (final badge in _content.badges) {
      if (badge.awardedFor.isEmpty) continue;
      if (!badge.belongsTo(world.languageCode)) continue;
      if (progress.hasBadge(badge.id)) continue;
      final earned = badge.awardedFor.every(progress.hasCompleted);
      if (!earned) continue;

      progress.badges.add(badge.id);
      newBadges.add(badge);

      final cosmeticId = badge.grantsCosmeticId;
      if (cosmeticId != null && progress.cosmetics.add(cosmeticId)) {
        final item = _content.cosmetic(cosmeticId);
        if (item != null) {
          newCosmetics.add(item);
          progress.equipped.putIfAbsent(item.slot.id, () => item.id);
        }
      }
    }

    return ProgressionReward(
      badges: newBadges,
      cosmetics: newCosmetics,
      unlockedCities: [
        for (final badge in newBadges)
          for (final cityId in badge.unlocksCities)
            if (world.city(cityId) != null) world.city(cityId)!,
      ],
      unlockedStations: [
        for (final badge in newBadges)
          for (final stationId in badge.unlocksStations)
            if (world.station(stationId) != null) world.station(stationId)!,
      ],
    );
  }

  bool isCityUnlocked(CityDef city, Progress progress) {
    if (city.isHub || city.requiresBadgeId == null) return true;
    return progress.hasBadge(city.requiresBadgeId!);
  }

  bool isStationUnlocked(StationDef station, Progress progress) {
    final badge = station.requiresBadgeId;
    if (badge != null && !progress.hasBadge(badge)) return false;
    final prerequisite = station.requiresStationId;
    if (prerequisite != null && !progress.hasCompleted(prerequisite)) {
      return false;
    }
    return true;
  }

  /// Human-readable reason a locked thing is locked, for the UI hint.
  String lockReasonForCity(CityDef city) {
    final badge = _content.badge(city.requiresBadgeId ?? '');
    return badge == null ? 'Locked' : 'Earn the ${badge.name} to travel here';
  }

  String lockReasonForStation(StationDef station, WorldDef world) {
    final badgeId = station.requiresBadgeId;
    if (badgeId != null) {
      final badge = _content.badge(badgeId);
      if (badge != null) return 'Earn the ${badge.name} first';
    }
    final prerequisiteId = station.requiresStationId;
    if (prerequisiteId != null) {
      final prerequisite = world.station(prerequisiteId);
      if (prerequisite != null) return 'Talk to ${prerequisite.name} first';
    }
    return 'Locked';
  }
}
