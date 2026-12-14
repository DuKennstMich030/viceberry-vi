import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/bug_workaround_model.dart';
import '../models/cheat_model.dart';
import '../models/mission_model.dart';
import '../models/poi_model.dart';
import '../models/safe_code_model.dart';
import '../models/simulation_catalog.dart';
import '../services/database/user_progress_db.dart';
import '../services/json_catalog_service.dart';

/// Persistente Drift/SQLite-Datenbank (`user_progress.sqlite`),
/// wird in `main.dart` per `ProviderScope.overrides` injiziert.
final userProgressDbProvider = Provider<UserProgressDb>((ref) {
  throw UnimplementedError(
    'userProgressDbProvider muss in main.dart per overrideWithValue gesetzt werden.',
  );
});

/// Vorgeladener `SharedPreferencesWithCache`-Speicher (Story-Shield, Sprache, Filter),
/// wird in `main.dart` per `ProviderScope.overrides` injiziert.
final sharedPreferencesProvider = Provider<SharedPreferencesWithCache>((ref) {
  throw UnimplementedError(
    'sharedPreferencesProvider muss in main.dart per overrideWithValue gesetzt werden.',
  );
});

/// Vorgeladenes Offline-Katalog-Bundle aus `assets/data/*.json`,
/// wird in `main.dart` per `ProviderScope.overrides` injiziert.
final catalogBundleProvider = Provider<CatalogBundle>((ref) {
  return const CatalogBundle.empty();
});

/// Asset-Katalog plus lokal importierte Zusatz-Pins und -Codes.
final importedCatalogBundleProvider = Provider<CatalogBundle>((ref) {
  final base = ref.watch(catalogBundleProvider);
  final importedJson = ref
      .watch(sharedPreferencesProvider)
      .getString(JsonCatalogService.importedContentPrefsKey);
  if (importedJson == null || importedJson.trim().isEmpty) return base;
  return JsonCatalogService().mergeImportedContent(base, importedJson);
});

/// Schlanker POI-Index für das 60-FPS-Canvas-Rendering (`AtlasPinLayer`).
final poiIndexProvider = Provider<List<PoiIndexEntry>>((ref) {
  return ref.watch(importedCatalogBundleProvider).poiIndex;
});

/// O(1)-Lookup-Map für vollständige POI-Details beim Pin-Tap oder Tab-Sprung.
final poiByIdProvider = Provider((ref) {
  return ref.watch(importedCatalogBundleProvider).poiById;
});

/// Einzel-POI-Lookup nach ID.
final poiDetailByIdProvider =
    Provider.family<PoiDetail?, String>((ref, poiId) {
  return ref.watch(poiByIdProvider)[poiId];
});

/// Vollständiger Offline-Katalog aller Safe-, Tür-, Garagen- & Bunker-Codes.
final safeCodesCatalogProvider = Provider<List<SafeCodeModel>>((ref) {
  return ref.watch(importedCatalogBundleProvider).safeCodes;
});

/// Vollständiger Offline-Katalog aller Hauptmissionen & PONR-Warnungen.
final missionsCatalogProvider = Provider<List<MissionModel>>((ref) {
  return ref.watch(importedCatalogBundleProvider).missions;
});

/// Gebündelte 100-%-Checkliste (Aufgaben, 15/18-Karten-Sets & Trophäen).
final checklistCatalogProvider = Provider<ChecklistCatalog>((ref) {
  return ref.watch(importedCatalogBundleProvider).checklist;
});

/// Offline-Katalog aller Singleplayer-Cheats.
final cheatsCatalogProvider = Provider<List<CheatModel>>((ref) {
  return ref.watch(importedCatalogBundleProvider).cheats;
});

final vehiclesCatalogProvider = Provider<List<CatalogVehicle>>((ref) {
  return ref.watch(importedCatalogBundleProvider).vehicles;
});

final weaponsCatalogProvider = Provider<List<CatalogWeapon>>((ref) {
  return ref.watch(importedCatalogBundleProvider).weapons;
});

/// Offline-Katalog aller bekannten Patch- & Bug-Workarounds.
final bugWorkaroundsCatalogProvider =
    Provider<List<BugWorkaroundModel>>((ref) {
  return ref.watch(importedCatalogBundleProvider).bugWorkarounds;
});

/// Reaktive Streams für die Fortschrittsübersicht und die Story-Ansicht.
final completedMissionIdsProvider = StreamProvider<Set<String>>((ref) {
  return ref.watch(userProgressDbProvider).watchCompletedMissionIds();
});

final checklistProgressCountsProvider =
    StreamProvider<Map<String, int>>((ref) {
  return ref.watch(userProgressDbProvider).watchChecklistCounts();
});

final unlockedTrophyIdsProvider = StreamProvider<Set<String>>((ref) {
  return ref.watch(userProgressDbProvider).watchUnlockedTrophyIds();
});
