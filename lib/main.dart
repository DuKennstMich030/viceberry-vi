import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'app.dart';
import 'providers/database_providers.dart';
import 'services/database/user_progress_db.dart';
import 'services/json_catalog_service.dart';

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
                                                                  const JsonCatalogService().loadAll(),
                                                                      userProgressDb.getCompletedPoiIds(),
                                                                        ]);

                                                                          final prefs = results[0] as SharedPreferencesWithCache;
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
                                                                                                                                  