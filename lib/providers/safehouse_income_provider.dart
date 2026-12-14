import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../config/app_config.dart';
import '../services/syndicate_engine.dart';
import 'database_providers.dart';
import 'session_profile_provider.dart';
import 'vice_cash_provider.dart';

const String safehouseClaimKey = SyndicateEngine.safehouseClaimKey;
const int safehouseHourlyIncome = 100;

class SafehouseIncomeNotifier extends Notifier<int> {
  bool _claiming = false;

  @override
  int build() =>
      ref.watch(sharedPreferencesProvider).getInt(safehouseClaimKey) ??
      DateTime.now().millisecondsSinceEpoch;

  int pending(int nowMs) => SyndicateEngine.safehousePayout(
        // All existing map starting points are selectable without unlocking.
        unlockedSafehouses: Safehouse.values.length,
        hourlyRatePerSafehouse: safehouseHourlyIncome,
        lastClaimEpochMs: state,
        nowMs: nowMs,
      );

  Future<int> claim() async {
    if (!AppConfig.enableSimulationModules || _claiming) return 0;
    final now = DateTime.now().millisecondsSinceEpoch;
    final amount = pending(now);
    if (amount <= 0) return 0;
    _claiming = true;
    try {
      await ref.read(viceCashProvider.notifier).deposit(amount);
      state = now;
      await ref.read(sharedPreferencesProvider).setInt(safehouseClaimKey, now);
      return amount;
    } finally {
      _claiming = false;
    }
  }
}

final safehouseIncomeProvider =
    NotifierProvider<SafehouseIncomeNotifier, int>(SafehouseIncomeNotifier.new);
