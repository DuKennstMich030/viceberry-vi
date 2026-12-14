import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import '../models/bug_workaround_model.dart';
import '../models/cheat_model.dart';
import '../models/checklist_item_model.dart';
import '../models/mission_model.dart';
import '../models/poi_model.dart';
import '../models/safe_code_model.dart';
import '../models/simulation_catalog.dart';

/// Gebündelter 100-%-Katalog (Aufgaben, 15/18-Sammelkarten-Sets & Trophäen).
@immutable
class ChecklistCatalog {
  const ChecklistCatalog({
    required this.items,
    required this.cardSets,
    required this.trophies,
  });

  const ChecklistCatalog.empty()
      : items = const <ChecklistItemModel>[],
        cardSets = const <CollectibleCardSetModel>[],
        trophies = const <TrophyModel>[];

  final List<ChecklistItemModel> items;
  final List<CollectibleCardSetModel> cardSets;
  final List<TrophyModel> trophies;
}

/// Vollständig vorgeladenes Offline-Katalog-Bundle beim App-Start.
@immutable
class CatalogBundle {
  const CatalogBundle({
    required this.pois,
    required this.poiIndex,
    required this.poiById,
    required this.safeCodes,
    required this.missions,
    required this.checklist,
    required this.cheats,
    required this.bugWorkarounds,
    required this.vehicles,
    required this.weapons,
  });

  const CatalogBundle.empty()
      : pois = const <PoiDetail>[],
        poiIndex = const <PoiIndexEntry>[],
        poiById = const <String, PoiDetail>{},
        safeCodes = const <SafeCodeModel>[],
        missions = const <MissionModel>[],
        checklist = const ChecklistCatalog.empty(),
        cheats = const <CheatModel>[],
        bugWorkarounds = const <BugWorkaroundModel>[],
        vehicles = const <CatalogVehicle>[],
        weapons = const <CatalogWeapon>[];

  final List<PoiDetail> pois;
  final List<PoiIndexEntry> poiIndex;
  final Map<String, PoiDetail> poiById;
  final List<SafeCodeModel> safeCodes;
  final List<MissionModel> missions;
  final ChecklistCatalog checklist;
  final List<CheatModel> cheats;
  final List<BugWorkaroundModel> bugWorkarounds;
  final List<CatalogVehicle> vehicles;
  final List<CatalogWeapon> weapons;
}

/// Lädt alle statischen, schema-validierten Offline-JSON-Kataloge aus `assets/data/`.
///
/// Fehlerhafte oder noch fehlende JSON-Dateien werden absturzsicher abgefangen,
/// sodass die App immer startfähig bleibt.
class JsonCatalogService {
  JsonCatalogService({AssetBundle? bundle}) : _bundle = bundle;

  final AssetBundle? _bundle;

  static const String importedContentPrefsKey = 'imported_json_data_package_v1';

  AssetBundle get _effectiveBundle => _bundle ?? rootBundle;

  static const String poisAssetPath = 'assets/data/pois.json';
  static const String safeCodesAssetPath = 'assets/data/safe_codes.json';
  static const String missionsAssetPath = 'assets/data/missions.json';
  static const String checklistAssetPath = 'assets/data/checklist_100.json';
  static const String cheatsAssetPath = 'assets/data/cheats.json';
  static const String bugWorkaroundsAssetPath =
      'assets/data/bug_workarounds.json';
  static const String vehiclesAssetPath = 'assets/data/vehicles.json';
  static const String weaponsAssetPath = 'assets/data/weapons.json';

  /// Lädt die Offline-Kataloge parallel beim App-Start (vor `runApp`).
  Future<CatalogBundle> loadAll() async {
    final results = await Future.wait([
      loadPois(),
      loadSafeCodes(),
      loadMissions(),
      loadChecklistCatalog(),
      loadCheats(),
      loadBugWorkarounds(),
      loadVehicles(),
      loadWeapons(),
    ]);

    final pois = results[0] as List<PoiDetail>;
    final safeCodes = results[1] as List<SafeCodeModel>;
    final missions = results[2] as List<MissionModel>;
    final checklist = results[3] as ChecklistCatalog;
    final cheats = results[4] as List<CheatModel>;
    final bugWorkarounds = results[5] as List<BugWorkaroundModel>;
    final vehicles = results[6] as List<CatalogVehicle>;
    final weapons = results[7] as List<CatalogWeapon>;

    final poiIndex = List<PoiIndexEntry>.unmodifiable(pois);
    final poiById = Map<String, PoiDetail>.unmodifiable(<String, PoiDetail>{
      for (final poi in pois) poi.id: poi,
    });

    return CatalogBundle(
      pois: pois,
      poiIndex: poiIndex,
      poiById: poiById,
      safeCodes: safeCodes,
      missions: missions,
      checklist: checklist,
      cheats: cheats,
      bugWorkarounds: bugWorkarounds,
      vehicles: vehicles,
      weapons: weapons,
    );
  }

