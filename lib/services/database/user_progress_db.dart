import 'dart:io';

import 'package:drift/drift.dart';
import 'package:drift_flutter/drift_flutter.dart';

import '../../models/save_slot_model.dart';

part 'user_progress_db.g.dart';

/// Abgehakte Karten-Pins (`user_progress.sqlite`, getrennt vom Katalog).
class PoiProgressEntries extends Table {
  TextColumn get poiId => text()();
  IntColumn get completedAt => integer()();
  TextColumn get note => text().withDefault(const Constant(''))();

  @override
  Set<Column<Object>> get primaryKey => <Column<Object>>{poiId};
}

/// 1-Tap-Stern-Favoriten im Safe-, Tür- & Bunker-Code-Tresor.
class FavoriteCodeEntries extends Table {
  TextColumn get codeId => text()();
  IntColumn get pinnedAt => integer()();

  @override
  Set<Column<Object>> get primaryKey => <Column<Object>>{codeId};
}

/// Lokale Spiegelung der 15 manuellen Konsolen-Speicherplätze (10+5-System).
class SaveSlotEntries extends Table {
  IntColumn get slotNumber => integer()();
  TextColumn get roleKey => text()();
  IntColumn get chapter => integer().withDefault(const Constant(1))();
  BoolColumn get isOccupied => boolean().withDefault(const Constant(false))();
  BoolColumn get isLocked => boolean().withDefault(const Constant(false))();
  TextColumn get customTitle => text().withDefault(const Constant(''))();
  TextColumn get note => text().withDefault(const Constant(''))();
  IntColumn get updatedAt => integer().nullable()();

  @override
  Set<Column<Object>> get primaryKey => <Column<Object>>{slotNumber};
}

/// Abgehakte Hauptmissionen & Story-Tasks.
class CompletedMissionEntries extends Table {
  TextColumn get missionId => text()();
  IntColumn get completedAt => integer()();

  @override
  Set<Column<Object>> get primaryKey => <Column<Object>>{missionId};
}

/// Zählerstände für die offizielle 100-%-Checkliste.
class ChecklistProgressEntries extends Table {
  TextColumn get itemId => text()();
  IntColumn get currentCount => integer().withDefault(const Constant(0))();
  IntColumn get updatedAt => integer()();

  @override
  Set<Column<Object>> get primaryKey => <Column<Object>>{itemId};
}

/// Freigeschaltete Trophäen / Achievements.
class UnlockedTrophyEntries extends Table {
  TextColumn get trophyId => text()();
  IntColumn get unlockedAt => integer()();

  @override
  Set<Column<Object>> get primaryKey => <Column<Object>>{trophyId};
}

@DriftDatabase(
  tables: <Type>[
    PoiProgressEntries,
    FavoriteCodeEntries,
    SaveSlotEntries,
    CompletedMissionEntries,
    ChecklistProgressEntries,
    UnlockedTrophyEntries,
  ],
)
class UserProgressDb extends _$UserProgressDb {
  UserProgressDb([QueryExecutor? executor])
      : super(executor ?? _openConnection());

  @override
  int get schemaVersion => 1;

  @override
  MigrationStrategy get migration => MigrationStrategy(
        onCreate: (Migrator m) async {
          await m.createAll();
          await _seedDefaultSaveSlots();
        },
        beforeOpen: (OpeningDetails details) async {
          await customStatement('PRAGMA foreign_keys = ON');
          await customStatement('PRAGMA journal_mode = WAL');
        },
      );

  static QueryExecutor _openConnection() {
    return driftDatabase(
      name: 'user_progress',
      native: const DriftNativeOptions(
        shareAcrossIsolates: true,
      ),
    );
  }

  Future<void> _seedDefaultSaveSlots() async {
    final defaults = SaveSlotModel.defaultSlots();
    await batch((Batch batch) {
      batch.insertAllOnConflictUpdate(
        saveSlotEntries,
        defaults
            .map(
              (SaveSlotModel slot) => SaveSlotEntriesCompanion.insert(
                slotNumber: Value<int>(slot.slotNumber),
                roleKey: slot.role.jsonKey,
                chapter: Value<int>(slot.chapter),
                isOccupied: Value<bool>(slot.isOccupied),
                isLocked: Value<bool>(slot.isLocked),
                customTitle: Value<String>(slot.customTitle),
                note: Value<String>(slot.note),
                updatedAt: const Value<int?>(null),
              ),
            )
            .toList(growable: false),
      );
    });
  }

