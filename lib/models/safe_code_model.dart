import 'package:flutter/foundation.dart';

import 'localized_text.dart';

/// Art des Zielobjekts im Code-Tresor.
enum SafeTargetType {
  safe('safe', LocalizedText(de: 'Safe', en: 'Safe')),
  door('door', LocalizedText(de: 'Tür-Keypad', en: 'Door Keypad')),
  garage('garage', LocalizedText(de: 'Garage', en: 'Garage')),
  bunker('bunker', LocalizedText(de: 'Bunker', en: 'Bunker')),
  mixed('mixed', LocalizedText(de: 'Tür & Safe', en: 'Door & Safe'));

  const SafeTargetType(this.jsonKey, this.label);

  final String jsonKey;
  final LocalizedText label;

  static SafeTargetType fromKey(String? rawKey) {
    final normalized = rawKey?.trim().toLowerCase() ?? '';
    for (final value in SafeTargetType.values) {
      if (value.jsonKey == normalized) return value;
    }
    return SafeTargetType.safe;
  }
}

/// Mechanik-Typ der Zahlenkombination (Fixcode vs. Erst-Raub vs. Pool vs. Variabel).
enum SafeCodeType {
  fixed('fixed', LocalizedText(de: 'Fixcode', en: 'Fixed Code')),
  firstTimeFixed(
    'first_time_fixed',
    LocalizedText(de: 'Erst-Raub fix', en: '1st Heist Fixed'),
  ),
  rotatingPool(
    'rotating_pool',
    LocalizedText(de: 'Code-Pool', en: 'Code Pool'),
  ),
  dynamic('dynamic', LocalizedText(de: 'Variabel', en: 'Dynamic'));

  const SafeCodeType(this.jsonKey, this.label);

  final String jsonKey;
  final LocalizedText label;

  static SafeCodeType fromKey(String? rawKey) {
    final normalized = rawKey?.trim().toLowerCase() ?? '';
    for (final value in SafeCodeType.values) {
      if (value.jsonKey == normalized) return value;
    }
    return SafeCodeType.fixed;
  }
}

/// Einzelne Zahlen- oder Passwortkombination (bewahrt führende Nullen strikt als `String`).
@immutable
class CodeCombination {
  const CodeCombination({
    required this.label,
    required this.code,
  });

  factory CodeCombination.fromJson(Map<String, dynamic> json) {
    return CodeCombination(
      label: LocalizedText.fromJson(json['label']),
      code: (json['code'] ?? '').toString().trim(),
    );
  }

  final LocalizedText label;
  final String code;

  Map<String, dynamic> toJson() => <String, dynamic>{
        'label': label.toJson(),
        'code': code,
      };
}

/// Datenmodell für einen Eintrag im 1-Tap Safe-, Tür- & Bunker-Code-Tresor.
@immutable
class SafeCodeModel {
  const SafeCodeModel({
    required this.id,
    required this.title,
    required this.region,
    required this.regionId,
    required this.targetType,
    required this.codeType,
    required this.combinations,
    required this.focusHint,
    required this.reward,
    required this.canUseStickyBomb,
    required this.storyChapter,
    required this.spoilerTier,
    this.expiresAtChapter,
    this.linkedPoiId,
  });

  factory SafeCodeModel.fromJson(Map<String, dynamic> json) {
    final rawCombos = json['combinations'];
    final combos = <CodeCombination>[];
    if (rawCombos is List) {
      for (final item in rawCombos) {
        if (item is Map<String, dynamic>) {
          combos.add(CodeCombination.fromJson(item));
        } else if (item is Map) {
          combos.add(CodeCombination.fromJson(Map<String, dynamic>.from(item)));
        }
      }
    }

    return SafeCodeModel(
      id: (json['id'] as String?)?.trim() ?? '',
      title: LocalizedText.fromJson(json['title']),
      region: LocalizedText.fromJson(json['region']),
      regionId: (json['regionId'] as String?)?.trim() ?? 'leonida',
      targetType: SafeTargetType.fromKey(json['targetType'] as String?),
      codeType: SafeCodeType.fromKey(json['codeType'] as String?),
      combinations: List<CodeCombination>.unmodifiable(combos),
      focusHint: LocalizedText.fromJson(json['focusHint']),
      reward: LocalizedText.fromJson(json['reward']),
      canUseStickyBomb: json['canUseStickyBomb'] == true,
      storyChapter: ((json['storyChapter'] as num?)?.toInt() ?? 1).clamp(1, 5),
      spoilerTier: ((json['spoilerTier'] as num?)?.toInt() ?? 0).clamp(0, 3),
      expiresAtChapter: (json['expiresAtChapter'] as num?)?.toInt(),
      linkedPoiId: (json['linkedPoiId'] as String?)?.trim(),
    );
  }

  final String id;
  final LocalizedText title;
  final LocalizedText region;
  final String regionId;
  final SafeTargetType targetType;
  final SafeCodeType codeType;
  final List<CodeCombination> combinations;
  final LocalizedText focusHint;
  final LocalizedText reward;
  final bool canUseStickyBomb;
  final int storyChapter;
  final int spoilerTier;
  final int? expiresAtChapter;
  final String? linkedPoiId;

  /// Prüft, ob dieser Code/Ort ab dem gewählten Kapitel verfallen ist (z. B. LaPerle Garage ab K4).
  bool isExpiredAt(int currentChapter) {
    final expiry = expiresAtChapter;
    return expiry != null && currentChapter >= expiry;
  }

  /// Durchsucht zweisprachig Titel, Region, Fokus-Hinweis, Beute und alle Ziffernfolgen.
  bool matchesSearch(String query) {
    final normalized = query.trim().toLowerCase();
    if (normalized.isEmpty) return true;

    if (title.matchesQuery(normalized) ||
        region.matchesQuery(normalized) ||
        focusHint.matchesQuery(normalized) ||
        reward.matchesQuery(normalized)) {
      return true;
    }

    for (final combo in combinations) {
      if (combo.code.toLowerCase().contains(normalized) ||
          combo.label.matchesQuery(normalized)) {
        return true;
      }
    }
    return false;
  }
}
