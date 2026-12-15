import 'package:flutter/material.dart';

import '../config/app_config.dart';
import '../models/hub_action.dart';
import '../models/lexicon_catalog.dart';
import '../models/radio_catalog.dart';
import '../models/bug_workaround_model.dart';
import '../models/checklist_item_model.dart';
import '../models/cheat_model.dart';
import '../models/localized_text.dart';
import '../models/mission_model.dart';
import '../models/poi_model.dart';
import '../models/safe_code_model.dart';
import '../models/simulation_catalog.dart';
import '../providers/story_shield_provider.dart';
import '../providers/session_profile_provider.dart';
import 'json_catalog_service.dart';
import '../widgets/map/district_dossier.dart';
import '../widgets/map/leonida_geometry.dart';

enum SpotlightKind {
  pin('Karten-Pins', Icons.place_outlined),
  code('Codes', Icons.dialpad_rounded),
  vehicle('Fahrzeuge', Icons.directions_car_filled_outlined),
  weapon('Waffen', Icons.gps_fixed),
  trophy('Trophäen', Icons.emoji_events_outlined),
  cheat('Cheats', Icons.sports_esports_outlined),
  mission('Missionen', Icons.flag_outlined),
  checklist('Checkliste', Icons.checklist_outlined),
  cardSet('Sammelkarten-Sets', Icons.collections_bookmark_outlined),
  workaround('Bug-Hilfen', Icons.build_circle_outlined),
  lexicon('Lexikon', Icons.menu_book_outlined),
  radioStation('Radiosender', Icons.radio_outlined),
  safehouse('Safehouses', Icons.home_work_outlined),
  district('Bezirks-Dossiers', Icons.location_city_outlined),
  module('Bereiche', Icons.apps_outlined);

  const SpotlightKind(this.label, this.icon);

  final String label;
  final IconData icon;
}

@immutable
class SpotlightHit {
  const SpotlightHit({
    required this.kind,
    required this.id,
    required this.title,
    required this.subtitle,
    required this.haystack,
    this.normalizedTitle,
  });

  final SpotlightKind kind;
  final String id;
  final String title;
  final String subtitle;
  final String haystack;
  final String? normalizedTitle;
}

/// Shared, immutable in-memory search index for home quick search and spotlight.
abstract final class TacticalSearchEngine {
  static const Map<String, SpotlightKind> _synonyms = {
    'auto': SpotlightKind.vehicle,
    'autos': SpotlightKind.vehicle,
    'wagen': SpotlightKind.vehicle,
    'car': SpotlightKind.vehicle,
    'cars': SpotlightKind.vehicle,
    'garage': SpotlightKind.vehicle,
    'garages': SpotlightKind.vehicle,
    'werkstatt': SpotlightKind.vehicle,
    'werkstatten': SpotlightKind.vehicle,
    'workshop': SpotlightKind.vehicle,
    'workshops': SpotlightKind.vehicle,
    'fahrzeug': SpotlightKind.vehicle,
    'fahrzeuge': SpotlightKind.vehicle,
    'vehicle': SpotlightKind.vehicle,
    'vehicles': SpotlightKind.vehicle,
    'waffe': SpotlightKind.weapon,
    'waffen': SpotlightKind.weapon,
    'gun': SpotlightKind.weapon,
    'guns': SpotlightKind.weapon,
    'weapon': SpotlightKind.weapon,
    'weapons': SpotlightKind.weapon,
    'arsenal': SpotlightKind.weapon,
    'tresor': SpotlightKind.code,
    'tresore': SpotlightKind.code,
    'code': SpotlightKind.code,
    'codes': SpotlightKind.code,
    'kombination': SpotlightKind.code,
    'kombinationen': SpotlightKind.code,
    'safe': SpotlightKind.code,
    'safes': SpotlightKind.code,
    'pin': SpotlightKind.pin,
    'pins': SpotlightKind.pin,
    'ort': SpotlightKind.pin,
    'orte': SpotlightKind.pin,
    'trophy': SpotlightKind.trophy,
    'trophies': SpotlightKind.trophy,
    'trophaen': SpotlightKind.trophy,
    'achievement': SpotlightKind.trophy,
    'achievements': SpotlightKind.trophy,
    'cheat': SpotlightKind.cheat,
    'cheats': SpotlightKind.cheat,
    'mission': SpotlightKind.mission,
    'missions': SpotlightKind.mission,
    'checklist': SpotlightKind.checklist,
    'bug': SpotlightKind.workaround,
    'bugs': SpotlightKind.workaround,
    'workaround': SpotlightKind.workaround,
    'workarounds': SpotlightKind.workaround,
    'hilfe': SpotlightKind.workaround,
    'lexikon': SpotlightKind.lexicon,
    'lexicon': SpotlightKind.lexicon,
    'sender': SpotlightKind.radioStation,
    'station': SpotlightKind.radioStation,
    'stations': SpotlightKind.radioStation,
    'radio': SpotlightKind.radioStation,
    'safehouse': SpotlightKind.safehouse,
    'safehouses': SpotlightKind.safehouse,
    'versteck': SpotlightKind.safehouse,
    'verstecke': SpotlightKind.safehouse,
    'hideout': SpotlightKind.safehouse,
    'hideouts': SpotlightKind.safehouse,
    'bereich': SpotlightKind.module,
    'bereiche': SpotlightKind.module,
    'module': SpotlightKind.module,
  };

