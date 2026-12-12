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
  Set<Column> get primaryKey => {poiId};
}

/// 1-Tap-Stern-Favoriten im Safe-, Tür- & Bunker-Code-Tresor.
class FavoriteCodeEntries extends Table {
  TextColumn get codeId => text()();
  IntColumn get pinnedAt => integer()();

  @override
  Set<Column> get primaryKey => {codeId};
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
  Set<Column> get primaryKey => {slotNumber};
}

/// Abgehakte Hauptmissionen & Story-Tasks.
class CompletedMissionEntries extends Table {
  TextColumn get missionId => text()();
  IntColumn get completedAt => integer()();

  @override
  Set<Column> get primaryKey => {missionId};
}

/// Zählerstände für die offizielle 100-%-Checkliste.
class ChecklistProgressEntries extends Table {
  TextColumn get itemId => text()();
  IntColumn get currentCount => integer().withDefault(const Constant(0))();
  IntColumn get updatedAt => integer()();

  @override
  Set<Column> get primaryKey => {itemId};
}

/// Freigeschaltete Trophäen / Achievements.
class UnlockedTrophyEntries extends Table {
  TextColumn get trophyId => text()();
  IntColumn get unlockedAt => integer()();

  @override
  Set<Column> get primaryKey => {trophyId};
}

