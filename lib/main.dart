import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'app.dart';
import 'providers/database_providers.dart';
import 'config/app_config.dart';
import 'providers/safehouse_income_provider.dart';
import 'services/database/user_progress_db.dart';
import 'services/json_catalog_service.dart';
import 'services/save_migration_service.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  SystemChrome.setSystemUIOverlayStyle(
    const SystemUiOverlayStyle(
      statusBarColor: Colors.transparent,
      statusBarIconBrightness: Brightness.light,
      statusBarBrightness: Brightness.dark,
      systemNavigationBarColor: PalmGridTheme.surfaceBg,
      systemNavigationBarIconBrightness: Brightness.light,
    ),
  );

  final userProgressDb = UserProgressDb();
  final results = await Future.wait<Object>(<Future<Object>>[
    SharedPreferencesWithCache.create(
      cacheOptions: const SharedPreferencesWithCacheOptions(),
    ),
    JsonCatalogService().loadAll(),
    userProgressDb.getCompletedPoiIds(),
  ]);
  final prefs = results[0] as SharedPreferencesWithCache;
  await SaveMigrationService.migrate(prefs);
  if (AppConfig.enableSimulationModules &&
      (prefs.getInt(safehouseClaimKey) ?? 0) <= 0) {
    await prefs.setInt(safehouseClaimKey, DateTime.now().millisecondsSinceEpoch);
  }
  final catalogBundle = results[1] as CatalogBundle;

  runApp(
    ProviderScope(
      overrides: <Override>[
        userProgressDbProvider.overrideWithValue(userProgressDb),
        sharedPreferencesProvider.overrideWithValue(prefs),
        catalogBundleProvider.overrideWithValue(catalogBundle),
      ],
      child: const PalmGridApp(),
    ),
  );
}