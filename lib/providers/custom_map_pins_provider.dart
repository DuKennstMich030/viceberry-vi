import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../models/custom_map_pin.dart';
import 'database_providers.dart';

class CustomMapPinsNotifier extends Notifier<List<CustomMapPin>> {
  static const String _pinsKey = 'custom_map_pins';

  @override
  List<CustomMapPin> build() {
    final savedPins =
        ref.watch(sharedPreferencesProvider).getStringList(_pinsKey) ??
            const <String>[];
    return List<CustomMapPin>.unmodifiable(
      savedPins.map(
        (value) => CustomMapPin.fromJson(
          jsonDecode(value) as Map<String, dynamic>,
        ),
      ),
    );
  }

  Future<void> addPin({
    required String name,
    required double x,
    required double y,
  }) async {
    final normalizedName = name.trim();
    if (normalizedName.isEmpty) return;

    final pin = CustomMapPin(
      id: 'custom_${DateTime.now().microsecondsSinceEpoch}',
      name: normalizedName,
      x: x.clamp(0, 1000).toDouble(),
      y: y.clamp(0, 1000).toDouble(),
    );
    final pins = List<CustomMapPin>.unmodifiable(<CustomMapPin>[
      ...state,
      pin,
    ]);
    state = pins;
    await _persist(pins);
  }

  Future<void> removePin(String id) async {
    final pins = List<CustomMapPin>.unmodifiable(
      state.where((pin) => pin.id != id),
    );
    if (pins.length == state.length) return;
    state = pins;
    await _persist(pins);
  }

  Future<void> _persist(List<CustomMapPin> pins) async {
    await ref.read(sharedPreferencesProvider).setStringList(
          _pinsKey,
          pins.map((pin) => jsonEncode(pin.toJson())).toList(growable: false),
        );
  }
}

final customMapPinsProvider =
    NotifierProvider<CustomMapPinsNotifier, List<CustomMapPin>>(
  CustomMapPinsNotifier.new,
);
