import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
// The shared_preferences async test backend is a transitive dependency.
// ignore: depend_on_referenced_packages
import 'package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart';
// ignore: depend_on_referenced_packages
import 'package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart';

import 'package:palmgrid_guide/config/app_config.dart';
import 'package:palmgrid_guide/providers/database_providers.dart';
import 'package:palmgrid_guide/providers/ingame_apps_provider.dart';
import 'package:palmgrid_guide/providers/safehouse_income_provider.dart';
import 'package:palmgrid_guide/providers/vice_cash_provider.dart';
import 'package:palmgrid_guide/services/backup_service.dart';
import 'package:palmgrid_guide/services/json_catalog_service.dart';
import 'package:palmgrid_guide/services/save_migration_service.dart';
import 'package:palmgrid_guide/services/syndicate_engine.dart';

Future<SharedPreferencesWithCache> preferences(Map<String, Object> values) async {
  SharedPreferencesAsyncPlatform.instance =
      InMemorySharedPreferencesAsync.withData(values);
  return SharedPreferencesWithCache.create(
    cacheOptions: const SharedPreferencesWithCacheOptions(),
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('schema migration tolerates missing and incorrectly typed values', () async {
    final prefs = await preferences({
      'viceberry_storage_schema_version': 'wrong',
      'vice_cash_balance': 'wrong',
      'imported_json_data_package_v1': 'null',
      'session_player_name': 'Crew',
    });
    await SaveMigrationService.migrate(prefs);
    expect(prefs.getInt(SaveMigrationService.schemaVersionKey), AppConfig.schemaVersion);
    expect(prefs.containsKey('vice_cash_balance'), isFalse);
    expect(prefs.containsKey('imported_json_data_package_v1'), isFalse);
    expect(prefs.getString('session_player_name'), 'Crew');
    expect(prefs.containsKey('session_active_safehouse'), isFalse);
  });

  test('schema migration discards corrupt imported JSON', () async {
    final prefs = await preferences({
      'imported_json_data_package_v1': '{broken',
      'lifeinvader_user_posts': '{broken',
    });
    await SaveMigrationService.migrate(prefs);
    expect(prefs.containsKey('imported_json_data_package_v1'), isFalse);
    expect(prefs.containsKey('lifeinvader_user_posts'), isFalse);
  });

  test('schema migration caps previously persisted ticker entries', () async {
    final prefs = await preferences({
      'lifeinvader_user_posts': jsonEncode(List<int>.generate(60, (i) => i)),
    });
    await SaveMigrationService.migrate(prefs);
    final saved = jsonDecode(prefs.getString('lifeinvader_user_posts')!) as List;
    expect(saved, List<int>.generate(50, (i) => i));
  });

  test('backup round trip validates checksum and rejects tampering', () async {
    final prefs = await preferences({'vice_cash_balance': 250});
    final service = BackupService(prefs);
    final backup = await service.exportProgressJson();
    await prefs.setInt('vice_cash_balance', 20);
    await service.importProgressJson(backup);
    expect(prefs.getInt('vice_cash_balance'), 250);
    final decoded = jsonDecode(backup) as Map<String, dynamic>;
    (decoded['data'] as Map<String, dynamic>)['vice_cash_balance'] = 999;
    await expectLater(
      service.importProgressJson(jsonEncode(decoded)),
      throwsA(isA<FormatException>()),
    );
    expect(prefs.getInt('vice_cash_balance'), 250);
    await expectLater(service.importProgressJson('{broken'), throwsFormatException);
  });

  test('backup import migrates typed values and trims old ticker data', () async {
    final prefs = await preferences({
      'vice_cash_balance': 'invalid',
      'lifeinvader_user_posts': jsonEncode(List<int>.generate(60, (i) => i)),
    });
    final service = BackupService(prefs);
    final backup = await service.exportProgressJson();
    await service.importProgressJson(backup);
    expect(prefs.containsKey('vice_cash_balance'), isFalse);
    expect(
      (jsonDecode(prefs.getString('lifeinvader_user_posts')!) as List).length,
      50,
    );
  });

  test('rank clamps XP and progress', () {
    final low = SyndicateEngine.rankForXp(-100);
    final high = SyndicateEngine.rankForXp(999999999);
    expect(low.level, 1);
    expect(low.progress, 0);
    expect(high.level, 50);
    expect(high.progress, 1);
    expect(SyndicateEngine.rankForXp(155).progress, closeTo(0.55, 0.0001));
    expect(SyndicateEngine.rankFromProgress(pins: -10).level, 1);
  });

  test('safehouse payout handles clock skew, elapsed time and 24-hour cap', () {
    int payout(int now) => SyndicateEngine.safehousePayout(
          unlockedSafehouses: 2,
          hourlyRatePerSafehouse: 100,
          lastClaimEpochMs: 100000000,
          nowMs: now,
        );
    expect(payout(99999999), 0);
    expect(payout(100000000), 0);
    expect(payout(103600000), 200);
    expect(payout(100000000 + 86400000), 4800);
    expect(payout(100000000 + 86400000 * 10), 4800);
  });

  test('market values remain finite and ticker is capped', () {
    for (final value in [double.nan, double.infinity, -double.infinity, -5.0, 0.0, 1e100]) {
      for (final base in [double.nan, double.infinity, -1.0, 100.0]) {
        final price = SyndicateEngine.marketPriceAfterMilestone(
          price: value,
          basePrice: base,
          symbol: 'AMMU',
          milestone: MarketMilestone.heist,
        );
        expect(price.isFinite, isTrue);
        expect(price, greaterThan(0));
        expect(price, lessThanOrEqualTo(SyndicateEngine.maxMarketPrice));
      }
    }
    expect(SyndicateEngine.trimTicker(List<int>.generate(100, (i) => i)).length, 50);
    expect(SyndicateEngine.marketHeadline(MarketMilestone.heist, 'Test'), contains('AMMU'));
  });

  test('heist simulation bounds payout and risk', () {
    for (final tier in CrewTier.values) {
      final result = SyndicateEngine.simulateHeist(
        baseLoot: 100000,
        grossMultiplier: 1.15,
        bonusPercent: 10,
        fixedCosts: 1000,
        expenseRate: 0.18,
        crewShare: 1000,
        crew: {for (final role in CrewRole.values) role: tier},
        assault: true,
      );
      expect(result.riskPercent, inInclusiveRange(0, 100));
      expect(result.totalCutPercent, inInclusiveRange(0, 95));
      expect(result.netPayout, greaterThanOrEqualTo(0));
      expect(result.netPayout.isFinite, isTrue);
    }
  });

  test('route uses all stops and falls back for invalid speed', () {
    final km = SyndicateEngine.routeDistanceKm(const [
      RoutePoint(0, 0),
      RoutePoint(100, 0),
      RoutePoint(100, 100),
    ]);
    expect(km, closeTo(3, 0.0001));
    expect(SyndicateEngine.travelMinutes(km, double.nan), closeTo(3.6, 0.0001));
    expect(SyndicateEngine.routeDistanceKm(const []), 0);
    expect(
      SyndicateEngine.routeDistanceKm(const [RoutePoint(0, 0), RoutePoint(1000, 0)]),
      closeTo(15, 0.0001),
    );
  });

  test('simulation catalogs are loaded from their JSON assets', () async {
    final service = JsonCatalogService();
    final vehicles = await service.loadVehicles();
    final weapons = await service.loadWeapons();
    final vehicleJson = jsonDecode(
      await rootBundle.loadString(JsonCatalogService.vehiclesAssetPath),
    ) as Map<String, dynamic>;
    final weaponJson = jsonDecode(
      await rootBundle.loadString(JsonCatalogService.weaponsAssetPath),
    ) as Map<String, dynamic>;
    expect(vehicles.map((entry) => entry.name).toSet().length,
        (vehicleJson['vehicles'] as List).length);
    expect(weapons.map((entry) => entry.id).toSet().length,
        (weaponJson['weapons'] as List).length);
  });

  test('ticker persists at most 50 newest entries', () async {
    final prefs = await preferences({});
    final container = ProviderContainer(overrides: [
      sharedPreferencesProvider.overrideWithValue(prefs),
    ]);
    addTearDown(container.dispose);
    final ticker = container.read(lifeInvaderProvider.notifier);
    for (var index = 0; index < 55; index++) {
      await ticker.publish(author: 'Crew', text: 'Meldung $index');
    }
    final stored = jsonDecode(prefs.getString('lifeinvader_user_posts')!) as List;
    expect(stored.length, 50);
    expect((stored.first as Map)['text'], 'Meldung 54');
    expect((stored.last as Map)['text'], 'Meldung 5');
  });

  test('safehouse claim credits once and persists the claim time', () async {
    final lastClaim = DateTime.now().millisecondsSinceEpoch - 3600000;
    final prefs = await preferences({
      safehouseClaimKey: lastClaim,
      'vice_cash_balance': 1000,
    });
    final container = ProviderContainer(overrides: [
      sharedPreferencesProvider.overrideWithValue(prefs),
    ]);
    addTearDown(container.dispose);
    final notifier = container.read(safehouseIncomeProvider.notifier);
    final amount = await notifier.claim();
    if (!AppConfig.enableSimulationModules) {
      expect(amount, 0);
      expect(container.read(viceCashProvider).balance, 1000);
      expect(prefs.getInt(safehouseClaimKey), lastClaim);
      return;
    }
    expect(amount, greaterThan(0));
    expect(container.read(viceCashProvider).balance, 1000 + amount);
    expect(prefs.getInt(safehouseClaimKey), greaterThan(lastClaim));
    expect(await notifier.claim(), 0);
    expect(container.read(viceCashProvider).balance, 1000 + amount);
  });
}
