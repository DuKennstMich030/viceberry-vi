import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'database_providers.dart';
import 'ingame_apps_provider.dart';
import '../utils/vehicle_stats.dart';
import 'session_profile_provider.dart';
import 'vice_empire_provider.dart';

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
    this.tuning = const <String, VehicleTuning>{},
  });

  final int balance;

  /// IDs der gekauften Waffen (Ammu-Nation Arsenal).
  final Set<String> arsenal;

  /// Namen der gekauften Fahrzeuge.
  final Set<String> garage;

  /// Gespeicherte Tuning-Upgrades je Fahrzeugname (Vice Customs).
  final Map<String, VehicleTuning> tuning;

  VehicleTuning tuningFor(String vehicleName) =>
      tuning[vehicleName] ?? VehicleTuning.stock;

  ViceCashState copyWith({
    int? balance,
    Set<String>? garage,
    Set<String>? arsenal,
    Map<String, VehicleTuning>? tuning,
  }) {
    return ViceCashState(
      balance: balance ?? this.balance,
      garage: garage ?? this.garage,
      arsenal: arsenal ?? this.arsenal,
      tuning: tuning ?? this.tuning,
    );
  }

  bool owns(String vehicleName) => garage.contains(vehicleName);

  bool ownsWeapon(String weaponId) => arsenal.contains(weaponId);
}

/// Gemeinsames Konto für Tresor, Heist-Planer, Börse und Autohaus.
class ViceCashNotifier extends Notifier<ViceCashState> {
  static const String _balanceKey = 'vice_cash_balance';
  static const String _garageKey = 'vice_cash_garage';
  static const String _arsenalKey = 'vice_cash_arsenal';
  static const String _tuningKey = 'vice_cash_tuning';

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
      tuning: _decodeTuning(prefs.getStringList(_tuningKey)),
    );
  }

  static Map<String, VehicleTuning> _decodeTuning(List<String>? raw) {
    final result = <String, VehicleTuning>{};
    for (final entry in raw ?? const <String>[]) {
      final decoded = VehicleTuning.decode(entry);
      if (decoded != null) result[decoded.$1] = decoded.$2;
    }
    return Map<String, VehicleTuning>.unmodifiable(result);
  }

  /// Kauft das nächste Level eines Tuning-Teils für ein besessenes Fahrzeug.
  Future<bool> upgradeTuning(String vehicleName, TuningPart part) async {
    if (!state.owns(vehicleName)) return false;
    final current = state.tuningFor(vehicleName);
    final level = current.level(part);
    if (level >= part.maxLevel) return false;
    final cost = part.costForNext(level);
    if (cost > state.balance) return false;
    final next = Map<String, VehicleTuning>.from(state.tuning)
      ..[vehicleName] = current.withLevel(part, level + 1);
    state = state.copyWith(
      balance: state.balance - cost,
      tuning: Map<String, VehicleTuning>.unmodifiable(next),
    );
    final prefs = ref.read(sharedPreferencesProvider);
    await prefs.setInt(_balanceKey, state.balance);
    await prefs.setStringList(
      _tuningKey,
      [for (final e in state.tuning.entries) e.value.encode(e.key)]..sort(),
    );
    return true;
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
    state = state.copyWith(balance: state.balance - price, garage: garage);
    final prefs = ref.read(sharedPreferencesProvider);
    await prefs.setInt(_balanceKey, state.balance);
    await prefs.setStringList(_garageKey, garage.toList()..sort());
    return true;
  }

  Future<bool> buyWeapon(String id, int price) async {
    if (state.ownsWeapon(id) || price > state.balance) return false;
    final arsenal = Set<String>.unmodifiable({...state.arsenal, id});
    state = state.copyWith(balance: state.balance - price, arsenal: arsenal);
    final prefs = ref.read(sharedPreferencesProvider);
    await prefs.setInt(_balanceKey, state.balance);
    await prefs.setStringList(_arsenalKey, arsenal.toList()..sort());
    return true;
  }

  Future<void> _setBalance(int balance) async {
    state = state.copyWith(balance: balance);
    await ref.read(sharedPreferencesProvider).setInt(_balanceKey, balance);
  }
}

final viceCashProvider =
    NotifierProvider<ViceCashNotifier, ViceCashState>(ViceCashNotifier.new);

/// Art eines Tagesauftrags – bestimmt, welcher Spiel-Zähler beobachtet wird.
enum ContractKind { vaultCrack, raceWin, pinCheck }

@immutable
class DailyContract {
  const DailyContract({
    required this.kind,
    required this.title,
    required this.target,
    required this.reward,
    required this.progress,
    required this.claimed,
  });

  final ContractKind kind;
  final String title;
  final int target;
  final int reward;

  /// Fortschritt seit Tagesbeginn, begrenzt auf [target].
  final int progress;
  final bool claimed;

  bool get done => progress >= target;
  bool get claimable => done && !claimed;
}