  static String _text(LocalizedText text) => '${text.de} ${text.en}';

  static String normalize(String value) {
    return value
        .toLowerCase()
        .replaceAll('ä', 'ae')
        .replaceAll('ö', 'oe')
        .replaceAll('ü', 'ue')
        .replaceAll('ae', 'a')
        .replaceAll('oe', 'o')
        .replaceAll('ue', 'u')
        .replaceAll('ß', 'ss')
        .replaceAll(RegExp('[áàâãå]'), 'a')
        .replaceAll(RegExp('[éèêë]'), 'e')
        .replaceAll(RegExp('[íìîï]'), 'i')
        .replaceAll(RegExp('[óòôõ]'), 'o')
        .replaceAll(RegExp('[úùû]'), 'u')
        .replaceAll('ç', 'c')
        .replaceAll('ñ', 'n')
        .replaceAll(RegExp(r'[^a-z0-9]+'), ' ')
        .trim()
        .replaceAll(RegExp(r'\s+'), ' ');
  }

  static List<SpotlightHit> buildIndex({
    required CatalogBundle bundle,
    required String languageCode,
    required StoryShieldState storyShield,
    Set<String> sessionUnlocks = const <String>{},
    Map<String, String> moduleCounts = const <String, String>{},
    Safehouse? activeSafehouse,
    bool enablePlayableMinigames = AppConfig.enablePlayableMinigames,
    bool enableSimulationModules = AppConfig.enableSimulationModules,
  }) {
    final hits = <SpotlightHit>[];
    bool visible(int chapter, int tier, String id) {
      if (chapter > storyShield.maxStoryChapter) return false;
      return storyShield.isVisible(storyChapter: chapter, spoilerTier: tier) ||
          sessionUnlocks.contains(id);
    }

    for (final poi in bundle.pois) {
      if (!storyShield.isVisible(
        storyChapter: poi.storyChapter,
        spoilerTier: poi.spoilerTier,
      )) {
        continue;
      }
      hits.add(SpotlightHit(
        kind: SpotlightKind.pin,
        id: poi.id,
        title: poi.title.resolve(languageCode),
        subtitle: poi.category.label.resolve(languageCode),
        haystack: normalize(
          '${poi.title.de} ${poi.title.en} ${poi.description.de} '
          '${poi.description.en} ${_text(poi.hint)} ${_text(poi.reward)} '
          '${poi.category.jsonKey} ${_text(poi.category.label)} '
          '${poi.id} ${poi.idx} '
          '${poi.regionId} ${poi.x} ${poi.y} ${poi.storyChapter} '
          '${poi.spoilerTier} ${poi.isMissable ? 'missable verpassbar' : ''} '
          '${poi.linkedSafeCodeId ?? ''} ${poi.linkedMissionId ?? ''} '
          '${poi.attribution ?? ''}',
        ),
      ));
    }
    for (final code in bundle.safeCodes) {
      if (!visible(code.storyChapter, code.spoilerTier, code.id)) continue;
      final codes = code.combinations
          .map((combo) => '${combo.code} ${_text(combo.label)}')
          .join(' ');
      hits.add(SpotlightHit(
        kind: SpotlightKind.code,
        id: code.id,
        title: code.title.resolve(languageCode),
        subtitle: code.region.resolve(languageCode),
        haystack: normalize(
          '${code.id} ${_text(code.title)} ${_text(code.region)} ${code.regionId} '
          '${code.targetType.name} ${code.targetType.jsonKey} '
          '${_text(code.targetType.label)} '
          '${code.codeType.name} ${code.codeType.jsonKey} '
          '${_text(code.codeType.label)} '
          '${_text(code.focusHint)} ${_text(code.reward)} $codes '
          '${code.storyChapter} ${code.spoilerTier} '
          '${code.canUseStickyBomb ? 'sticky bomb klebebombe' : ''} '
          '${code.expiresAtChapter ?? ''} ${code.linkedPoiId ?? ''}',
        ),
      ));
    }
    for (final vehicle in bundle.vehicles) {
      hits.add(SpotlightHit(
        kind: SpotlightKind.vehicle,
        id: vehicle.name,
        title: vehicle.name,
        subtitle: vehicle.vehicleClass.label,
        haystack: normalize(
          '${vehicle.name} ${vehicle.vehicleClass.name} '
          '${vehicle.vehicleClass.label} ${vehicle.topSpeedKmh} ${vehicle.price} '
          '${vehicle.speed} ${vehicle.acceleration} ${vehicle.handling} '
          '${vehicle.armor}',
        ),
      ));
    }
    for (final weapon in bundle.weapons) {
      hits.add(SpotlightHit(
        kind: SpotlightKind.weapon,
        id: weapon.id,
        title: weapon.name,
        subtitle: weapon.weaponClass.label,
        haystack: normalize(
          '${weapon.id} ${weapon.name} ${weapon.weaponClass.name} '
          '${weapon.weaponClass.label} ${weapon.shape.name} ${weapon.price} '
          '${weapon.damage} ${weapon.rate} ${weapon.accuracy} ${weapon.range}',
        ),
      ));
    }
    for (final trophy in bundle.checklist.trophies) {
      if (!visible(trophy.storyChapter, 0, trophy.id)) continue;
      hits.add(SpotlightHit(
        kind: SpotlightKind.trophy,
        id: trophy.id,
        title: trophy.title.resolve(languageCode),
        subtitle: trophy.description.resolve(languageCode),
        haystack: normalize(
          '${trophy.id} ${_text(trophy.title)} ${_text(trophy.description)} '
          '${trophy.tier.name} ${trophy.tier.jsonKey} '
          '${_text(trophy.tier.label)} '
          '${trophy.isSecret ? 'secret geheim' : ''} ${trophy.storyChapter} '
          '${trophy.linkedChecklistItemId ?? ''}',
        ),
      ));
    }
    for (final cheat in bundle.cheats) {
      if (!visible(cheat.storyChapter, cheat.spoilerTier, cheat.id)) continue;
      hits.add(SpotlightHit(
        kind: SpotlightKind.cheat,
        id: cheat.id,
        title: cheat.title.resolve(languageCode),
        subtitle: cheat.effect.resolve(languageCode),
        haystack: normalize(
          '${cheat.id} ${_text(cheat.title)} ${_text(cheat.effect)} '
          '${cheat.category.name} ${cheat.category.jsonKey} '
          '${_text(cheat.category.label)} '
          '${cheat.sequence.map((direction) => '${direction.name} '
              '${direction.glyph}').join(' ')} '
          '${cheat.isVerified ? 'verified bestätigt' : ''} '
          '${cheat.requiresPostGame ? 'postgame endgame' : ''} '
          '${cheat.disablesSavingAndTrophies ? 'saving trophies' : ''} '
          '${cheat.storyChapter} ${cheat.spoilerTier} ${_text(cheat.note)}',
        ),
      ));
    }
    for (final mission in bundle.missions) {
      if (!visible(mission.chapter, mission.spoilerTier, mission.id)) continue;
      hits.add(SpotlightHit(
        kind: SpotlightKind.mission,
        id: mission.id,
        title: mission.title.resolve(languageCode),
        subtitle: mission.protagonist.label.resolve(languageCode),
        haystack: normalize(
          '${mission.id} ${mission.globalOrder} ${mission.chapter} '
          '${mission.orderInChapter} ${mission.type.name} '
          '${mission.type.jsonKey} '
          '${_text(mission.type.label)} ${_text(mission.title)} '
          '${mission.protagonist.name} ${mission.protagonist.jsonKey} '
          '${_text(mission.protagonist.label)} '
          '${mission.regionId} ${mission.spoilerTier} '
          '${mission.isPointOfNoReturn ? 'point of no return ponr' : ''} '
          '${_text(mission.ponrWarning)} ${_text(mission.financialWarning)} '
          '${_text(mission.mechanicsNote)} ${mission.missableItemIds.join(' ')} '
          '${mission.linkedBugWorkaroundIds.join(' ')} '
          '${mission.hasBugWorkaroundFlag || mission.hasBugWorkaround ? 'bug workaround' : ''} '
          '${mission.recommendedSaveSlot ?? ''} ${mission.linkedPoiId ?? ''}',
        ),
      ));
    }
    for (final item in bundle.checklist.items) {
      if (item.storyChapter > storyShield.maxStoryChapter) continue;
      hits.add(SpotlightHit(
        kind: SpotlightKind.checklist,
        id: item.id,
        title: item.title.resolve(languageCode),
        subtitle: item.group.label.resolve(languageCode),
        haystack: normalize(
          '${item.id} ${item.group.name} ${item.group.jsonKey} '
          '${_text(item.group.label)} '
          '${_text(item.title)} ${_text(item.note)} ${item.requiredCount} '
          '${item.totalAvailable} ${item.unit.name} ${item.unit.jsonKey} '
          '${item.storyChapter} ${item.linkedPoiCategoryKey ?? ''}',
        ),
      ));
    }
    for (final cardSet in bundle.checklist.cardSets) {
      hits.add(SpotlightHit(
        kind: SpotlightKind.cardSet,
        id: cardSet.id,
        title: cardSet.title.resolve(languageCode),
        subtitle: cardSet.skipReason.resolve(languageCode),
        haystack: normalize(
          '${cardSet.id} ${_text(cardSet.title)} ${cardSet.cardCount} '
          '${cardSet.recommendedToSkip ? 'skip überspringen' : ''} '
          '${_text(cardSet.skipReason)}',
        ),
      ));
    }
    for (final workaround in bundle.bugWorkarounds) {
      if (!visible(
        workaround.storyChapter,
        workaround.spoilerTier,
        workaround.id,
      )) {
        continue;
      }
      hits.add(SpotlightHit(
        kind: SpotlightKind.workaround,
        id: workaround.id,
        title: workaround.title.resolve(languageCode),
        subtitle: workaround.platform.label.resolve(languageCode),
        haystack: normalize(
          '${workaround.id} ${workaround.errorCode ?? ''} '
          '${_text(workaround.title)} ${_text(workaround.symptom)} '
          '${workaround.platform.name} ${workaround.platform.jsonKey} '
          '${_text(workaround.platform.label)} '
          '${workaround.severity.name} ${workaround.severity.jsonKey} '
          '${_text(workaround.severity.label)} '
          '${workaround.status.name} ${workaround.status.jsonKey} '
          '${_text(workaround.status.label)} '
          '${workaround.affectedPatch} ${workaround.fixedInPatch ?? ''} '
          '${_text(workaround.dangerWarning)} ${workaround.storyChapter} '
          '${workaround.spoilerTier} ${workaround.linkedMissionIds.join(' ')} '
          '${workaround.solutions.map((solution) => [
                _text(solution.title),
                solution.isEmergencyBypass ? 'emergency bypass notfall' : '',
                _text(solution.warning),
                ...solution.steps.map(_text),
              ].join(' ')).join(' ')}',
        ),
      ));
    }
    for (final topic in lexiconTopics) {
      hits.add(SpotlightHit(
        kind: SpotlightKind.lexicon,
        id: topic.title,
        title: topic.title,
        subtitle: '${topic.tips.length} Tipps',
        haystack: normalize('${topic.title} ${topic.tips.join(' ')}'),
      ));
    }
    for (final station in ViceFmStation.values) {
      final trackText = station.playlist
          .map((track) => '${track.title} ${track.artist} ${track.vibe}')
          .join(' ');
      hits.add(SpotlightHit(
        kind: SpotlightKind.radioStation,
        id: station.name,
        title: station.title,
        subtitle: '${station.format} · ${station.frequency}',
        haystack: normalize(
          '${station.name} ${station.title} ${station.frequency} '
          '${station.format} ${station.hostLine} $trackText',
        ),
      ));
    }
    for (final safehouse in Safehouse.values) {
      final isActive = safehouse == activeSafehouse;
      hits.add(SpotlightHit(
        kind: SpotlightKind.safehouse,
        id: safehouse.name,
        title: safehouse.label,
        subtitle: isActive ? 'Aktives Safehouse' : 'Safehouse',
        haystack: normalize(
          '${safehouse.name} ${safehouse.label} ${safehouse.point.dx} '
          '${safehouse.point.dy}',
        ),
      ));
    }
    for (final district in LeonidaGeometry.districts) {
      final dossier = kDistrictDossiers[district.id];
      if (dossier == null) continue;
      hits.add(SpotlightHit(
        kind: SpotlightKind.district,
        id: district.id,
        title: district.name,
        subtitle: dossier.tagline,
        haystack: normalize(
          '${district.id} ${district.name} ${dossier.tagline} ${dossier.atmosphere} '
          '${dossier.characters.join(' ')} ${dossier.secrets.join(' ')} '
          '${dossier.activities.join(' ')} ${dossier.vehicles.join(' ')}',
        ),
      ));
    }
    for (final entry in hubActionEntries) {
      final id = entry.action.name;
      if (entry.action == HubAction.vaultCracker &&
          !enablePlayableMinigames) {
        continue;
      }
      if ((entry.action == HubAction.exchange ||
              entry.action == HubAction.lifeInvader) &&
          !enableSimulationModules) {
        continue;
      }
      final count = moduleCounts[id] ?? '';
      hits.add(SpotlightHit(
        kind: SpotlightKind.module,
        id: id,
        title: count.isEmpty ? entry.label : '${entry.label} · $count',
        subtitle: count,
        haystack: normalize('${entry.action.name} ${entry.label} $count'),
      ));
    }
    return List<SpotlightHit>.unmodifiable([
      for (final hit in hits)
        SpotlightHit(
          kind: hit.kind,
          id: hit.id,
          title: hit.title,
          subtitle: hit.subtitle,
          haystack: hit.haystack,
          normalizedTitle: normalize(hit.title),
        ),
    ]);
  }

  static List<SpotlightHit> search(List<SpotlightHit> index, String query) {
    final normalized = normalize(query);
    if (normalized.isEmpty) return const <SpotlightHit>[];
    final tokens = normalized.split(' ');
    final matches = <({int rank, int index, SpotlightHit hit})>[];
    for (var indexInList = 0; indexInList < index.length; indexInList++) {
      final hit = index[indexInList];
      final matchesQuery = tokens.every((token) {
        final category = _synonyms[token];
        return hit.haystack.contains(token) || category == hit.kind;
      });
      if (!matchesQuery) continue;

      final title = hit.normalizedTitle ?? normalize(hit.title);
      final rank = title == normalized
          ? 0
          : title.startsWith(normalized)
              ? 1
              : tokens.every((token) => title.contains(token))
                  ? 2
                  : title.contains(normalized)
                      ? 3
                      : 4;
      matches.add((rank: rank, index: indexInList, hit: hit));
    }
    matches.sort((a, b) {
      final rankOrder = a.rank.compareTo(b.rank);
      return rankOrder != 0 ? rankOrder : a.index.compareTo(b.index);
    });
    return matches.map((entry) => entry.hit).toList(growable: false);
  }

}
