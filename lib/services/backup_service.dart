import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../config/app_config.dart';
import 'save_migration_service.dart';

/// Offline-Sicherung aller unterstützten Preferences für Android und PWA.
class BackupService {
  BackupService(this._preferences);

  final SharedPreferencesWithCache _preferences;

  Future<String> exportProgressJson() {
    final data = <String, Object?>{};
    final keys = _preferences.keys.toList()..sort();
    for (final key in keys) {
      final value = _preferences.get(key);
      if (!_isSupportedValue(value)) {
        throw FormatException('Der gespeicherte Wert „$key“ kann nicht gesichert werden.');
      }
      data[key] = value;
    }

    final payload = <String, Object?>{
      'schemaVersion': AppConfig.schemaVersion,
      'appName': AppConfig.appName,
      'creator': AppConfig.creatorHandle,
      'appVersion': AppConfig.appVersion,
      'exportedAt': DateTime.now().toUtc().toIso8601String(),
      'data': data,
    };
    payload['checksum'] = _checksum(_canonicalPayload(payload));
    return Future<String>.value(jsonEncode(payload));
  }

  Future<void> importProgressJson(String rawJson) async {
    late final Map<String, dynamic> decoded;
    try {
      final value = jsonDecode(rawJson);
      if (value is! Map<String, dynamic>) {
        throw const FormatException('Das Backup muss ein JSON-Objekt sein.');
      }
      decoded = value;
    } on FormatException catch (error) {
      throw FormatException('Backup ungültig oder beschädigt: ${error.message}');
    }

    final rawData = decoded['data'];
    if (decoded['schemaVersion'] != AppConfig.schemaVersion ||
        decoded['appName'] is! String ||
        decoded['creator'] is! String ||
        decoded['appVersion'] is! String ||
        decoded['exportedAt'] is! String ||
        decoded['checksum'] is! String ||
        rawData is! Map<String, dynamic>) {
      throw const FormatException(
        'Backup-Version oder -Struktur wird nicht unterstützt.',
      );
    }

    final data = <String, Object?>{};
    for (final entry in rawData.entries) {
      if (entry.key.isEmpty || !_isSupportedValue(entry.value)) {
        throw const FormatException(
          'Das Backup enthält einen ungültigen Schlüssel oder Datentyp.',
        );
      }
      data[entry.key] = entry.value;
    }
    final payload = <String, Object?>{
      'schemaVersion': decoded['schemaVersion'],
      'appName': decoded['appName'],
      'creator': decoded['creator'],
      'appVersion': decoded['appVersion'],
      'exportedAt': decoded['exportedAt'],
      'data': data,
    };
    if (decoded['checksum'] != _checksum(_canonicalPayload(payload))) {
      throw const FormatException(
        'Die Prüfsumme stimmt nicht. Das lokale Backup wurde nicht verändert.',
      );
    }

    final previous = <String, Object?>{};
    for (final key in _preferences.keys) {
      previous[key] = _preferences.get(key);
    }

    try {
      await _preferences.clear();
      await _writeValues(data);
      await SaveMigrationService.migrate(_preferences);
    } catch (error) {
      try {
        await _preferences.clear();
        await _writeValues(previous);
      } catch (restoreError) {
        throw StateError(
          'Backup-Import fehlgeschlagen ($error); vorheriger Stand konnte '
          'nicht vollständig wiederhergestellt werden ($restoreError).',
        );
      }
      throw StateError(
        'Backup-Import fehlgeschlagen; der vorherige Stand wurde '
        'wiederhergestellt ($error).',
      );
    }
  }

  Future<void> _writeValues(Map<String, Object?> values) async {
    for (final entry in values.entries) {
      final value = entry.value;
      if (value is bool) {
        await _preferences.setBool(entry.key, value);
      } else if (value is int) {
        await _preferences.setInt(entry.key, value);
      } else if (value is double) {
        await _preferences.setDouble(entry.key, value);
      } else if (value is String) {
        await _preferences.setString(entry.key, value);
      } else if (value is List && value.every((item) => item is String)) {
        await _preferences.setStringList(
          entry.key,
          value.cast<String>().toList(growable: false),
        );
      }
    }
  }

  static bool _isSupportedValue(Object? value) =>
      value is bool ||
      value is int ||
      value is double ||
      value is String ||
      (value is List && value.every((item) => item is String));

  static String _canonicalPayload(Map<String, Object?> payload) {
    final sortedData = Map<String, Object?>.fromEntries(
      (payload['data']! as Map<String, Object?>).entries.toList()
        ..sort((a, b) => a.key.compareTo(b.key)),
    );
    return jsonEncode(<String, Object?>{
      'schemaVersion': payload['schemaVersion'],
      'appName': payload['appName'],
      'creator': payload['creator'],
      'appVersion': payload['appVersion'],
      'exportedAt': payload['exportedAt'],
      'data': sortedData,
    });
  }

  static String _checksum(String source) {
    var hash = BigInt.from(0x811c9dc5);
    final mask = BigInt.from(0xffffffff);
    final prime = BigInt.from(0x01000193);
    for (final byte in utf8.encode(source)) {
      hash = ((hash ^ BigInt.from(byte)) * prime) & mask;
    }
    return hash.toRadixString(16).padLeft(8, '0');
  }
}
