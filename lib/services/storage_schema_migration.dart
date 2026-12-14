import 'package:shared_preferences/shared_preferences.dart';

import '../config/app_config.dart';

/// Hält typisierte SharedPreferences-Zugriffe beim Upgrade crash-sicher.
class StorageSchemaMigration {
  static const String _schemaVersionKey = 'viceberry_storage_schema_version';

  static const Map<String, Type> _keyTypes = {
    'app_language_code': String,
    'map_atlas_style': String,
    'imported_json_data_package_v1': String,
    'story_shield_max_chapter': int,
    'story_shield_max_spoiler_tier': int,
    'story_shield_mystery_mode': bool,
    'map_active_category_mask': int,
    'map_hide_completed': bool,
    'exchange_holdings': String,
    'exchange_heist_applied_ts': int,
    'vice_cash_balance': int,
    'vice_cash_garage': List<String>,
    'vice_cash_arsenal': List<String>,
    'vice_cash_tuning': List<String>,
    'contracts_day': String,
    'contracts_base_vault': int,
    'contracts_base_race': int,
    'contracts_base_pins': int,
    'contracts_claimed': List<String>,
    'vice_empire_club': bool,
    'vice_empire_levels': List<String>,
    'vice_empire_collect_ms': int,
    'vice_empire_race_wins': int,
    'vice_empire_race_starts': int,
    'heist_last_event': String,
    'session_player_name': String,
    'session_character_focus': String,
    'session_hub_accent_theme': String,
    'session_onboarding_complete': bool,
    'session_clip_mode': bool,
    'session_ifruit_haptics': bool,
    'session_ifruit_sound': bool,
    'session_timer_duration_ms': int,
    'session_timer_started_at_ms': int,
    'session_field_notes': String,
    'session_checked_card_pins': List<String>,
    'session_recent_pins': List<String>,
    'session_active_safehouse': String,
    'vice_customs_plate_text': String,
    'vice_customs_plate_design': String,
    'vice_customs_saved_presets': List<String>,
    'vice_customs_active_preset': String,
    'custom_map_pins': List<String>,
    'vault_highscore': int,
    'vault_total_cracks': int,
    'vault_best_streak': int,
    'lifeinvader_stalked_ids': List<String>,
    'lifeinvader_user_posts': String,
    'viceberry_quick_resume': String,
    'map_route_stops': List<String>,
    _schemaVersionKey: int,
  };

  static Future<void> migrate(SharedPreferencesWithCache preferences) async {
    for (final entry in _keyTypes.entries) {
      if (!preferences.containsKey(entry.key)) continue;
      final value = preferences.get(entry.key);
      if (!_matchesType(value, entry.value)) {
        await preferences.remove(entry.key);
      }
    }

    for (final key in preferences.keys) {
      if (key.startsWith('gold_medal_') &&
          preferences.containsKey(key) &&
          !_matchesType(preferences.get(key), List<String>)) {
        await preferences.remove(key);
      }
    }

    final storedVersion = preferences.get(_schemaVersionKey);
    if (storedVersion != AppConfig.schemaVersion) {
      await preferences.setInt(_schemaVersionKey, AppConfig.schemaVersion);
    }
  }

  static bool _matchesType(Object? value, Type expected) {
    if (expected == int) return value is int;
    if (expected == bool) return value is bool;
    if (expected == String) return value is String;
    if (expected == List<String>) return value is List<String>;
    return false;
  }
}
