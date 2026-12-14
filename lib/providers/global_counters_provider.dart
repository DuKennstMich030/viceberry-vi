import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../screens/code_vault_screen.dart' show favoriteCodeIdsProvider;
import '../services/syndicate_engine.dart';
import 'database_providers.dart';
import 'heist_events_provider.dart';
import 'map_filter_provider.dart';
import 'overall_progress_provider.dart';
import 'session_profile_provider.dart';
import 'vice_cash_provider.dart';
import 'vice_empire_provider.dart';

/// Gefundene Karten-Pins (SQLite + Session), strikt auf den aktuellen
/// Katalog begrenzt – einzige Quelle für Hub, Crew-Pass, Karte und Taktik-Suche.
final foundPoiIdsProvider = Provider<Set<String>>((ref) {
  final validIds = <String>{
    for (final poi in ref.watch(poiIndexProvider)) poi.id,
  };
  final database =
      ref.watch(completedPoiIdsProvider).valueOrNull ?? const <String>{};
  final session = ref.watch(
    sessionProfileProvider.select((profile) => profile.checkedCardPins),
  );
  return <String>{...database, ...session}..retainAll(validIds);
});

@immutable
class GlobalCounters {
  const GlobalCounters({
    required this.pinsFound,
    required this.pinsTotal,
    required this.codesFound,
    required this.codesTotal,
    required this.garageOwned,
    required this.garageTotal,
    required this.arsenalOwned,
    required this.arsenalTotal,
    required this.trophiesUnlocked,
    required this.trophiesTotal,
    required this.progressPercent,
    required this.balance,
  });

  final int pinsFound;
  final int pinsTotal;
  final int codesFound;
  final int codesTotal;
  final int garageOwned;
  final int garageTotal;
  final int arsenalOwned;
  final int arsenalTotal;
  final int trophiesUnlocked;
  final int trophiesTotal;
  final int progressPercent;
  final int balance;

  int get pinsOpen => pinsTotal - pinsFound;

  /// Crew-Punkte: Gesamtfortschritt plus Fuhrpark und Arsenal.
  int get crewScore => progressPercent + garageOwned + arsenalOwned;

  CrewRank get crewRank => CrewRank.forScore(crewScore);
}

/// Dynamischer Crew-Rang des Crew-Passes.
enum CrewRank {
  rookie('Rookie', 0),
  pro('Profi', 45),
  legend('Legende', 90);

  const CrewRank(this.title, this.minScore);

  final String title;
  final int minScore;

  static CrewRank forScore(int score) {
    var result = CrewRank.rookie;
    for (final rank in CrewRank.values) {
      if (score >= rank.minScore) result = rank;
    }
    return result;
  }

  CrewRank? get next =>
      index + 1 < CrewRank.values.length ? CrewRank.values[index + 1] : null;
}

/// Alle globalen Zähler in Echtzeit aus den jeweiligen Quell-Providern.
final globalCountersProvider = Provider<GlobalCounters>((ref) {
  final pois = ref.watch(poiIndexProvider);
  final found = ref.watch(foundPoiIdsProvider);
  final codes = ref.watch(safeCodesCatalogProvider);
  final favorites =
      ref.watch(favoriteCodeIdsProvider).valueOrNull ?? const <String>{};
  final cash = ref.watch(viceCashProvider);
  final trophies = ref.watch(checklistCatalogProvider).trophies;
  final unlocked =
      ref.watch(unlockedTrophyIdsProvider).valueOrNull ?? const <String>{};
  final progress = ref.watch(overallProgressProvider);

  final codesFound = codes
      .where(
        (code) =>
            favorites.contains(code.id) ||
            found.contains(code.id) ||
            (code.linkedPoiId != null && found.contains(code.linkedPoiId)),
      )
      .length;
  final vehicleNames = <String>{
    for (final vehicle in ref.watch(vehiclesCatalogProvider)) vehicle.name,
  };
  final weaponIds = <String>{
    for (final weapon in ref.watch(weaponsCatalogProvider)) weapon.id,
  };
  final trophyIds = <String>{for (final t in trophies) t.id};

  return GlobalCounters(
    pinsFound: found.length,
    pinsTotal: pois.length,
    codesFound: codesFound,
    codesTotal: codes.length,
    garageOwned: cash.garage.where(vehicleNames.contains).length,
    garageTotal: vehicleNames.length,
    arsenalOwned: cash.arsenal.intersection(weaponIds).length,
    arsenalTotal: weaponIds.length,
    trophiesUnlocked: unlocked.where(trophyIds.contains).length,
    trophiesTotal: trophies.length,
    progressPercent: progress.percentage,
    balance: cash.balance,
  );
});

final syndicateRankProvider = Provider<SyndicateRank>((ref) {
  final counters = ref.watch(globalCountersProvider);
  final progress = ref.watch(overallProgressProvider);
  final missionIds = <String>{
    for (final mission in ref.watch(missionsCatalogProvider)) mission.id,
  };
  final missions = (ref.watch(completedMissionIdsProvider).valueOrNull ??
          const <String>{})
      .intersection(missionIds)
      .length;
  final otherCompleted = (progress.completedCount -
          counters.pinsFound -
          counters.trophiesUnlocked -
          missions)
      .clamp(0, progress.totalCount)
      .toInt();
  return SyndicateEngine.rankFromProgress(
    pins: counters.pinsFound,
    missions: missions,
    tasks: otherCompleted,
    races: ref.watch(viceEmpireProvider).raceWins,
    heists: ref.watch(completedHeistsProvider),
    trophies: counters.trophiesUnlocked,
  );
});
