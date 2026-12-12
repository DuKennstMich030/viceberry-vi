import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/bug_workaround_model.dart';
import '../models/cheat_model.dart';
import '../models/mission_model.dart';
import '../models/poi_model.dart';
import '../models/safe_code_model.dart';
import '../services/database/user_progress_db.dart';
import '../services/json_catalog_service.dart';

/// Lokale Drift-SQLite-Datenbank (`user_progress.sqlite`).
///
/// Wird in `main()` vor `runApp()` geöffnet und via `ProviderScope.overrides`
/// injiziert, damit der erste Frame ohne DB-Laderuckler startet.
final userProgressDbProvider = Provider<UserProgressDb>((Ref ref) {
  throw UnimplementedError(
    'userProgressDbProvider muss in main() per ProviderScope.overrides gesetzt werden.',
  );
});

/// Vorgeladene `SharedPreferencesWithCache` für sofortige UI- & Filter-Einstellungen.
final sharedPreferencesProvider = Provider<SharedPreferencesWithCache>((Ref ref) {
  throw UnimplementedError(
    'sharedPreferencesProvider muss in main() per ProviderScope.overrides gesetzt werden.',
  );
});

/// Vollständig vorgeladenes Offline-JSON-Katalog-Bundle (`assets/data/*.json`).
final catalogBundleProvider = Provider<CatalogBundle>((Ref ref) {
  return const CatalogBundle.empty();
});

/// Kompakte In-Memory-Liste aller Karten-Pins (`PoiIndexEntry`) für 60-FPS-Rendering.
final poiIndexProvider = Provider<List<PoiIndexEntry>>((Ref ref) {
  return ref.watch(catalogBundleProvider).poiIndex;
});

/// O(1)-Lookup für vollständige Pin-Details beim Antippen auf der Karte.
final poiByIdProvider = Provider<Map<String, PoiDetail>>((Ref ref) {
  
})

 return ref.watch(catalogBundleProvider).poiById;
});

/// Alle Einträge des 1-Tap Safe-, Tür- & Bunker-Code-Tresors.
final safeCodesCatalogProvider = Provider<List<SafeCodeModel>>((Ref ref) {
  return ref.watch(catalogBundleProvider).safeCodes;
});

/// Alle Hauptmissionen & Story-Tasks (Kapitel 1–5).
final missionsCatalogProvider = Provider<List<MissionModel>>((Ref ref) {
  return ref.watch(catalogBundleProvider).missions;
});

/// 100-%-Checkliste, 15/18-Sammelkarten-Sets und Trophäen.
final checklistCatalogProvider = Provider<ChecklistCatalog>((Ref ref) {
  return ref.watch(catalogBundleProvider).checklist;
});

/// Alle Singleplayer-Cheats.
final cheatsCatalogProvider = Provider<List<CheatModel>>((Ref ref) {
  return ref.watch(catalogBundleProvider).cheats;
});

/// Alle Patch-1.003.001-Bug-Workarounds (aktiv & behoben).
final bugWorkaroundsCatalogProvider = Provider<List<BugWorkaroundModel>>((Ref ref) {
  return ref.watch(catalogBundleProvider).bugWorkarounds;
});
