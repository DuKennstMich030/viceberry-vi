import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'database_providers.dart';
import 'vice_cash_provider.dart';

const int clubPrice = 350000;
const int clubMaxLevel = 5;
const int clubMaxAccrualHours = 8;

enum ClubUpgrade {
  sound('Sound-System', 900, 55000),
  vip('VIP-Lounge', 1400, 80000),
  security('Security', 700, 40000);

  const ClubUpgrade(this.label, this.incomePerLevel, this.baseCost);

  final String label;

  /// Zusatzeinkommen pro Stunde und Level.
  final int incomePerLevel;
  final int baseCost;
}

@immutable
class EmpireState {
  const EmpireState({
    required this.clubOwned,
    required this.levels,
    required this.lastCollectMs,
    required this.raceWins,
    required this.raceStarts,
  });

  final bool clubOwned;
  final Map<ClubUpgrade, int> levels;
  final int lastCollectMs;
  final int raceWins;
  final int raceStarts;

  int level(ClubUpgrade upgrade) => levels[upgrade] ?? 0;

  int get incomePerHour {
    if (!clubOwned) return 0;
    var total = 1500;
    for (final upgrade in ClubUpgrade.values) {
      total += level(upgrade) * upgrade.incomePerLevel;
    }
    return total;
  }

  /// Aufgelaufenes, noch nicht abgeholtes Einkommen (max. 8 Stunden).
  int pending(DateTime now) {
    if (!clubOwned) return 0;
    final elapsedMs = now.millisecondsSinceEpoch - lastCollectMs;
    final hours = (elapsedMs / 3600000.0)
        .clamp(0.0, clubMaxAccrualHours * 1.0)
        .toDouble();
    return (hours * incomePerHour).floor();
  }

  int upgradeCost(ClubUpgrade upgrade) =>
      upgrade.baseCost * (level(upgrade) + 1);

  EmpireState copyWith({
    bool? clubOwned,
    Map<ClubUpgrade, int>? levels,
    int? lastCollectMs,
    int? raceWins,
    int? raceStarts,
  }) {
    return EmpireState(
      clubOwned: clubOwned ?? this.clubOwned,
      levels: levels ?? this.levels,
      lastCollectMs: lastCollectMs ?? this.lastCollectMs,
      raceWins: raceWins ?? this.raceWins,
      raceStarts: raceStarts ?? this.raceStarts,
    );
  }
}

/// Nachtclub-Imperium und Street-Race-Statistik (Vice Empire).
class ViceEmpireNotifier extends Notifier<EmpireState> {
  static const String _clubKey = 'vice_empire_club';
  static const String _levelsKey = 'vice_empire_levels';
  static const String _collectKey = 'vice_empire_collect_ms';
  static const String _winsKey = 'vice_empire_race_wins';
  static const String _startsKey = 'vice_empire_race_starts';

  @override
  EmpireState build() {
    final prefs = ref.watch(sharedPreferencesProvider);
    final stored = prefs.getStringList(_levelsKey) ?? const <String>[];
    final levels = <ClubUpgrade, int>{};
    for (var i = 0; i < ClubUpgrade.values.length; i++) {
      final raw = i < stored.length ? int.tryParse(stored[i]) : null;
      levels[ClubUpgrade.values[i]] = (raw ?? 0).clamp(0, clubMaxLevel).toInt();
    }
    return EmpireState(
      clubOwned: prefs.getBool(_clubKey) ?? false,
      levels: Map<ClubUpgrade, int>.unmodifiable(levels),
      lastCollectMs: prefs.getInt(_collectKey) ??
          DateTime.now().millisecondsSinceEpoch,
      raceWins: prefs.getInt(_winsKey) ?? 0,
      raceStarts: prefs.getInt(_startsKey) ?? 0,
    );
  }

  Future<void> _persist() async {
    final prefs = ref.read(sharedPreferencesProvider);
    await prefs.setBool(_clubKey, state.clubOwned);
    await prefs.setStringList(
      _levelsKey,
      [for (final u in ClubUpgrade.values) '${state.level(u)}'],
    );
    await prefs.setInt(_collectKey, state.lastCollectMs);
    await prefs.setInt(_winsKey, state.raceWins);
    await prefs.setInt(_startsKey, state.raceStarts);
  }

  Future<bool> buyClub() async {
    if (state.clubOwned) return false;
    final paid = await ref.read(viceCashProvider.notifier).spend(clubPrice);
    if (!paid) return false;
    state = state.copyWith(
      clubOwned: true,
      lastCollectMs: DateTime.now().millisecondsSinceEpoch,
    );
    await _persist();
    return true;
  }

  Future<bool> upgrade(ClubUpgrade upgrade) async {
    if (!state.clubOwned || state.level(upgrade) >= clubMaxLevel) return false;
    final paid = await ref
        .read(viceCashProvider.notifier)
        .spend(state.upgradeCost(upgrade));
    if (!paid) return false;
    final levels = Map<ClubUpgrade, int>.from(state.levels)
      ..[upgrade] = state.level(upgrade) + 1;
    state = state.copyWith(levels: Map<ClubUpgrade, int>.unmodifiable(levels));
    await _persist();
    return true;
  }

  /// Zahlt das aufgelaufene Einkommen aufs Vice-Cash-Konto aus.
  Future<int> collect() async {
    final now = DateTime.now();
    final amount = state.pending(now);
    state = state.copyWith(lastCollectMs: now.millisecondsSinceEpoch);
    if (amount > 0) {
      await ref.read(viceCashProvider.notifier).deposit(amount);
    }
    await _persist();
    return amount;
  }

  Future<void> recordRace({required bool won}) async {
    state = state.copyWith(
      raceStarts: state.raceStarts + 1,
      raceWins: state.raceWins + (won ? 1 : 0),
    );
    await _persist();
  }
}

final viceEmpireProvider =
    NotifierProvider<ViceEmpireNotifier, EmpireState>(ViceEmpireNotifier.new);