@DriftDatabase(
  tables: [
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
                slotNumber: Value(slot.slotNumber),
                roleKey: slot.role.jsonKey,
                chapter: Value(slot.chapter),
                isOccupied: Value(slot.isOccupied),
                isLocked: Value(slot.isLocked),
                customTitle: Value(slot.customTitle),
                note: Value(slot.note),
                updatedAt: const Value(null),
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
    return rows.map((r) => r.poiId).toSet();
  }

  Stream<Set<String>> watchCompletedPoiIds() {
    return select(poiProgressEntries)
        .watch()
        .map((rows) => rows.map((r) => r.poiId).toSet());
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
          note: Value(note),
        ),
      );
    } else {
      await (delete(poiProgressEntries)..where((t) => t.poiId.equals(poiId)))
          .go();
    }
  }

  Future<bool> togglePoiCompleted(String poiId, {String note = ''}) async {
    final existing = await (select(poiProgressEntries)
          ..where((t) => t.poiId.equals(poiId)))
        .getSingleOrNull();
    final nextState = existing == null;
    await setPoiCompleted(
      poiId: poiId,
      isCompleted: nextState,
      note: note,
    );
    return nextState;
  }

  // ---------------------------------------------------------------------------
  // 2. 1-Tap Safe-Code-Favoriten
  // ---------------------------------------------------------------------------

  Future<Set<String>> getFavoriteCodeIds() async {
    final rows = await select(favoriteCodeEntries).get();
    return rows.map((r) => r.codeId).toSet();
  }

  Stream<Set<String>> watchFavoriteCodeIds() {
    return select(favoriteCodeEntries)
        .watch()
        .map((rows) => rows.map((r) => r.codeId).toSet());
  }

  Future<void> toggleFavoriteCode({
    required String codeId,
    bool? isFavorite,
  }) async {
    final targetState = isFavorite ??
        (await (select(favoriteCodeEntries)
                  ..where((t) => t.codeId.equals(codeId)))
                .getSingleOrNull() ==
            null);

    if (targetState) {
      await into(favoriteCodeEntries).insertOnConflictUpdate(
        FavoriteCodeEntriesCompanion.insert(
          codeId: codeId,
          pinnedAt: DateTime.now().toUtc().millisecondsSinceEpoch,
        ),
      );
    } else {
      await (delete(favoriteCodeEntries)..where((t) => t.codeId.equals(codeId)))
          .go();
    }
  }

  // ---------------------------------------------------------------------------
  // 3. 15-Slot-Save-Manager (10+5-System)
  // ---------------------------------------------------------------------------

  Stream<List<SaveSlotModel>> watchSaveSlots() {
    final query = select(saveSlotEntries)
      ..orderBy([(t) => OrderingTerm.asc(t.slotNumber)]);

    return query.watch().map((rows) {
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
        slotNumber: Value(slot.slotNumber),
        roleKey: slot.role.jsonKey,
        chapter: Value(slot.chapter.clamp(1, 5)),
        isOccupied: Value(slot.isOccupied),
        isLocked: Value(slot.isLocked),
        customTitle: Value(slot.customTitle),
        note: Value(slot.note),
        updatedAt: Value(slot.updatedAt?.toUtc().millisecondsSinceEpoch),
      ),
    );
  }

  Future<void> updateSaveSlot(SaveSlotModel slot) => upsertSaveSlot(slot);

  // ---------------------------------------------------------------------------
  // 4. Abgehakte Missionen
  // ---------------------------------------------------------------------------

  Future<Set<String>> getCompletedMissionIds() async {
    final rows = await select(completedMissionEntries).get();
    return rows.map((r) => r.missionId).toSet();
  }

  Stream<Set<String>> watchCompletedMissionIds() {
    return select(completedMissionEntries)
        .watch()
        .map((rows) => rows.map((r) => r.missionId).toSet());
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
            ..where((t) => t.missionId.equals(missionId)))
          .go();
    }
  }

  Future<bool> toggleMissionCompleted(String missionId) async {
    final existing = await (select(completedMissionEntries)
          ..where((t) => t.missionId.equals(missionId)))
        .getSingleOrNull();
    final nextState = existing == null;
    await setMissionCompleted(
      missionId: missionId,
      isCompleted: nextState,
    );
    return nextState;
  }

  // ---------------------------------------------------------------------------
  // 5. 100-%-Checkliste
  // ---------------------------------------------------------------------------

    Stream<Map<String, int>> watchChecklistCounts() {

    
    return select(checklistProgressEntries).watch().map((rows) {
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
        currentCount: Value(safeCount),
        updatedAt: DateTime.now().toUtc().millisecondsSinceEpoch,
      ),
    );
  }

  Future<int> incrementChecklistProgress(
    String itemId, {
    int delta = 1,
    int? maxCount,
  }) async {
    final existing = await (select(checklistProgressEntries)
          ..where((t) => t.itemId.equals(itemId)))
        .getSingleOrNull();
    var nextCount = (existing?.currentCount ?? 0) + delta;
    if (nextCount < 0) nextCount = 0;
    if (maxCount != null && nextCount > maxCount) nextCount = maxCount;
    await setChecklistCount(itemId: itemId, count: nextCount);
    return nextCount;
  }

  // ---------------------------------------------------------------------------
  // 6. Trophäen
  // ---------------------------------------------------------------------------

  Stream<Set<String>> watchUnlockedTrophyIds() {
    return select(unlockedTrophyEntries)
        .watch()
        .map((rows) => rows.map((r) => r.trophyId).toSet());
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
            ..where((t) => t.trophyId.equals(trophyId)))
          .go();
    }
  }

  Future<bool> toggleTrophyUnlocked(String trophyId) async {
    final existing = await (select(unlockedTrophyEntries)
          ..where((t) => t.trophyId.equals(trophyId)))
        .getSingleOrNull();
    final nextState = existing == null;
    await setTrophyUnlocked(
      trophyId: trophyId,
      isUnlocked: nextState,
    );
    return nextState;
  }

  // ---------------------------------------------------------------------------
  // 7. Backup (VACUUM INTO), Restore & Voll-Reset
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

  Future<File> exportBackupFile(String destinationPath) =>
      exportBackupToFile(destinationPath);

  /// Spielt ein exportiertes `user_progress.sqlite`-Backup transaktionssicher
  /// in die laufende Datenbank ein, ohne aktive Riverpod-Streams zu trennen.
  Future<void> importBackupFile(String sourcePath) async {
    final sourceFile = File(sourcePath);
    if (!await sourceFile.exists()) {
      throw FileSystemException('Backup-Datei nicht gefunden', sourcePath);
    }

    final escapedPath = sourcePath.replaceAll("'", "''");
    await customStatement("ATTACH DATABASE '$escapedPath' AS backup_db");
    try {
      await transaction(() async {
        await delete(poiProgressEntries).go();
        await delete(favoriteCodeEntries).go();
        await delete(saveSlotEntries).go();
        await delete(completedMissionEntries).go();
        await delete(checklistProgressEntries).go();
        await delete(unlockedTrophyEntries).go();

        await customStatement(
          'INSERT INTO poi_progress_entries '
          'SELECT * FROM backup_db.poi_progress_entries',
        );
        await customStatement(
          'INSERT INTO favorite_code_entries '
          'SELECT * FROM backup_db.favorite_code_entries',
        );
        await customStatement(
          'INSERT INTO save_slot_entries '
          'SELECT * FROM backup_db.save_slot_entries',
        );
        await customStatement(
          'INSERT INTO completed_mission_entries '
          'SELECT * FROM backup_db.completed_mission_entries',
        );
        await customStatement(
          'INSERT INTO checklist_progress_entries '
          'SELECT * FROM backup_db.checklist_progress_entries',
        );
        await customStatement(
          'INSERT INTO unlocked_trophy_entries '
          'SELECT * FROM backup_db.unlocked_trophy_entries',
        );
      });
    } finally {
      await customStatement('DETACH DATABASE backup_db');
    }
    notifyUpdates({
      TableUpdate.onTable(poiProgressEntries),
      TableUpdate.onTable(favoriteCodeEntries),
      TableUpdate.onTable(saveSlotEntries),
      TableUpdate.onTable(completedMissionEntries),
      TableUpdate.onTable(checklistProgressEntries),
      TableUpdate.onTable(unlockedTrophyEntries),
    });
  }

  /// Setzt den gesamten lokalen Nutzerfortschritt zurück und legt die
  /// 15 Standard-Save-Slots neu an.
  Future<void> resetAllProgress() async {
    await transaction(() async {
      await delete(poiProgressEntries).go();
      await delete(favoriteCodeEntries).go();
      await delete(saveSlotEntries).go();
      await delete(completedMissionEntries).go();
      await delete(checklistProgressEntries).go();
      await delete(unlockedTrophyEntries).go();
      await _seedDefaultSaveSlots();
    });
  }
}
