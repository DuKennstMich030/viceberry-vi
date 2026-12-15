import 'package:flutter/foundation.dart';

import 'localized_text.dart';

/// Art des Missions-Eintrags (reguläre Hauptmission vs. Kapitel-5-Story-Task).
enum MissionType {
  mainStory('main_story', LocalizedText(de: 'Hauptmission', en: 'Main Mission')),
  storyTask('story_task', LocalizedText(de: 'Story-Aufgabe', en: 'Story Task'));

  const MissionType(this.jsonKey, this.label);

  final String jsonKey;
  final LocalizedText label;

  static MissionType fromKey(String? rawKey) {
    final normalized = rawKey?.trim().toLowerCase() ?? '';
    for (final value in MissionType.values) {
      if (value.jsonKey == normalized) return value;
    }
    return MissionType.mainStory;
  }
}

/// Spielbarer Protagonist einer Mission (wichtig für Trennungsphasen in K2 & K4).
enum MissionProtagonist {
  jason('jason', LocalizedText(de: 'Jason', en: 'Jason')),
  lucia('lucia', LocalizedText(de: 'Lucia', en: 'Lucia')),
  both('both', LocalizedText(de: 'Jason & Lucia', en: 'Jason & Lucia')),
  switchable(
    'switchable',
    LocalizedText(de: 'Frei wechselbar', en: 'Switchable'),
  );

  const MissionProtagonist(this.jsonKey, this.label);

  final String jsonKey;
  final LocalizedText label;

  static MissionProtagonist fromKey(String? rawKey) {
    final normalized = rawKey?.trim().toLowerCase() ?? '';
    for (final value in MissionProtagonist.values) {
      if (value.jsonKey == normalized) return value;
    }
    return MissionProtagonist.both;
  }
}

/// Datenmodell für eine Hauptmission oder Story-Aufgabe inkl. PONR-,
/// Finanz-, Missable- und Bug-Workaround-Warnungen.
@immutable
class MissionModel {
  const MissionModel({
    required this.id,
    required this.globalOrder,
    required this.chapter,
    required this.orderInChapter,
    required this.type,
    required this.title,
    required this.protagonist,
    required this.regionId,
    required this.spoilerTier,
    required this.isPointOfNoReturn,
    this.hasBugWorkaroundFlag = false,
    required this.ponrWarning,
    required this.financialWarning,
    required this.mechanicsNote,
    required this.missableItemIds,
    required this.linkedBugWorkaroundIds,
    this.recommendedSaveSlot,
    this.linkedPoiId,
  });

  factory MissionModel.fromJson(Map<String, dynamic> json) {
    return MissionModel(
      id: (json['id'] as String?)?.trim() ?? '',
      globalOrder: (json['globalOrder'] as num?)?.toInt() ?? 0,
      chapter: ((json['chapter'] as num?)?.toInt() ?? 1).clamp(1, 5),
      orderInChapter: (json['orderInChapter'] as num?)?.toInt() ?? 1,
      type: MissionType.fromKey(json['type'] as String?),
      title: LocalizedText.fromJson(json['title']),
      protagonist: MissionProtagonist.fromKey(json['protagonist'] as String?),
      regionId: (json['regionId'] as String?)?.trim() ?? 'leonida',
      spoilerTier: ((json['spoilerTier'] as num?)?.toInt() ?? 1).clamp(0, 3),
      isPointOfNoReturn: json['isPointOfNoReturn'] == true,
      hasBugWorkaroundFlag: json['hasBugWorkaround'] == true,
      ponrWarning: LocalizedText.fromJson(json['ponrWarning']),
      financialWarning: LocalizedText.fromJson(json['financialWarning']),
      mechanicsNote: LocalizedText.fromJson(json['mechanicsNote']),
      missableItemIds: _parseStringList(json['missableItemIds']),
      linkedBugWorkaroundIds: _parseStringList(json['linkedBugWorkaroundIds']),
      recommendedSaveSlot: (json['recommendedSaveSlot'] as num?)?.toInt(),
      linkedPoiId: (json['linkedPoiId'] as String?)?.trim(),
    );
  }

  final String id;
  final int globalOrder;
  final int chapter;
  final int orderInChapter;
  final MissionType type;
  final LocalizedText title;
  final MissionProtagonist protagonist;
  final String regionId;
  final int spoilerTier;
  final bool isPointOfNoReturn;
  final bool hasBugWorkaroundFlag;
  final LocalizedText ponrWarning;
  final LocalizedText financialWarning;
  final LocalizedText mechanicsNote;
  final List<String> missableItemIds;
  final List<String> linkedBugWorkaroundIds;
  final int? recommendedSaveSlot;
  final String? linkedPoiId;

  bool get hasMissables => missableItemIds.isNotEmpty;

  bool get hasBugWorkaround => linkedBugWorkaroundIds.isNotEmpty;

  bool get hasAnyAlert =>
      isPointOfNoReturn ||
      hasMissables ||
      hasBugWorkaround ||
      ponrWarning.isNotEmpty ||
      financialWarning.isNotEmpty;

  /// Durchsucht Titel (DE/EN), Warnungen, Mechanik-Notizen und Missionsnummer.
  bool matchesSearch(String query) {
    final normalized = query.trim().toLowerCase();
    if (normalized.isEmpty) return true;

    return title.matchesQuery(normalized) ||
        ponrWarning.matchesQuery(normalized) ||
        financialWarning.matchesQuery(normalized) ||
        mechanicsNote.matchesQuery(normalized) ||
        protagonist.label.matchesQuery(normalized) ||
        globalOrder.toString() == normalized;
  }

  static List<String> _parseStringList(dynamic raw) {
    if (raw is! List) return const <String>[];
    final result = <String>[];
    for (final item in raw) {
      if (item is String && item.trim().isNotEmpty) {
        result.add(item.trim());
      }
    }
    return List<String>.unmodifiable(result);
  }
}
