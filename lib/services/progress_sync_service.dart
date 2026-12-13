import 'dart:convert';

import '../models/poi_model.dart';
import '../providers/session_profile_provider.dart';
import '../providers/vice_customs_provider.dart';

class ProgressSyncPayload {
  const ProgressSyncPayload({
    required this.completedPoiIds,
    required this.settings,
  });

  static const int schemaVersion = 1;
  static const int maxCodeLength = 2000000;

  final List<String> completedPoiIds;
  final Map<String, dynamic> settings;

  static String encode({
    required Iterable<String> completedPoiIds,
    required Map<String, Object?> settings,
  }) {
    final sortedIds = completedPoiIds.toSet().toList()..sort();
    return base64Encode(
      utf8.encode(
        jsonEncode(<String, Object?>{
          'version': schemaVersion,
          'completedPoiIds': sortedIds,
          'settings': settings,
        }),
      ),
    );
  }

  factory ProgressSyncPayload.decode(String code) {
    final normalizedCode = code.trim().replaceAll(RegExp(r'\s+'), '');
    if (normalizedCode.isEmpty || normalizedCode.length > maxCodeLength) {
      throw const FormatException('Fortschritts-Code ist leer oder zu groß.');
    }

    final decoded = jsonDecode(utf8.decode(base64Decode(normalizedCode)));
    if (decoded is! Map<String, dynamic> ||
        decoded['version'] != schemaVersion) {
      throw const FormatException(
        'Format oder Version des Fortschritts-Codes wird nicht unterstützt.',
      );
    }

    final rawIds = decoded['completedPoiIds'];
    final rawSettings = decoded['settings'];
    if (rawIds is! List || rawIds.length > 10000) {
      throw const FormatException('Pin-Liste im Fortschritts-Code ist ungültig.');
    }
    if (rawSettings is! Map<String, dynamic>) {
      throw const FormatException('Einstellungen im Fortschritts-Code fehlen.');
    }

    final ids = <String>[];
    for (final rawId in rawIds) {
      if (rawId is! String || rawId.isEmpty || rawId.length > 128) {
        throw const FormatException(
          'Ein Pin im Fortschritts-Code hat eine ungültige ID.',
        );
      }
      ids.add(rawId);
    }

    final settings = Map<String, dynamic>.unmodifiable(rawSettings);
    final playerName = _stringSetting(settings, 'playerName');
    final fieldNotes = _stringSetting(settings, 'fieldNotes');
    final characterFocus = _stringSetting(settings, 'characterFocus');
    final accentTheme = _stringSetting(settings, 'hubAccentTheme');
    final plateText = _stringSetting(settings, 'plateText');
    final plateDesign = _stringSetting(settings, 'plateDesign');
    final languageCode = _stringSetting(settings, 'languageCode');
    final activePreset = settings['activeTuningPreset'];
    final savedPresets = settings['savedTuningPresets'];

    if (playerName.length > 24 ||
        playerName.contains(RegExp(r'[\u0000-\u001F\u007F]')) ||
        fieldNotes.length > maxCodeLength ||
        !CharacterFocus.values.any((value) => value.name == characterFocus) ||
        !HubAccentTheme.values.any((value) => value.name == accentTheme) ||
        !RegExp(r'^[A-Z0-9 ]{0,8}$').hasMatch(plateText) ||
        !PlateDesign.values.any((value) => value.name == plateDesign) ||
        (languageCode != 'de' && languageCode != 'en')) {
      throw const FormatException(
        'Ein Profil- oder Customs-Wert im Fortschritts-Code ist ungültig.',
      );
    }

    if (savedPresets is! List ||
        savedPresets.any(
          (value) =>
              value is! String ||
              !TuningPreset.values.any((preset) => preset.name == value),
        )) {
      throw const FormatException(
        'Tuning-Presets im Fortschritts-Code sind ungültig.',
      );
    }
    if (activePreset != null &&
        (activePreset is! String ||
            !savedPresets.contains(activePreset))) {
      throw const FormatException(
        'Das aktive Tuning-Preset ist nicht in der Speicherliste enthalten.',
      );
    }

    final chapter = _intSetting(settings, 'maxStoryChapter');
    final spoilerTier = _intSetting(settings, 'maxSpoilerTier');
    final categoryMask = _intSetting(settings, 'activeCategoryMask');
    if (chapter < 1 ||
        chapter > 5 ||
        spoilerTier < 0 ||
        spoilerTier > 3 ||
        categoryMask < 0 ||
        categoryMask > PoiCategory.allMask) {
      throw const FormatException(
        'Story- oder Karten-Filtereinstellungen sind ungültig.',
      );
    }
    _boolSetting(settings, 'clipModeEnabled');
    _boolSetting(settings, 'hapticsEnabled');
    _boolSetting(settings, 'soundEnabled');
    _boolSetting(settings, 'storyMysteryMode');
    _boolSetting(settings, 'mapHideCompleted');

    return ProgressSyncPayload(
      completedPoiIds: List<String>.unmodifiable(ids.toSet()),
      settings: settings,
    );
  }

  static String _stringSetting(Map<String, dynamic> settings, String key) {
    final value = settings[key];
    if (value is! String) {
      throw FormatException('Einstellung "$key" fehlt oder ist ungültig.');
    }
    return value;
  }

  static int _intSetting(Map<String, dynamic> settings, String key) {
    final value = settings[key];
    if (value is! int) {
      throw FormatException('Einstellung "$key" fehlt oder ist ungültig.');
    }
    return value;
  }

  static bool _boolSetting(Map<String, dynamic> settings, String key) {
    final value = settings[key];
    if (value is! bool) {
      throw FormatException('Einstellung "$key" fehlt oder ist ungültig.');
    }
    return value;
  }
}
