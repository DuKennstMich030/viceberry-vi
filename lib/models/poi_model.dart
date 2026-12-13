import 'package:flutter/foundation.dart';

import 'localized_text.dart';

/// Kategorien aller Karten-Pins auf der Offline-Karte.
///
/// Jede Kategorie besitzt eine feste Bit-Position für die 64-Bit-Bitmaske
/// (`activeCategoryMask`) sowie einen zugeordneten `spriteIndex` für den
/// 512×512-GPU-Sprite-Atlas (`Canvas.drawRawAtlas`).
enum PoiCategory {
  safe(
    'safe',
    LocalizedText(de: 'Safes & Tresore', en: 'Safes & Vaults'),
  ),
  keypadDoor(
    'keypad_door',
    LocalizedText(de: 'Türen, Garagen & Bunker', en: 'Doors, Garages & Bunkers'),
  ),
  collectibleCard(
    'collectible_card',
    LocalizedText(de: 'Sammelkarten', en: 'Collectible Cards'),
  ),
  cocaineFlamingo(
    'cocaine_flamingo',
    LocalizedText(de: 'Kokain-Flamingos', en: 'Cocaine Flamingos'),
  ),
  publication(
    'publication',
    LocalizedText(de: 'Publikationen', en: 'Publications'),
  ),
  meditation(
    'meditation',
    LocalizedText(de: 'Meditationen', en: 'Meditations'),
  ),
  wainkScan(
    'waink_scan',
    LocalizedText(de: 'Umgebungs-Scans', en: 'Environment Scans'),
  ),
  underwater(
    'underwater',
    LocalizedText(de: 'Unterwasser-Orte', en: 'Underwater Locations'),
  ),
  missable(
    'missable',
    LocalizedText(de: 'Verpassbar', en: 'Missables'),
  ),
  stuntJump(
    'stunt_jump',
    LocalizedText(de: 'Stunt-Sprünge', en: 'Stunt Jumps'),
  ),
  underBridge(
    'under_bridge',
    LocalizedText(de: 'Unter Brücken', en: 'Under Bridges'),
  ),
  knifeFlight(
    'knife_flight',
    LocalizedText(de: 'Messerflüge', en: 'Knife Flights'),
  ),
  baseJump(
    'base_jump',
    LocalizedText(de: 'Base-Jumps', en: 'Base Jumps'),
  ),
  robbery(
    'robbery',
    LocalizedText(de: 'Raubüberfälle', en: 'Robberies'),
  ),
  gangOp(
    'gang_op',
    LocalizedText(de: 'Gang-Operationen', en: 'Gang Ops'),
  ),
  weapon(
    'weapon',
    LocalizedText(de: 'Waffen-Funde', en: 'Weapons'),
  ),
  shootingRange(
    'shooting_range',
    LocalizedText(de: 'Schießstände', en: 'Shooting Ranges'),
  ),
  droneRace(
    'drone_race',
    LocalizedText(de: 'Drohnenrennen', en: 'Drone Races'),
  ),
  hunting(
    'hunting',
    LocalizedText(de: 'Jagd-Gebiete', en: 'Hunting'),
  ),
  safehouse(
    'safehouse',
    LocalizedText(de: 'Verstecke', en: 'Safehouses'),
  ),
  shop(
    'shop',
    LocalizedText(de: 'Läden & Werkstätten', en: 'Shops & Garages'),
  ),
  other(
    'other',
    LocalizedText(de: 'Sonstiges', en: 'Other'),
  );

  const PoiCategory(this.jsonKey, this.label);

  final String jsonKey;
  final LocalizedText label;

  /// Eindeutige 64-Bit-Flag für die O(1)-Bitmasken-Filterung.
  int get bitMask => 1 << index;

  /// Index der Zelle im 8×8-Sprite-Atlas (`pin_atlas_512.png`).
  int get spriteIndex => index;

  /// Bitmaske mit allen aktivierten Kategorien.
  static int get allMask => (1 << PoiCategory.values.length) - 1;

  static PoiCategory fromKey(String? rawKey) {
    final normalized = rawKey?.trim().toLowerCase() ?? '';
    for (final category in PoiCategory.values) {
      if (category.jsonKey == normalized) {
        return category;
      }
    }
    return PoiCategory.other;
  }
}

/// Kompakter In-Memory-Eintrag für 3.343+ Karten-Pins (< 0,5 MB RAM).
///
/// Enthält bewusst keine langen Beschreibungstexte — diese werden erst beim
/// Antippen eines Pins on-demand über [PoiDetail] geladen.
@immutable
class PoiIndexEntry {
  const PoiIndexEntry({
    required this.id,
    required this.idx,
    required this.x,
    required this.y,
    required this.category,
    required this.regionId,
    required this.spoilerTier,
    required this.storyChapter,
    required this.isMissable,
  });

