import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'database_providers.dart';

const int viceCashStartBalance = 250000;

/// Anzahl der Fahrzeuge im Leonida Autohaus.
const int garageSize = 14;

/// Anzahl der Waffen im Ammu-Nation Arsenal.
const int arsenalSize = 10;

/// Formatiert Beträge als `$1.234.567`.
String formatViceCash(num value) {
  final negative = value < 0;
  final digits = value.abs().round().toString();
  final buffer = StringBuffer();
  for (var i = 0; i < digits.length; i++) {
    if (i > 0 && (digits.length - i) % 3 == 0) buffer.write('.');
    buffer.write(digits[i]);
  }
  return '${negative ? '-' : ''}\$$buffer';
}

@immutable
class ViceCashState {
  const ViceCashState({
    required this.balance,
    required this.garage,
    this.arsenal = const <String>{},
  });

  final int balance;

  /// IDs der gekauften Waffen (Ammu-Nation Arsenal).
  final Set<String> arsenal;

  /// Namen der gekauften Fahrzeuge.
  final Set<String> garage;

  bool owns(String vehicleName) => garage.contains(vehicleName);

  bool ownsWeapon(String weaponId) => arsenal.contains(weaponId);
}

/// Gemeinsames Konto für Tresor, Heist-Planer, Börse und Autohaus.
class ViceCashNotifier extends Notifier<ViceCashState> {
  static const String _balanceKey = 'vice_cash_balance';
  static const String _garageKey = 'vice_cash_garage';
  static const String _arsenalKey = 'vice_cash_arsenal';

  @override
  ViceCashState build() {
    final prefs = ref.watch(sharedPreferencesProvider);
    return ViceCashState(
      balance: prefs.getInt(_balanceKey) ?? viceCashStartBalance,
      garage: Set<String>.unmodifiable(
        prefs.getStringList(_garageKey) ?? const <String>[],
      ),
      arsenal: Set<String>.unmodifiable(
        prefs.getStringList(_arsenalKey) ?? const <String>[],
      ),
    );
  }

  Future<void> deposit(int amount) async {
    if (amount <= 0) return;
    await _setBalance(state.balance + amount);
  }

  /// Gibt `true` zurück, wenn genug Guthaben vorhanden war.
  Future<bool> spend(int amount) async {
    if (amount <= 0 || amount > state.balance) return false;
    await _setBalance(state.balance - amount);
    return true;
  }

  Future<bool> buyVehicle(String name, int price) async {
    if (state.owns(name) || price > state.balance) return false;
    final garage = Set<String>.unmodifiable({...state.garage, name});
    state = ViceCashState(
      balance: state.balance - price,
      garage: garage,
      arsenal: state.arsenal,
    );
    final prefs = ref.read(sharedPreferencesProvider);
    await prefs.setInt(_balanceKey, state.balance);
    await prefs.setStringList(_garageKey, garage.toList()..sort());
    return true;
  }

  Future<bool> buyWeapon(String id, int price) async {
    if (state.ownsWeapon(id) || price > state.balance) return false;
    final arsenal = Set<String>.unmodifiable({...state.arsenal, id});
    state = ViceCashState(
      balance: state.balance - price,
      garage: state.garage,
      arsenal: arsenal,
    );
    final prefs = ref.read(sharedPreferencesProvider);
    await prefs.setInt(_balanceKey, state.balance);
    await prefs.setStringList(_arsenalKey, arsenal.toList()..sort());
    return true;
  }

  Future<void> _setBalance(int balance) async {
    state = ViceCashState(
      balance: balance,
      garage: state.garage,
      arsenal: state.arsenal,
    );
    await ref.read(sharedPreferencesProvider).setInt(_balanceKey, balance);
  }
}

final viceCashProvider =
    NotifierProvider<ViceCashNotifier, ViceCashState>(ViceCashNotifier.new);