/// 3 tägliche „Leonida Contracts“: automatisch erkannt (Zähler-Differenz zum
/// Tagesbeginn), per 1-Tap-Claim als Vice-Cash ausgezahlt.
class DailyContractsNotifier extends Notifier<List<DailyContract>> {
  static const String _dayKey = 'contracts_day';
  static const String _baseVaultKey = 'contracts_base_vault';
  static const String _baseRaceKey = 'contracts_base_race';
  static const String _basePinsKey = 'contracts_base_pins';
  static const String _claimedKey = 'contracts_claimed';

  static String _today() {
    final now = DateTime.now();
    String two(int v) => v.toString().padLeft(2, '0');
    return '${now.year}-${two(now.month)}-${two(now.day)}';
  }

  /// Tagesabhängige Varianten (deterministisch aus dem Datum).
  static ({int target, int reward}) _variant(ContractKind kind, String day) {
    final seed = day.codeUnits.fold<int>(7, (a, b) => (a * 31 + b) & 0x7FFFFFFF);
    final salt = kind.index * 17 + 3;
    final roll = ((seed ~/ 7) + salt) % 3;
    switch (kind) {
      case ContractKind.vaultCrack:
        final target = roll + 1;
        return (target: target, reward: target * 9000 + 3000);
      case ContractKind.raceWin:
        final target = roll == 2 ? 2 : 1;
        return (target: target, reward: target * 15000 + 5000);
      case ContractKind.pinCheck:
        final target = roll + 1;
        return (target: target, reward: target * 4000 + 2000);
    }
  }

  static String _title(ContractKind kind, int target) {
    switch (kind) {
      case ContractKind.vaultCrack:
        return target == 1
            ? 'Knacke 1 Tresor im Neon Vault'
            : 'Knacke $target Tresore im Neon Vault';
      case ContractKind.raceWin:
        return target == 1
            ? 'Gewinne 1 Street Race in Vice Empire'
            : 'Gewinne $target Street Races in Vice Empire';
      case ContractKind.pinCheck:
        return target == 1
            ? 'Markiere 1 Karten-Pin als erledigt'
            : 'Markiere $target Karten-Pins als erledigt';
    }
  }

  int _current(ContractKind kind) {
    switch (kind) {
      case ContractKind.vaultCrack:
        return ref.watch(vaultStatsProvider.select((v) => v.totalCracks));
      case ContractKind.raceWin:
        return ref.watch(viceEmpireProvider.select((v) => v.raceWins));
      case ContractKind.pinCheck:
        return ref.watch(
          sessionProfileProvider.select((v) => v.checkedCardPins.length),
        );
    }
  }

  String _baseKey(ContractKind kind) => switch (kind) {
        ContractKind.vaultCrack => _baseVaultKey,
        ContractKind.raceWin => _baseRaceKey,
        ContractKind.pinCheck => _basePinsKey,
      };

  @override
  List<DailyContract> build() {
    final prefs = ref.watch(sharedPreferencesProvider);
    final today = _today();
    final current = {
      for (final kind in ContractKind.values) kind: _current(kind),
    };
    if (prefs.getString(_dayKey) != today) {
      prefs.setString(_dayKey, today);
      prefs.setStringList(_claimedKey, const <String>[]);
      for (final kind in ContractKind.values) {
        prefs.setInt(_baseKey(kind), current[kind]!);
      }
    }
    final claimed = prefs.getStringList(_claimedKey) ?? const <String>[];
    return [
      for (final kind in ContractKind.values)
        () {
          final variant = _variant(kind, today);
          final base = prefs.getInt(_baseKey(kind)) ?? current[kind]!;
          return DailyContract(
            kind: kind,
            title: _title(kind, variant.target),
            target: variant.target,
            reward: variant.reward,
            progress: (current[kind]! - base).clamp(0, variant.target),
            claimed: claimed.contains(kind.name),
          );
        }(),
    ];
  }

  /// Wechselt nach Mitternacht (App läuft weiter) auf die neuen Aufträge.
  void refreshDay() {
    final prefs = ref.read(sharedPreferencesProvider);
    if (prefs.getString(_dayKey) != _today()) ref.invalidateSelf();
  }

  /// Zahlt den Bonus aus. `false`, wenn nicht abholbereit.
  Future<bool> claim(ContractKind kind) async {
    final contract = state.firstWhere((c) => c.kind == kind);
    if (!contract.claimable) return false;
    final prefs = ref.read(sharedPreferencesProvider);
    final claimed = <String>{
      ...(prefs.getStringList(_claimedKey) ?? const <String>[]),
      kind.name,
    };
    await prefs.setStringList(_claimedKey, claimed.toList()..sort());
    await ref.read(viceCashProvider.notifier).deposit(contract.reward);
    ref.invalidateSelf();
    return true;
  }
}

final dailyContractsProvider =
    NotifierProvider<DailyContractsNotifier, List<DailyContract>>(
  DailyContractsNotifier.new,
);