  factory PoiIndexEntry.fromJson(
    Map<String, dynamic> json, {
    int fallbackIdx = 0,
  }) {
    final idx = (json['idx'] as num?)?.toInt() ?? fallbackIdx;
    final rawId = (json['id'] as String?)?.trim();
    return PoiIndexEntry(
      id: (rawId != null && rawId.isNotEmpty) ? rawId : 'poi_$idx',
      idx: idx,
      x: ((json['x'] as num?)?.toDouble() ?? 500.0).clamp(0.0, 1000.0),
      y: ((json['y'] as num?)?.toDouble() ?? 500.0).clamp(0.0, 1000.0),
      category: PoiCategory.fromKey(json['category'] as String?),
      regionId: (json['regionId'] as String?)?.trim() ?? 'leonida',
      spoilerTier: ((json['spoilerTier'] as num?)?.toInt() ?? 0).clamp(0, 3),
      storyChapter: ((json['storyChapter'] as num?)?.toInt() ?? 1).clamp(1, 5),
      isMissable: json['isMissable'] == true,
    );
  }

  final String id;

  /// 0-basierter Index für das kompakte `Uint8List`-Abgehakt-Bitset.
  final int idx;

  /// Normierte X-Koordinate im Bereich `0.0..1000.0`.
  final double x;

  /// Normierte Y-Koordinate im Bereich `0.0..1000.0`.
  final double y;

  final PoiCategory category;
  final String regionId;
  final int spoilerTier;
  final int storyChapter;
  final bool isMissable;

  /// Skaliert die normierte `0..1000`-X-Koordinate auf die aktuelle Kartenbreite.
  double toMapPixelX(double mapDimensionPx) => (x / 1000.0) * mapDimensionPx;

  /// Skaliert die normierte `0..1000`-Y-Koordinate auf die aktuelle Kartenhöhe.
  double toMapPixelY(double mapDimensionPx) => (y / 1000.0) * mapDimensionPx;

  /// Verzögerungsfreie In-Memory-Filterprüfung ohne Disk-I/O.
  bool matchesFilter({
    required int activeCategoryMask,
    required int maxStoryChapter,
    required int maxSpoilerTier,
    required bool hideCompleted,
    required bool isCompleted,
  }) {
    final isMissableOnly = activeCategoryMask == PoiCategory.missable.bitMask;
    if (isMissableOnly) {
      if (!isMissable && category != PoiCategory.missable) return false;
    } else if ((activeCategoryMask & category.bitMask) == 0) {
      return false;
    }
    if (hideCompleted && isCompleted) {
      return false;
    }
    if (storyChapter > maxStoryChapter) {
      return false;
    }
    if (spoilerTier > 0 && spoilerTier > maxSpoilerTier) {
      return false;
    }
    return true;
  }
}

/// Vollständige Detail-Daten für genau einen angetippten Karten-Pin (On-Demand).
@immutable
class PoiDetail extends PoiIndexEntry {
  const PoiDetail({
    required super.id,
    required super.idx,
    required super.x,
    required super.y,
    required super.category,
    required super.regionId,
    required super.spoilerTier,
    required super.storyChapter,
    required super.isMissable,
    required this.title,
    required this.description,
    required this.hint,
    required this.reward,
    this.linkedSafeCodeId,
    this.linkedMissionId,
    this.attribution,
  });

  factory PoiDetail.fromJson(
    Map<String, dynamic> json, {
    int fallbackIdx = 0,
  }) {
    final base = PoiIndexEntry.fromJson(json, fallbackIdx: fallbackIdx);
    return PoiDetail(
      id: base.id,
      idx: base.idx,
      x: base.x,
      y: base.y,
      category: base.category,
      regionId: base.regionId,
      spoilerTier: base.spoilerTier,
      storyChapter: base.storyChapter,
      isMissable: base.isMissable,
      title: LocalizedText.fromJson(json['title']),
      description: LocalizedText.fromJson(json['description']),
      hint: LocalizedText.fromJson(json['hint']),
      reward: LocalizedText.fromJson(json['reward']),
      linkedSafeCodeId: (json['linkedSafeCodeId'] as String?)?.trim(),
      linkedMissionId: (json['linkedMissionId'] as String?)?.trim(),
      attribution: (json['attribution'] as String?)?.trim(),
    );
  }

  final LocalizedText title;
  final LocalizedText description;
  final LocalizedText hint;
  final LocalizedText reward;
  final String? linkedSafeCodeId;
  final String? linkedMissionId;
  final String? attribution;
}
