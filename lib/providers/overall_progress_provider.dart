import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'database_providers.dart';
import 'map_filter_provider.dart';
import 'session_profile_provider.dart';

@immutable
class OverallProgress {
  const OverallProgress({
    required this.completedCount,
    required this.totalCount,
  });

  final int completedCount;
  final int totalCount;

  int get percentage =>
      totalCount == 0 ? 0 : (completedCount * 100 / totalCount).round();
}

/// Live 100% total from POIs, story missions, checklist requirements and trophies.
/// Session-checked pins count alongside SQLite POIs, without counting the same pin twice.
final overallProgressProvider = Provider<OverallProgress>((ref) {
  final completedPoisAsync = ref.watch(completedPoiIdsProvider);
  final completedMissionsAsync = ref.watch(completedMissionIdsProvider);
  final checklistCountsAsync = ref.watch(checklistProgressCountsProvider);
  final unlockedTrophiesAsync = ref.watch(unlockedTrophyIdsProvider);

  if (completedPoisAsync.hasError) {
    Error.throwWithStackTrace(
      completedPoisAsync.error!,
      completedPoisAsync.stackTrace ?? StackTrace.current,
    );
  }
  if (completedMissionsAsync.hasError) {
    Error.throwWithStackTrace(
      completedMissionsAsync.error!,
      completedMissionsAsync.stackTrace ?? StackTrace.current,
    );
  }
  if (checklistCountsAsync.hasError) {
    Error.throwWithStackTrace(
      checklistCountsAsync.error!,
      checklistCountsAsync.stackTrace ?? StackTrace.current,
    );
  }
  if (unlockedTrophiesAsync.hasError) {
    Error.throwWithStackTrace(
      unlockedTrophiesAsync.error!,
      unlockedTrophiesAsync.stackTrace ?? StackTrace.current,
    );
  }

  final pois = ref.watch(poiIndexProvider);
  final checkedSessionPins = ref.watch(
    sessionProfileProvider.select((profile) => profile.checkedCardPins),
  );
  final missions = ref.watch(missionsCatalogProvider);
  final checklist = ref.watch(checklistCatalogProvider);
  final trophies = checklist.trophies;

  final poiIds = <String>{for (final poi in pois) poi.id};
  final completedPoiIds = <String>{
    ...?completedPoisAsync.valueOrNull,
    ...checkedSessionPins,
  }.intersection(poiIds);
  final missionIds = <String>{for (final mission in missions) mission.id};
  final completedMissionIds =
      (completedMissionsAsync.valueOrNull ?? const <String>{})
          .intersection(missionIds);
  final counts = checklistCountsAsync.valueOrNull ?? const <String, int>{};
  var checklistTotal = 0;
  var checklistCompleted = 0;
  for (final item in checklist.items) {
    checklistTotal += item.requiredCount;
    final currentCount = counts[item.id] ?? 0;
    checklistCompleted += currentCount < 0
        ? 0
        : currentCount > item.requiredCount
            ? item.requiredCount
            : currentCount;
  }
  final trophyIds = <String>{for (final trophy in trophies) trophy.id};
  final unlockedTrophyIds =
      (unlockedTrophiesAsync.valueOrNull ?? const <String>{})
          .intersection(trophyIds);

  final totalCount =
      pois.length + missions.length + checklistTotal + trophies.length;
  final completedCount = completedPoiIds.length +
      completedMissionIds.length +
      checklistCompleted +
      unlockedTrophyIds.length;

  return OverallProgress(
    completedCount: completedCount,
    totalCount: totalCount,
  );
});
