import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../config/app_config.dart';
import '../models/hub_action.dart';
import '../models/lexicon_catalog.dart';
import '../models/radio_catalog.dart';
import '../services/tactical_search_engine.dart';
import 'app_locale_provider.dart';
import 'database_providers.dart';
import 'exchange_provider.dart';
import 'global_counters_provider.dart';
import 'ingame_apps_provider.dart';
import 'overall_progress_provider.dart';
import 'session_profile_provider.dart';
import 'story_shield_provider.dart';

final tacticalSearchIndexProvider = Provider<List<SpotlightHit>>((ref) {
  final bundle = ref.watch(importedCatalogBundleProvider);
  final language = ref.watch(appLocaleProvider).languageCode;
  final shield = ref.watch(storyShieldProvider);
  final unlocks = ref.watch(sessionSpoilerUnlocksProvider);
  final activeSafehouse = ref.watch(
    sessionProfileProvider.select((profile) => profile.activeSafehouse),
  );
  final counters = ref.watch(globalCountersProvider);
  final progress = ref.watch(overallProgressProvider);
  final moduleCounts = <String, String>{
    HubAction.map.name: '${counters.pinsOpen} offene Pins',
    HubAction.codes.name: '${bundle.safeCodes.length} Codes',
    HubAction.checklist.name: '${progress.percentage} % gesamt',
    HubAction.heistPlanner.name: '${bundle.missions.length} Einsätze',
    HubAction.viceCustoms.name: '${bundle.vehicles.length} Fahrzeuge',
    HubAction.viceFm.name: '${ViceFmStation.values.length} Sender',
    HubAction.exchange.name: '${exchangeStocks.length} Werte',
    HubAction.lexicon.name: '${lexiconTopics.length} Themen',
  };
  if (AppConfig.enablePlayableMinigames) {
    moduleCounts[HubAction.vaultCracker.name] =
        '${ref.watch(vaultStatsProvider).totalCracks} geknackt';
  }
  if (AppConfig.enableSimulationModules) {
    moduleCounts[HubAction.lifeInvader.name] =
        '${ref.watch(lifeInvaderProvider).userPosts.length} eigene Meldungen';
  }

  return TacticalSearchEngine.buildIndex(
    bundle: bundle,
    languageCode: language,
    storyShield: shield,
    sessionUnlocks: unlocks,
    activeSafehouse: activeSafehouse,
    moduleCounts: moduleCounts,
  );
});