  Future<List<CatalogVehicle>> loadVehicles() async {
    final root = await _loadJsonMap(vehiclesAssetPath);
    final entries = root?['vehicles'];
    if (entries is! List) return const <CatalogVehicle>[];
    return List<CatalogVehicle>.unmodifiable(
      entries.map((entry) => CatalogVehicle.fromJson(
            Map<String, dynamic>.from(entry as Map),
          )),
    );
  }

  Future<List<CatalogWeapon>> loadWeapons() async {
    final root = await _loadJsonMap(weaponsAssetPath);
    final entries = root?['weapons'];
    if (entries is! List) return const <CatalogWeapon>[];
    return List<CatalogWeapon>.unmodifiable(
      entries.map((entry) => CatalogWeapon.fromJson(
            Map<String, dynamic>.from(entry as Map),
          )),
    );
  }

  Future<List<PoiDetail>> loadPois() async {
    final root = await _loadJsonMap(poisAssetPath);
    final rawList = root?['pois'];
    if (rawList is! List) return const <PoiDetail>[];

    final parsed = <PoiDetail>[];
    for (var i = 0; i < rawList.length; i++) {
      final entry = rawList[i];
      if (entry is Map) {
        parsed.add(
          PoiDetail.fromJson(
            Map<String, dynamic>.from(entry),
            fallbackIdx: i,
          ),
        );
      }
    }
    return List<PoiDetail>.unmodifiable(parsed);
  }

  Future<List<SafeCodeModel>> loadSafeCodes() async {
    final root = await _loadJsonMap(safeCodesAssetPath);
    final rawList = root?['safeCodes'];
    if (rawList is! List) return const <SafeCodeModel>[];

    final parsed = <SafeCodeModel>[];
    for (final entry in rawList) {
      if (entry is Map) {
        parsed.add(SafeCodeModel.fromJson(Map<String, dynamic>.from(entry)));
      }
    }
    return List<SafeCodeModel>.unmodifiable(parsed);
  }

  Future<List<MissionModel>> loadMissions() async {
    final root = await _loadJsonMap(missionsAssetPath);
    final rawList = root?['missions'];
    if (rawList is! List) return const <MissionModel>[];

    final parsed = <MissionModel>[];
    for (final entry in rawList) {
      if (entry is Map) {
        parsed.add(MissionModel.fromJson(Map<String, dynamic>.from(entry)));
      }
    }
    parsed.sort(
      (MissionModel a, MissionModel b) =>
          a.globalOrder.compareTo(b.globalOrder),
    );
    return List<MissionModel>.unmodifiable(parsed);
  }

  Future<ChecklistCatalog> loadChecklistCatalog() async {
    final root = await _loadJsonMap(checklistAssetPath);
    if (root == null) return const ChecklistCatalog.empty();

    final items = <ChecklistItemModel>[];
    final rawItems = root['items'];
    if (rawItems is List) {
      for (final entry in rawItems) {
        if (entry is Map) {
          items.add(
            ChecklistItemModel.fromJson(Map<String, dynamic>.from(entry)),
          );
        }
      }
    }

    final cardSets = <CollectibleCardSetModel>[];
    final rawCardSets = root['cardSets'];
    if (rawCardSets is List) {
      for (final entry in rawCardSets) {
        if (entry is Map) {
          cardSets.add(
            CollectibleCardSetModel.fromJson(Map<String, dynamic>.from(entry)),
          );
        }
      }
    }

    final trophies = <TrophyModel>[];
    final rawTrophies = root['trophies'];
    if (rawTrophies is List) {
      for (final entry in rawTrophies) {
        if (entry is Map) {
          trophies.add(
            TrophyModel.fromJson(Map<String, dynamic>.from(entry)),
          );
        }
      }
    }

    return ChecklistCatalog(
      items: List<ChecklistItemModel>.unmodifiable(items),
      cardSets: List<CollectibleCardSetModel>.unmodifiable(cardSets),
      trophies: List<TrophyModel>.unmodifiable(trophies),
    );
  }

