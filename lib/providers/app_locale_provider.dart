import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'database_providers.dart';

/// Persistierter App-Sprachzustand (`de` / `en`) via `SharedPreferencesWithCache`.
class AppLocaleNotifier extends Notifier<Locale> {
  static const String _localeKey = 'app_language_code';

  @override
  Locale build() {
    final prefs = ref.watch(sharedPreferencesProvider);
    final savedCode = prefs.getString(_localeKey) ?? 'de';
    return Locale(savedCode == 'en' ? 'en' : 'de');
  }

  Future<void> setLanguageCode(String code) async {
    final normalized = code.toLowerCase().startsWith('en') ? 'en' : 'de';
    if (state.languageCode == normalized) return;
    state = Locale(normalized);
    await ref.read(sharedPreferencesProvider).setString(_localeKey, normalized);
  }
}

final appLocaleProvider = NotifierProvider<AppLocaleNotifier, Locale>(
  AppLocaleNotifier.new,
);