  // ---------------------------------------------------------------------------
  // 1. Karten-Pins (POI-Fortschritt)
  // ---------------------------------------------------------------------------

  Future<Set<String>> getCompletedPoiIds() async {
    final rows = await select(poiProgressEntries).get();
    return rows.map((PoiProgressEntry r) => r.poiId).toSet();
  }

  Stream<Set<String>> watchCompletedPoiIds() {
    return select(poiProgressEntries)
        .watch()
        .map((List<PoiProgressEntry> rows) {
      return rows.map((PoiProgressEntry r) => r.poiId).toSet();
    });
  }

  Future<void> setPoiCompleted({
    required String poiId,
    required bool isCompleted,
    String note = '',
  }) async {
    if (isCompleted) {
      await into(poiProgressEntries).insertOnConflictUpdate(
        PoiProgressEntriesCompanion.insert(
          poiId: poiId,
          completedAt: DateTime.now().toUtc().millisecondsSinceEpoch,
          note: Value<String>(note),
        ),
      );
    } else {
      await (delete(poiProgressEntries)
            ..where(($PoiProgressEntriesTable t) => t.poiId.equals(poiId)))
          .go();
    }
  }

  // ---------------------------------------------------------------------------
  // 2. 1-Tap Safe-Code-Favoriten
  // ---------------------------------------------------------------------------

  Stream<Set<String>> watchFavoriteCodeIds() {
    return select(favoriteCodeEntries)
        .watch()
        .map((List<FavoriteCodeEntry> rows) {
      return rows.map((FavoriteCodeEntry r) => r.codeId).toSet();
    });
  }

  Future<void> toggleFavoriteCode({
    required String codeId,
    required bool isFavorite,
  }) async {
    if (isFavorite) {
      await into(favoriteCodeEntries).insertOnConflictUpdate(
        FavoriteCodeEntriesCompanion.insert(
          codeId: codeId,
          pinnedAt: DateTime.now().toUtc().millisecondsSinceEpoch,
        ),
      );
    } else {
      await (delete(favoriteCodeEntries)
            ..where(($FavoriteCodeEntriesTable t) => t.codeId.equals(codeId)))
          .go();
    }
  }

  // ---------------------------------------------------------------------------
  // 3. 15-Slot-Save-Manager (10+5-System)
  // ---------------------------------------------------------------------------

  Stream<List<SaveSlotModel>> watchSaveSlots() {
    final query = select(saveSlotEntries)
      ..orderBy(<OrderingTerm Function($SaveSlotEntriesTable)>[
        ($SaveSlotEntriesTable t) => OrderingTerm.asc(t.slotNumber),
      ]);

    return query.watch().map((List<SaveSlotEntry> rows) {
      final byNumber = <int, SaveSlotEntry>{
        for (final row in rows) row.slotNumber: row,
      };
      return SaveSlotModel.defaultSlots().map((SaveSlotModel fallback) {
        final row = byNumber[fallback.slotNumber];
        if (row == null) return fallback;
        return SaveSlotModel(
          slotNumber: row.slotNumber,
          role: SaveSlotRole.fromKey(row.roleKey),
          chapter: row.chapter.clamp(1, 5),
          defaultLabel: fallback.defaultLabel,
          isOccupied: row.isOccupied,
          isLocked: row.isLocked,
          customTitle: row.customTitle,
          note: row.note,
          updatedAt: row.updatedAt != null
              ? DateTime.fromMillisecondsSinceEpoch(
                  row.updatedAt!,
                  isUtc: true,
                )
              : null,
        );
      }).toList(growable: false);
    });
  }

