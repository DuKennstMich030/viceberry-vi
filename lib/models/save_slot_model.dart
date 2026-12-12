import 'package:flutter/foundation.dart';

import 'localized_text.dart';

/// Rolle eines gespiegelten Konsolen-Speicherplatzes im 10+5-System.
enum SaveSlotRole {
  chapterStartAnchor(
    'chapter_start_anchor',
    LocalizedText(de: 'Kapitel-Start-Anker', en: 'Chapter Start Anchor'),
  ),
  chapterPonrAnchor(
    'chapter_ponr_anchor',
    LocalizedText(de: 'PONR-Anker', en: 'PONR Anchor'),
  ),
  rotating(
    'rotating',
    LocalizedText(de: 'Rotierender Slot', en: 'Rotating Slot'),
  ),
  preCheatAnchor(
    'pre_cheat_anchor',
    LocalizedText(de: 'Pre-Cheat-Anker', en: 'Pre-Cheat Anchor'),
  );

  const SaveSlotRole(this.jsonKey, this.label);

  final String jsonKey;
  final LocalizedText label;

  static SaveSlotRole fromKey(String key) {
    for (final role in SaveSlotRole.values) {
      if (role.jsonKey == key) return role;
    }
    return SaveSlotRole.rotating;
  }
}

/// Lokale Spiegelung eines der 15 manuellen Konsolen-Speicherplätze.
@immutable
class SaveSlotModel {
  const SaveSlotModel({
    required this.slotNumber,
    required this.role,
    required this.chapter,
    required this.defaultLabel,
    this.isOccupied = false,
    this.isLocked = false,
    this.customTitle = '',
    this.note = '',
    this.updatedAt,
  });

  final int slotNumber;
  final SaveSlotRole role;
  final int chapter;
  final LocalizedText defaultLabel;
  final bool isOccupied;
  final bool isLocked;
  final String customTitle;
  final String note;
  final DateTime? updatedAt;

  String displayTitle(String languageCode) {
    final trimmed = customTitle.trim();
    if (trimmed.isNotEmpty) return trimmed;
    return defaultLabel.resolve(languageCode);
  }

  SaveSlotModel copyWith({
    int? slotNumber,
    SaveSlotRole? role,
    int? chapter,
    LocalizedText? defaultLabel,
    bool? isOccupied,
    bool? isLocked,
    String? customTitle,
    String? note,
    DateTime? updatedAt,
    bool clearUpdatedAt = false,
  }) {
    return SaveSlotModel(
      slotNumber: slotNumber ?? this.slotNumber,
      role: role ?? this.role,
      chapter: chapter ?? this.chapter,
      defaultLabel: defaultLabel ?? this.defaultLabel,
      isOccupied: isOccupied ?? this.isOccupied,
      isLocked: isLocked ?? this.isLocked,
      customTitle: customTitle ?? this.customTitle,
      note: note ?? this.note,
      updatedAt: clearUpdatedAt ? null : (updatedAt ?? this.updatedAt),
    );
  }

