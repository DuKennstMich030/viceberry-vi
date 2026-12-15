import 'package:flutter_test/flutter_test.dart';
import 'package:palmgrid_guide/models/hub_action.dart';
import 'package:palmgrid_guide/models/checklist_item_model.dart';
import 'package:palmgrid_guide/models/localized_text.dart';
import 'package:palmgrid_guide/models/lexicon_catalog.dart';
import 'package:palmgrid_guide/models/mission_model.dart';
import 'package:palmgrid_guide/models/poi_model.dart';
import 'package:palmgrid_guide/models/radio_catalog.dart';
import 'package:palmgrid_guide/models/safe_code_model.dart';
import 'package:palmgrid_guide/models/simulation_catalog.dart';
import 'package:palmgrid_guide/providers/session_profile_provider.dart';
import 'package:palmgrid_guide/providers/story_shield_provider.dart';
import 'package:palmgrid_guide/services/json_catalog_service.dart';
import 'package:palmgrid_guide/services/tactical_search_engine.dart';

void main() {
  const trophy = TrophyModel(
    id: 'trophy_sunny',
    title: LocalizedText(de: 'Sunny Side', en: 'Sunny Side'),
    description: LocalizedText(de: 'Morgenlicht', en: 'Morning light'),
    tier: TrophyTier.bronze,
    isSecret: false,
    storyChapter: 1,
  );
  const shieldedPoi = PoiDetail(
    id: 'hidden_poi',
    idx: 0,
    x: 10,
    y: 20,
    category: PoiCategory.other,
    regionId: 'north',
    spoilerTier: 2,
    storyChapter: 3,
    isMissable: false,
    title: LocalizedText(de: 'Xylophone Beach', en: 'Xylophone Beach'),
    description: LocalizedText.empty(),
    hint: LocalizedText.empty(),
    reward: LocalizedText.empty(),
  );
  const shieldedCode = SafeCodeModel(
    id: 'hidden_code',
    title: LocalizedText(de: 'Xylophone Safe', en: 'Xylophone Safe'),
    region: LocalizedText.empty(),
    regionId: 'north',
    targetType: SafeTargetType.safe,
    codeType: SafeCodeType.fixed,
    combinations: <CodeCombination>[],
    focusHint: LocalizedText.empty(),
    reward: LocalizedText.empty(),
    canUseStickyBomb: false,
    storyChapter: 3,
    spoilerTier: 2,
  );
  const safeDelights = SafeCodeModel(
    id: 'safe_delights',
    title: LocalizedText(de: 'Delights', en: 'Delights'),
    region: LocalizedText(de: 'Port Gellhorn', en: 'Port Gellhorn'),
    regionId: 'port_gellhorn',
    targetType: SafeTargetType.safe,
    codeType: SafeCodeType.fixed,
    combinations: <CodeCombination>[],
    focusHint: LocalizedText(de: 'Fester Code im Delights.', en: 'Fixed code inside Delights.'),
    reward: LocalizedText(de: 'Bargeld', en: 'Cash'),
    canUseStickyBomb: true,
    storyChapter: 2,
    spoilerTier: 0,
  );
  const starletPoi = PoiDetail(
    id: 'poi_bunker_southern_ufo',
    idx: 3,
    x: 99.3,
    y: 287.3,
    category: PoiCategory.keypadDoor,
    regionId: 'ambrosia',
    spoilerTier: 2,
    storyChapter: 2,
    isMissable: false,
    title: LocalizedText(de: 'Südliche UFO-Anlage', en: 'Southern UFO Facility'),
    description: LocalizedText(
      de: 'Geheime unterirdische Anlage in Süd-Leonida.',
      en: 'Secret underground facility in South Leonida.',
    ),
    hint: LocalizedText(
      de: 'Nördlich des Starlet Motels nach dem Event.',
      en: 'North of Starlet Motel after the event.',
    ),
    reward: LocalizedText.empty(),
  );
  const tierLockedPoi = PoiDetail(
    id: 'tier_locked_poi',
    idx: 4,
    x: 100,
    y: 200,
    category: PoiCategory.other,
    regionId: 'north',
    spoilerTier: 3,
    storyChapter: 1,
    isMissable: false,
    title: LocalizedText(de: 'Tier-Locked Pin', en: 'Tier-Locked Pin'),
    description: LocalizedText.empty(),
    hint: LocalizedText.empty(),
    reward: LocalizedText.empty(),
  );
  const starletCode = SafeCodeModel(
    id: 'bunker_southern_ufo_facility',
    title: LocalizedText(de: 'Südliche UFO-Anlage', en: 'Southern UFO Facility'),
    region: LocalizedText(de: 'Süd-Leonida', en: 'South Leonida'),
    regionId: 'south_leonida',
    targetType: SafeTargetType.bunker,
    codeType: SafeCodeType.fixed,
    combinations: <CodeCombination>[
      CodeCombination(
        label: LocalizedText(de: 'Zugang', en: 'Access'),
        code: '2314',
      ),
    ],
    focusHint: LocalizedText(
      de: 'Nördlich des Starlet Motels nach dem 02:00-Uhr-Event.',
      en: 'North of Starlet Motel after the 2:00 AM event.',
    ),
    reward: LocalizedText(de: 'Permanenter Boost', en: 'Permanent boost'),
    canUseStickyBomb: false,
    storyChapter: 2,
    spoilerTier: 2,
  );
  const tierUnlockCode = SafeCodeModel(
    id: 'xylophone_tier_unlock',
    title: LocalizedText(de: 'Xylophone Tier Safe', en: 'Xylophone Tier Safe'),
    region: LocalizedText.empty(),
    regionId: 'north',
    targetType: SafeTargetType.safe,
    codeType: SafeCodeType.fixed,
    combinations: <CodeCombination>[],
    focusHint: LocalizedText.empty(),
    reward: LocalizedText.empty(),
    canUseStickyBomb: false,
    storyChapter: 1,
    spoilerTier: 3,
  );
  const shieldedMission = MissionModel(
    id: 'hidden_mission',
    globalOrder: 40,
    chapter: 3,
    orderInChapter: 1,
    type: MissionType.mainStory,
    title: LocalizedText(de: 'Xylophone Mission', en: 'Xylophone Mission'),
    protagonist: MissionProtagonist.both,
    regionId: 'north',
    spoilerTier: 2,
    isPointOfNoReturn: false,
    ponrWarning: LocalizedText.empty(),
    financialWarning: LocalizedText.empty(),
    mechanicsNote: LocalizedText.empty(),
    missableItemIds: <String>[],
    linkedBugWorkaroundIds: <String>[],
  );

  CatalogBundle testBundle() => CatalogBundle(
        pois: const <PoiDetail>[shieldedPoi, starletPoi, tierLockedPoi],
        poiIndex: const <PoiIndexEntry>[shieldedPoi, starletPoi, tierLockedPoi],
        poiById: const <String, PoiDetail>{
          'hidden_poi': shieldedPoi,
          'poi_bunker_southern_ufo': starletPoi,
          'tier_locked_poi': tierLockedPoi,
        },
        safeCodes: const <SafeCodeModel>[
          shieldedCode,
          safeDelights,
          starletCode,
          tierUnlockCode,
        ],
        missions: const <MissionModel>[shieldedMission],
        checklist: const ChecklistCatalog(
          items: [],
          cardSets: [],
          trophies: <TrophyModel>[trophy],
        ),
        cheats: const [],
        bugWorkarounds: const [],
        vehicles: const <CatalogVehicle>[
          CatalogVehicle(
            name: 'Verde GT',
            vehicleClass: VehicleClass.supercar,
            topSpeedKmh: 300,
            price: 100000,
            speed: 10,
            acceleration: 9,
            handling: 8,
            armor: 5,
          ),
        ],
        weapons: const <CatalogWeapon>[
          CatalogWeapon(
            id: 'pistol',
            name: 'Service Pistol',
            weaponClass: WeaponClass.pistol,
            shape: WeaponShape.pistol,
            price: 500,
            damage: 20,
            rate: 10,
            accuracy: 80,
            range: 50,
          ),
        ],
      );

  test('normalizes German accents and expands category synonyms', () {
    expect(TacticalSearchEngine.normalize('ÄÖÜ ß'), 'aou ss');

    final hits = <SpotlightHit>[
      const SpotlightHit(
        kind: SpotlightKind.vehicle,
        id: 'verde',
        title: 'Verde GT',
        subtitle: '',
        haystack: 'verde gt',
      ),
      const SpotlightHit(
        kind: SpotlightKind.pin,
        id: 'pin',
        title: 'Beach',
        subtitle: '',
        haystack: 'beach',
      ),
    ];

    expect(
      TacticalSearchEngine.search(hits, 'AUTO').map((hit) => hit.id).toList(),
      <String>['verde'],
    );
    expect(
      TacticalSearchEngine.search(hits, 'bÉach').map((hit) => hit.id).toList(),
      <String>['pin'],
    );
    final muellerHit = <SpotlightHit>[
      SpotlightHit(
        kind: SpotlightKind.pin,
        id: 'mueller',
        title: 'Müller',
        subtitle: '',
        haystack: TacticalSearchEngine.normalize('Müller'),
      ),
    ];
    for (final spelling in const ['Müller', 'Mueller', 'Muller']) {
      expect(
        TacticalSearchEngine.search(muellerHit, spelling).single.id,
        'mueller',
      );
    }

    final ranked = <SpotlightHit>[
      const SpotlightHit(
        kind: SpotlightKind.code,
        id: 'description',
        title: 'Port Gellhorn Safe',
        subtitle: '',
        haystack: 'port gellhorn safe delights',
      ),
      const SpotlightHit(
        kind: SpotlightKind.code,
        id: 'prefix',
        title: 'Delights Safe',
        subtitle: '',
        haystack: 'delights safe',
      ),
      const SpotlightHit(
        kind: SpotlightKind.code,
        id: 'exact',
        title: 'Delights',
        subtitle: '',
        haystack: 'delights',
      ),
    ];
    expect(
      TacticalSearchEngine.search(ranked, 'Delights')
          .map((hit) => hit.id)
          .toList(),
      ['exact', 'prefix', 'description'],
    );
  });

  test('indexes loaded catalog content with shield and feature guards', () {
    const shield = StoryShieldState(maxStoryChapter: 1, maxSpoilerTier: 1);
    final bundle = testBundle();
    final guarded = TacticalSearchEngine.buildIndex(
      bundle: bundle,
      languageCode: 'de',
      storyShield: shield,
      sessionUnlocks: const <String>{
        'hidden_code',
        'safe_delights',
        'bunker_southern_ufo_facility',
        'poi_bunker_southern_ufo',
        'tier_locked_poi',
      },
      enablePlayableMinigames: false,
      enableSimulationModules: false,
    );

    expect(TacticalSearchEngine.search(guarded, 'xylophone'), isEmpty);
    expect(
      TacticalSearchEngine.search(guarded, 'auto')
          .where((hit) => hit.kind == SpotlightKind.vehicle),
      hasLength(1),
    );
    expect(TacticalSearchEngine.search(guarded, 'delights'), isEmpty);
    expect(TacticalSearchEngine.search(guarded, 'starlet motel'), isEmpty);
    expect(guarded.any((hit) => hit.id == 'tier_locked_poi'), isFalse);
    expect(guarded.any((hit) => hit.kind == SpotlightKind.weapon), isTrue);
    expect(guarded.any((hit) => hit.id == 'vaultCracker'), isFalse);
    expect(guarded.any((hit) => hit.id == 'exchange'), isFalse);
    expect(guarded.any((hit) => hit.id == 'lifeInvader'), isFalse);

    final unlocked = TacticalSearchEngine.buildIndex(
      bundle: bundle,
      languageCode: 'de',
      storyShield: const StoryShieldState(
        maxStoryChapter: 2,
        maxSpoilerTier: 2,
      ),
      sessionUnlocks: const <String>{'xylophone_tier_unlock'},
      enablePlayableMinigames: true,
      enableSimulationModules: true,
    );
    expect(
      TacticalSearchEngine.search(unlocked, 'xylophone safe')
          .map((hit) => hit.id)
          .toList(),
      <String>['xylophone_tier_unlock'],
    );
    expect(
      TacticalSearchEngine.search(unlocked, 'delights').first.id,
      'safe_delights',
    );
    expect(
      TacticalSearchEngine.search(unlocked, 'starlet motel')
          .map((hit) => hit.id)
          .toList(),
      <String>['poi_bunker_southern_ufo', 'bunker_southern_ufo_facility'],
    );
    expect(
      TacticalSearchEngine.search(unlocked, 'STARLET-MOTEL')
          .map((hit) => hit.id)
          .toList(),
      TacticalSearchEngine.search(unlocked, 'Starlet motel')
          .map((hit) => hit.id)
          .toList(),
    );
    expect(unlocked.any((hit) => hit.id == 'vaultCracker'), isTrue);
    expect(unlocked.any((hit) => hit.id == 'exchange'), isTrue);
    expect(unlocked.any((hit) => hit.id == 'lifeInvader'), isTrue);
    expect(
      TacticalSearchEngine.search(unlocked, 'auto')
          .where((hit) => hit.kind == SpotlightKind.vehicle),
      hasLength(1),
    );
  });

  test('preserves and indexes the loaded mission workaround flag', () {
    final mission = MissionModel.fromJson(const <String, dynamic>{
      'id': 'workaround_mission',
      'title': <String, String>{'de': 'Console', 'en': 'Console'},
      'hasBugWorkaround': true,
    });

    expect(mission.hasBugWorkaroundFlag, isTrue);
  });

  test('searches safe-code and trophy identifiers', () {
    final index = TacticalSearchEngine.buildIndex(
      bundle: testBundle(),
      languageCode: 'de',
      storyShield: const StoryShieldState(
        maxStoryChapter: 2,
        maxSpoilerTier: 2,
      ),
    );
    expect(
      TacticalSearchEngine.search(index, 'safe_delights').first.id,
      'safe_delights',
    );
    expect(
      TacticalSearchEngine.search(index, 'trophy_sunny').first.id,
      'trophy_sunny',
    );
  });

  test('applies shared bilingual category synonyms to the indexed data', () {
    final index = TacticalSearchEngine.buildIndex(
      bundle: testBundle(),
      languageCode: 'de',
      storyShield: const StoryShieldState(
        maxStoryChapter: 2,
        maxSpoilerTier: 2,
      ),
    );
    final aliases = <SpotlightKind, List<String>>{
      SpotlightKind.vehicle: [
        'auto',
        'autos',
        'car',
        'cars',
        'garage',
        'werkstatt',
        'werkstätten',
        'fahrzeug',
        'fahrzeuge',
      ],
      SpotlightKind.weapon: [
        'waffe',
        'waffen',
        'gun',
        'guns',
        'weapon',
        'arsenal',
      ],
      SpotlightKind.code: [
        'safe',
        'safes',
        'tresor',
        'tresore',
        'codes',
        'kombination',
      ],
      SpotlightKind.pin: ['pin', 'pins', 'ort', 'orte'],
      SpotlightKind.trophy: ['trophy', 'trophies', 'achievement', 'trophäen'],
      SpotlightKind.lexicon: ['lexikon', 'lexicon'],
      SpotlightKind.radioStation: ['radio', 'sender', 'stations'],
      SpotlightKind.safehouse: ['safehouse', 'verstecke', 'hideouts'],
    };

    for (final entry in aliases.entries) {
      for (final alias in entry.value) {
        expect(
          TacticalSearchEngine.search(index, alias)
              .any((hit) => hit.kind == entry.key),
          isTrue,
          reason: 'Expected "$alias" to match ${entry.key}',
        );
      }
    }
  });

  test('indexes real lexicon, radio, safehouse and dynamic module labels', () {
    final index = TacticalSearchEngine.buildIndex(
      bundle: const CatalogBundle.empty(),
      languageCode: 'de',
      storyShield: const StoryShieldState(
        maxStoryChapter: 1,
        maxSpoilerTier: 1,
      ),
      moduleCounts: const <String, String>{
        'map': '17 offene Pins',
      },
      activeSafehouse: Safehouse.starfishVilla,
      enablePlayableMinigames: false,
      enableSimulationModules: false,
    );
    expect(
      index.where((hit) => hit.kind == SpotlightKind.lexicon),
      hasLength(lexiconTopics.length),
    );
    expect(
      index.where((hit) => hit.kind == SpotlightKind.radioStation),
      hasLength(ViceFmStation.values.length),
    );
    expect(
      index.where((hit) => hit.kind == SpotlightKind.safehouse),
      hasLength(Safehouse.values.length),
    );
    expect(
      index.singleWhere((hit) => hit.id == HubAction.map.name).title,
      contains('17 offene Pins'),
    );
    expect(index.every((hit) => hit.normalizedTitle != null), isTrue);
  });
}