  Future<void> upsertSaveSlot(SaveSlotModel slot) async {
    await into(saveSlotEntries).insertOnConflictUpdate(
      SaveSlotEntriesCompanion.insert(
        slotNumber: Value<int>(slot.slotNumber),
        roleKey: slot.role.jsonKey,
        chapter: Value<int>(slot.chapter.clamp(1, 5)),
        isOccupied: Value<bool>(slot.isOccupied),
        isLocked: Value<bool>(slot.isLocked),
        customTitle: Value<String>(slot.customTitle),
        note: Value<String>(slot.note),
        updatedAt: Value<int?>(slot.updatedAt?.toUtc().millisecondsSinceEpoch),
      ),
    );
  }

  // ---------------------------------------------------------------------------
  // 4. Abgehakte Missionen
  // ---------------------------------------------------------------------------

  Stream<Set<String>> watchCompletedMissionIds() {
    return select(completedMissionEntries)
        .watch()
        .map((List<CompletedMissionEntry> rows) {
      return rows.map((CompletedMissionEntry r) => r.missionId).toSet();
    });
  }

  Future<void> setMissionCompleted({
    required String missionId,
    required bool isCompleted,
  }) async {
    if (isCompleted) {
      await into(completedMissionEntries).insertOnConflictUpdate(
        CompletedMissionEntriesCompanion.insert(
          missionId: missionId,
          completedAt: DateTime.now().toUtc().millisecondsSinceEpoch,
        ),
      );
    } else {
      await (delete(completedMissionEntries)
            ..where(
              ($CompletedMissionEntriesTable t) =>
                  t.missionId.equals(missionId),
            ))
          .go();
    }
  }

  // ---------------------------------------------------------------------------
  // 5. 100-%-Checkliste
  // ---------------------------------------------------------------------------

  Stream> watchChecklistCounts() {
    return select(checklistProgressEntries)
        .watch()
        .map((List<ChecklistProgressEntry> rows) {
      return <String, int>{
        for (final row in rows) row.itemId: row.currentCount,
      };
    });
  }

  Future<void> setChecklistCount({
    required String itemId,
    required int count,
  }) async {
    final safeCount = count < 0 ? 0 : count;
    await into(checklistProgressEntries).insertOnConflictUpdate(
      ChecklistProgressEntriesCompanion.insert(
        itemId: itemId,
        currentCount: Value<int>(safeCount),
        updatedAt: DateTime.now().toUtc().millisecondsSinceEpoch,
      ),
    );
  }

  // ---------------------------------------------------------------------------
  // 6. Trophäen
  // ---------------------------------------------------------------------------

  Stream<Set<String>> watchUnlockedTrophyIds() {
    return select(unlockedTrophyEntries)
        .watch()
        .map((List<UnlockedTrophyEntry> rows) {
      return rows.map((UnlockedTrophyEntry r) => r.trophyId).toSet();
    });
  }

  Future<void> setTrophyUnlocked({
    required String trophyId,
    required bool isUnlocked,
  }) async {
    if (isUnlocked) {
      await into(unlockedTrophyEntries).insertOnConflictUpdate(
        UnlockedTrophyEntriesCompanion.insert(
          trophyId: trophyId,
          unlockedAt: DateTime.now().toUtc().millisecondsSinceEpoch,
        ),
      );
    } else {
      await (delete(unlockedTrophyEntries)
            ..where(
              ($UnlockedTrophyEntriesTable t) => t.trophyId.equals(trophyId),
            ))
          .go();
    }
  }

  // ---------------------------------------------------------------------------
  // 7. Transaktionssicheres Offline-Backup via VACUUM INTO
  // ---------------------------------------------------------------------------

  /// Exportiert `user_progress.sqlite` inklusive WAL-Daten in eine eigenständige
  /// Backup-Datei (für `share_plus` in Tab 5).
  Future<File> exportBackupToFile(String destinationPath) async {
    final targetFile = File(destinationPath);
    if (await targetFile.exists()) {
      await targetFile.delete();
    }
    final escapedPath = destinationPath.replaceAll("'", "''");
    await customStatement("VACUUM INTO '$escapedPath'");
    return targetFile;
  }
}