  /// Standard-Belegung der 15 Konsolen-Speicherplätze nach dem 10+5-System.
  static List<SaveSlotModel> defaultSlots() {
    return const <SaveSlotModel>[
      SaveSlotModel(
        slotNumber: 1,
        role: SaveSlotRole.chapterStartAnchor,
        chapter: 1,
        defaultLabel: LocalizedText(
          de: 'Kapitel 1 – Start-Anker',
          en: 'Chapter 1 – Start Anchor',
        ),
      ),
      SaveSlotModel(
        slotNumber: 2,
        role: SaveSlotRole.chapterPonrAnchor,
        chapter: 1,
        defaultLabel: LocalizedText(
          de: 'K1 PONR: Vor Touristenfalle (\$5.000 Family Savings)',
          en: 'Ch.1 PONR: Pre-Tourist Trap (\$5,000 Family Savings)',
        ),
      ),
      SaveSlotModel(
        slotNumber: 3,
        role: SaveSlotRole.chapterStartAnchor,
        chapter: 2,
        defaultLabel: LocalizedText(
          de: 'Kapitel 2 – Start-Anker',
          en: 'Chapter 2 – Start Anchor',
        ),
      ),
      SaveSlotModel(
        slotNumber: 4,
        role: SaveSlotRole.chapterPonrAnchor,
        chapter: 2,
        defaultLabel: LocalizedText(
          de: 'K2 PONR: Vor Check-out (\$15k Checking + \$900 bar)',
          en: 'Ch.2 PONR: Pre-Checking Out (\$15k Checking + \$900 cash)',
        ),
      ),
      SaveSlotModel(
        slotNumber: 5,
        role: SaveSlotRole.chapterStartAnchor,
        chapter: 3,
        defaultLabel: LocalizedText(
          de: 'Kapitel 3 – Start-Anker (Vice City)',
          en: 'Chapter 3 – Start Anchor (Vice City)',
        ),
      ),
      SaveSlotModel(
        slotNumber: 6,
        role: SaveSlotRole.chapterPonrAnchor,
        chapter: 3,
        defaultLabel: LocalizedText(
          de: 'K3 PONR: Vor Kartellüberfall (LaPerle 92665 erledigt)',
          en: 'Ch.3 PONR: Pre-Cartel Heist (LaPerle 92665 done)',
        ),
      ),
      SaveSlotModel(
        slotNumber: 7,
        role: SaveSlotRole.chapterStartAnchor,
        chapter: 4,
        defaultLabel: LocalizedText(
          de: 'Kapitel 4 – Start-Anker',
          en: 'Chapter 4 – Start Anchor',
        ),
      ),
      SaveSlotModel(
        slotNumber: 8,
        role: SaveSlotRole.chapterPonrAnchor,
        chapter: 4,
        defaultLabel: LocalizedText(
          de: 'K4 PONR: Vor Sunset (\$75k Checking / Bad Driver!)',
          en: 'Ch.4 PONR: Pre-Sunset (\$75k Checking / Bad Driver!)',
        ),
      ),
      SaveSlotModel(
        slotNumber: 9,
        role: SaveSlotRole.chapterStartAnchor,
        chapter: 5,
        defaultLabel: LocalizedText(
          de: 'K5 Start-Anker: Vor Ausgeflogen (Kleiderschrank-Schutz)',
          en: 'Ch.5 Start Anchor: Pre-Bird in the Hand (Wardrobe Guard)',
        ),
      ),
      SaveSlotModel(
        slotNumber: 10,
        role: SaveSlotRole.chapterPonrAnchor,
        chapter: 5,
        defaultLabel: LocalizedText(
          de: 'K5 Finale PONR: Vor Honest Abe (\$150k Fee) & Schutzhaft',
          en: 'Ch.5 Finale PONR: Pre-Honest Abe (\$150k Fee) & Custody',
        ),
      ),
      SaveSlotModel(
        slotNumber: 11,
        role: SaveSlotRole.rotating,
        chapter: 1,
        defaultLabel: LocalizedText(
          de: 'Rotierender Slot A (Aktuelle Sitzung)',
          en: 'Rotating Slot A (Current Session)',
        ),
      ),
      SaveSlotModel(
        slotNumber: 12,
        role: SaveSlotRole.rotating,
        chapter: 1,
        defaultLabel: LocalizedText(
          de: 'Rotierender Slot B (Vor Überfällen)',
          en: 'Rotating Slot B (Pre-Robbery)',
        ),
      ),
      SaveSlotModel(
        slotNumber: 13,
        role: SaveSlotRole.rotating,
        chapter: 1,
        defaultLabel: LocalizedText(
          de: 'Rotierender Slot C (Sammel-Tour)',
          en: 'Rotating Slot C (Collectible Run)',
        ),
      ),
      SaveSlotModel(
        slotNumber: 14,
        role: SaveSlotRole.rotating,
        chapter: 1,
        defaultLabel: LocalizedText(
          de: 'Rotierender Slot D (Reserve)',
          en: 'Rotating Slot D (Reserve)',
        ),
      ),
      SaveSlotModel(
        slotNumber: 15,
        role: SaveSlotRole.preCheatAnchor,
        chapter: 1,
        defaultLabel: LocalizedText(
          de: 'Pre-Cheat-Anker (Sauberer Trophäen-Stand)',
          en: 'Pre-Cheat Anchor (Clean Trophy Save)',
        ),
      ),
    ];
  }
}
