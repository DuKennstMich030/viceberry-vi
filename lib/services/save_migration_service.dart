import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../config/app_config.dart';
import 'json_catalog_service.dart';
import 'syndicate_engine.dart';

/// Prüft gespeicherte Werte typisiert und setzt die Preferences-Schemaversion.
abstract final class SaveMigrationService {
  static const String schemaVersionKey = 'viceberry_storage_schema_version';

  static const Map<String, bool Function(Object?)> _knownTypes =
      <String, bool Function(Object?)>{
    'app_language_code': _isString,
    'map_atlas_style': _isString,
    'imported_json_data_package_v1': _isString,
    'story_shield_max_chapter': _isInt,
    'story_shield_max_spoiler_tier': _isInt,
    'story_shield_mystery_mode': _isBool,
    'map_active_category_mask': _isInt,
    'map_hide_completed': _isBool,
    'exchange_holdings': _isString,
    'exchange_heist_applied_ts': _isInt,
    'vice_cash_balance': _isInt,
    'vice_cash_garage': _isStringList,
    'vice_cash_arsenal': _isStringList,
    'vice_cash_tuning': _isStringList,
    'contracts_day': _isString,
    'contracts_base_vault': _isInt,
    'contracts_base_race': _isInt,
    'contracts_base_pins': _isInt,
    'contracts_claimed': _isStringList,
    'vice_empire_club': _isBool,
    'vice_empire_levels': _isStringList,
    'vice_empire_collect_ms': _isInt,
    'vice_empire_race_wins': _isInt,
    'vice_empire_race_starts': _isInt,
    'heist_last_event': _isString,
    'syndicate_completed_heists': _isInt,
    SyndicateEngine.safehouseClaimKey: _isInt,
    'session_player_name': _isString,
    'session_character_focus': _isString,
    'session_hub_accent_theme': _isString,
    'session_onboarding_complete': _isBool,
    'session_first_launch_disclaimer_shown': _isBool,
    'session_clip_mode': _isBool,
    'session_ifruit_haptics': _isBool,
    'session_ifruit_sound': _isBool,
    'session_timer_duration_ms': _isInt,
    'session_timer_started_at_ms': _isInt,
    'session_field_notes': _isString,
    'session_checked_card_pins': _isStringList,
    'session_recent_pins': _isStringList,
    'session_active_safehouse': _isString,
    'vice_customs_plate_text': _isString,
    'vice_customs_plate_design': _isString,
    'vice_customs_saved_presets': _isStringList,
    'vice_customs_active_preset': _isString,
    'custom_map_pins': _isStringList,
    'vault_highscore': _isInt,
    'vault_total_cracks': _isInt,
    'vault_best_streak': _isInt,
    'lifeinvader_stalked_ids': _isStringList,
    'lifeinvader_user_posts': _isString,
    'viceberry_quick_resume': _isString,
    'map_route_stops': _isStringList,
    schemaVersionKey: _isInt,
  };

  static Future<void> migrate(SharedPreferencesWithCache preferences) async {
    final storedVersion = preferences.get(schemaVersionKey);
    for (final entry in _knownTypes.entries) {
      if (!preferences.containsKey(entry.key)) continue;
      final value = preferences.get(entry.key);
      if (!entry.value(value)) await preferences.remove(entry.key);
    }

    final importedContent = preferences.get('imported_json_data_package_v1');
    if (importedContent is String) {
      try {
        JsonCatalogService().mergeImportedContent(
          const CatalogBundle.empty(),
          importedContent,
        );
      } on FormatException {
        await preferences.remove('imported_json_data_package_v1');
      } on TypeError {
        await preferences.remove('imported_json_data_package_v1');
      } on RangeError {
        await preferences.remove('imported_json_data_package_v1');
      } on ArgumentError {
        await preferences.remove('imported_json_data_package_v1');
      } on StateError {
        await preferences.remove('imported_json_data_package_v1');
      }
    }

    final ticker = preferences.get('lifeinvader_user_posts');
    if (ticker is String) {
      try {
        final decoded = jsonDecode(ticker);
        if (decoded is! List) {
          await preferences.remove('lifeinvader_user_posts');
        } else if (decoded.length > SyndicateEngine.maxTickerEntries) {
          await preferences.setString(
            'lifeinvader_user_posts',
            jsonEncode(SyndicateEngine.trimTicker(decoded)),
          );
        }
      } on FormatException {
        await preferences.remove('lifeinvader_user_posts');
      }
    }

    for (final key in preferences.keys) {
      if (!_isSupportedValue(preferences.get(key))) {
        await preferences.remove(key);
        continue;
      }
      if (key.startsWith('gold_medal_') &&
          preferences.containsKey(key) &&
          !_isStringList(preferences.get(key))) {
        await preferences.remove(key);
      }
    }

    if (AppConfig.enableSimulationModules &&
        (preferences.getInt(SyndicateEngine.safehouseClaimKey) ?? 0) <= 0) {
      await preferences.setInt(
        SyndicateEngine.safehouseClaimKey,
        DateTime.now().millisecondsSinceEpoch,
      );
    }

    if (storedVersion != AppConfig.schemaVersion) {
      await preferences.setInt(schemaVersionKey, AppConfig.schemaVersion);
    }
  }

  static bool _isString(Object? value) => value is String;
  static bool _isInt(Object? value) => value is int;
  static bool _isDouble(Object? value) => value is double;
  static bool _isBool(Object? value) => value is bool;
  static bool _isStringList(Object? value) =>
      value is List && value.every((item) => item is String);
  static bool _isSupportedValue(Object? value) =>
      _isInt(value) ||
      _isDouble(value) ||
      _isString(value) ||
      _isBool(value) ||
      _isStringList(value);
}
