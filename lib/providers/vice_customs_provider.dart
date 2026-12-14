import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'database_providers.dart';

enum PlateDesign {
  viceSunset,
  midnightNeon,
  classicLeonida,
  goldVip;

  String get label => switch (this) {
        PlateDesign.viceSunset => 'Vice Sunset',
        PlateDesign.midnightNeon => 'Midnight Neon',
        PlateDesign.classicLeonida => 'Classic Leonida',
        PlateDesign.goldVip => 'Gold VIP',
      };

  int get backgroundColor => switch (this) {
        PlateDesign.viceSunset => 0xFFFFE6F3,
        PlateDesign.midnightNeon => 0xFF111827,
        PlateDesign.classicLeonida => 0xFFF4F0D8,
        PlateDesign.goldVip => 0xFF322611,
      };

  int get foregroundColor => switch (this) {
        PlateDesign.viceSunset => 0xFF3C1550,
        PlateDesign.midnightNeon => 0xFFEAFBFF,
        PlateDesign.classicLeonida => 0xFF174B4A,
        PlateDesign.goldVip => 0xFFFFD978,
      };

  int get accentColor => switch (this) {
        PlateDesign.viceSunset => 0xFFFF4EAB,
        PlateDesign.midnightNeon => 0xFF33E5F5,
        PlateDesign.classicLeonida => 0xFF2C8F6B,
        PlateDesign.goldVip => 0xFFFFC64D,
      };
}

enum TuningPreset {
  topSpeed,
  drift,
  heistArmor;

  String get label => switch (this) {
        TuningPreset.topSpeed => 'Top-Speed',
        TuningPreset.drift => 'Drift',
        TuningPreset.heistArmor => 'Heist-Panzerung',
      };

  String get description => switch (this) {
        TuningPreset.topSpeed => 'Maximale Beschleunigung und Endgeschwindigkeit',
        TuningPreset.drift => 'Direktes Handling mit kontrolliertem Übersteuern',
        TuningPreset.heistArmor => 'Verstärkte Panzerung für heiße Ausfahrten',
      };
}

@immutable
class ViceCustomsState {
  const ViceCustomsState({
    required this.plateText,
    required this.plateDesign,
    required this.savedPresets,
    required this.activePreset,
  });

  final String plateText;
  final PlateDesign plateDesign;
  final Set<TuningPreset> savedPresets;
  final TuningPreset? activePreset;

  ViceCustomsState copyWith({
    String? plateText,
    PlateDesign? plateDesign,
    Set<TuningPreset>? savedPresets,
    TuningPreset? activePreset,
    bool clearActivePreset = false,
  }) {
    return ViceCustomsState(
      plateText: plateText ?? this.plateText,
      plateDesign: plateDesign ?? this.plateDesign,
      savedPresets: savedPresets ?? this.savedPresets,
      activePreset:
          clearActivePreset ? null : activePreset ?? this.activePreset,
    );
  }
}

class ViceCustomsNotifier extends Notifier<ViceCustomsState> {
  static const String _plateTextKey = 'vice_customs_plate_text';
  static const String _plateDesignKey = 'vice_customs_plate_design';
  static const String _savedPresetsKey = 'vice_customs_saved_presets';
  static const String _activePresetKey = 'vice_customs_active_preset';
  Timer? _plateWriteTimer;

  @override
  ViceCustomsState build() {
    ref.onDispose(() => _plateWriteTimer?.cancel());
    final prefs = ref.watch(sharedPreferencesProvider);
    final savedDesign = prefs.getString(_plateDesignKey);
    final savedPresetNames =
        prefs.getStringList(_savedPresetsKey) ?? const <String>[];
    final savedPresets = <TuningPreset>{};
    for (final name in savedPresetNames) {
      final preset = _presetFromName(name);
      if (preset != null) savedPresets.add(preset);
    }

    return ViceCustomsState(
      plateText: prefs.getString(_plateTextKey) ?? 'VICE 030',
      plateDesign: _designFromName(savedDesign) ?? PlateDesign.viceSunset,
      savedPresets: Set<TuningPreset>.unmodifiable(savedPresets),
      activePreset: _presetFromName(prefs.getString(_activePresetKey)),
    );
  }

  Future<void> setPlateText(String value) async {
    final normalized = value
        .toUpperCase()
        .replaceAll(RegExp(r'[^A-Z0-9 ]'), '')
        .replaceAll(RegExp(r' {2,}'), ' ');
    final plateText =
        normalized.length > 8 ? normalized.substring(0, 8) : normalized;
    state = state.copyWith(plateText: plateText);
    _plateWriteTimer?.cancel();
    _plateWriteTimer = Timer(const Duration(milliseconds: 300), () {
      unawaited(
        ref.read(sharedPreferencesProvider).setString(_plateTextKey, plateText),
      );
    });
  }

  Future<void> setPlateDesign(PlateDesign design) async {
    state = state.copyWith(plateDesign: design);
    await ref
        .read(sharedPreferencesProvider)
        .setString(_plateDesignKey, design.name);
  }

  Future<void> savePreset(TuningPreset preset, bool saved) async {
    final presets = Set<TuningPreset>.from(state.savedPresets);
    if (saved) {
      presets.add(preset);
    } else {
      presets.remove(preset);
    }

    final activePreset = saved
        ? preset
        : state.activePreset == preset
            ? null
            : state.activePreset;
    state = state.copyWith(
      savedPresets: Set<TuningPreset>.unmodifiable(presets),
      activePreset: activePreset,
      clearActivePreset: activePreset == null,
    );
    final prefs = ref.read(sharedPreferencesProvider);
    await prefs.setStringList(
      _savedPresetsKey,
      presets.map((item) => item.name).toList(growable: false),
    );
    if (activePreset == null) {
      await prefs.remove(_activePresetKey);
    } else {
      await prefs.setString(_activePresetKey, activePreset.name);
    }
  }

  Future<void> setActivePreset(TuningPreset? preset) async {
    if (preset != null && !state.savedPresets.contains(preset)) return;
    state = state.copyWith(
      activePreset: preset,
      clearActivePreset: preset == null,
    );
    final prefs = ref.read(sharedPreferencesProvider);
    if (preset == null) {
      await prefs.remove(_activePresetKey);
    } else {
      await prefs.setString(_activePresetKey, preset.name);
    }
  }

  PlateDesign? _designFromName(String? name) {
    for (final design in PlateDesign.values) {
      if (design.name == name) return design;
    }
    return null;
  }

  TuningPreset? _presetFromName(String? name) {
    for (final preset in TuningPreset.values) {
      if (preset.name == name) return preset;
    }
    return null;
  }
}

final viceCustomsProvider =
    NotifierProvider<ViceCustomsNotifier, ViceCustomsState>(
  ViceCustomsNotifier.new,
);

/// Zuletzt aus dem Leonida Autohaus an Vice Customs übergebenes Fahrzeug.
class CustomsVehicleNotifier extends Notifier<String?> {
  @override
  String? build() => null;

  void select(String? vehicleName) => state = vehicleName;
}

final customsVehicleProvider =
    NotifierProvider<CustomsVehicleNotifier, String?>(
  CustomsVehicleNotifier.new,
);