  Future<List<CheatModel>> loadCheats() async {
    final root = await _loadJsonMap(cheatsAssetPath);
    final rawList = root?['cheats'];
    if (rawList is! List) return const <CheatModel>[];

    final parsed = <CheatModel>[];
    for (final entry in rawList) {
      if (entry is Map) {
        parsed.add(CheatModel.fromJson(Map<String, dynamic>.from(entry)));
      }
    }
    return List<CheatModel>.unmodifiable(parsed);
  }

  Future<List<BugWorkaroundModel>> loadBugWorkarounds() async {
    final root = await _loadJsonMap(bugWorkaroundsAssetPath);
    final rawList = root?['bugWorkarounds'];
    if (rawList is! List) return const <BugWorkaroundModel>[];

    final parsed = <BugWorkaroundModel>[];
    for (final entry in rawList) {
      if (entry is Map) {
        parsed.add(
          BugWorkaroundModel.fromJson(Map<String, dynamic>.from(entry)),
        );
      }
    }
    return List<BugWorkaroundModel>.unmodifiable(parsed);
  }

  /// Adds user-imported POIs and codes to the bundled catalog without replacing
  /// any shipped entries.
  CatalogBundle mergeImportedContent(CatalogBundle base, String rawJson) {
    final decoded = jsonDecode(rawJson);
    if (decoded is! Map) {
      throw const FormatException('Das Datenpaket muss ein JSON-Objekt sein.');
    }
    final root = Map<String, dynamic>.from(decoded);
    if (!root.containsKey('pois') && !root.containsKey('safeCodes')) {
      throw const FormatException(
        'Das Datenpaket muss "pois" und/oder "safeCodes" enthalten.',
      );
    }

    final rawPois = root['pois'];
    final rawCodes = root['safeCodes'];
    if (rawPois != null && rawPois is! List) {
      throw const FormatException('"pois" muss eine Liste sein.');
    }
    if (rawCodes != null && rawCodes is! List) {
      throw const FormatException('"safeCodes" muss eine Liste sein.');
    }

    final pois = List<PoiDetail>.of(base.pois);
    final poiIds = <String>{for (final poi in pois) poi.id};
    final poiEntries = rawPois as List? ?? const <dynamic>[];
    for (final entry in poiEntries) {
      if (entry is! Map) {
        throw const FormatException('Jeder POI muss ein JSON-Objekt sein.');
      }
      final json = Map<String, dynamic>.from(entry);
      final id = (json['id'] as String?)?.trim() ?? '';
      if (id.isEmpty) {
        throw const FormatException('Jeder POI benötigt eine nichtleere ID.');
      }
      if (poiIds.add(id)) {
        json['idx'] = pois.length;
        pois.add(PoiDetail.fromJson(json, fallbackIdx: pois.length));
      }
    }

    final codes = List<SafeCodeModel>.of(base.safeCodes);
    final codeIds = <String>{for (final code in codes) code.id};
    final codeEntries = rawCodes as List? ?? const <dynamic>[];
    for (final entry in codeEntries) {
      if (entry is! Map) {
        throw const FormatException('Jeder Code muss ein JSON-Objekt sein.');
      }
      final json = Map<String, dynamic>.from(entry);
      final id = (json['id'] as String?)?.trim() ?? '';
      if (id.isEmpty) {
        throw const FormatException('Jeder Code benötigt eine nichtleere ID.');
      }
      if (codeIds.add(id)) {
        codes.add(SafeCodeModel.fromJson(json));
      }
    }

    final poiIndex = List<PoiIndexEntry>.unmodifiable(pois);
    return CatalogBundle(
      pois: List<PoiDetail>.unmodifiable(pois),
      poiIndex: poiIndex,
      poiById: Map<String, PoiDetail>.unmodifiable(<String, PoiDetail>{
        for (final poi in pois) poi.id: poi,
      }),
      safeCodes: List<SafeCodeModel>.unmodifiable(codes),
      missions: base.missions,
      checklist: base.checklist,
      cheats: base.cheats,
      bugWorkarounds: base.bugWorkarounds,
      vehicles: base.vehicles,
      weapons: base.weapons,
    );
  }

  Future<Map<String, dynamic>?> _loadJsonMap(String assetPath) async {
      try {
      final rawString = await _effectiveBundle.loadString(assetPath);
      final decoded = jsonDecode(rawString);
      if (decoded is Map<String, dynamic>) {
        return decoded;
      }
      if (decoded is Map) {
        return Map<String, dynamic>.from(decoded);
      }
      return null;
    } catch (error) {
      if (kDebugMode) {
        debugPrint('[JsonCatalogService] Konnte $assetPath nicht laden: $error');
      }
      return null;
    }
  }
}
