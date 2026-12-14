import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../app.dart';
import '../config/app_config.dart';
import '../providers/map_filter_provider.dart';
import '../providers/session_profile_provider.dart';
import 'code_vault_screen.dart';
import 'device_legal_screen.dart';
import 'exchange_screen.dart';
import 'heist_planner_screen.dart';
import 'home_hub_screen.dart';
import 'lifeinvader_screen.dart';
import 'map_screen.dart';
import 'onboarding_screen.dart';
import 'progress_guides_screen.dart';
import 'saves_story_screen.dart';
import 'vice_customs_screen.dart';
import 'vault_game_screen.dart';
import 'vehicle_catalog_screen.dart';
import 'vice_fm_screen.dart';
import '../widgets/hub_tabbed_host.dart';
import 'ammu_nation_screen.dart';
import 'survival_lexicon_screen.dart';
import 'vice_empire_screen.dart';

class ShellScreen extends ConsumerStatefulWidget {
  const ShellScreen({super.key});

  @override
  ConsumerState<ShellScreen> createState() => _ShellScreenState();
}

class _ShellScreenState extends ConsumerState<ShellScreen> {
  int _selectedIndex = 0;
  int _codexTab = 0;
  int _savesTab = 0;
  int _customsTab = 0;
  int _lifeTab = 0;
  String _codeSearchQuery = '';
  ProgressGuideSegment _guideSegment = ProgressGuideSegment.checklist;

  void _navigateFromHub(HubAction action, {String? query}) {
    final destination = switch (action) {
      HubAction.map => 1,
      HubAction.codes || HubAction.arsenal => 2,
      HubAction.checklist => 3,
      HubAction.saves || HubAction.heistPlanner => 4,
      HubAction.cheats => 3,
      HubAction.guides => 3,
      HubAction.device => 5,
      HubAction.oledHud => 0,
      HubAction.viceCustoms || HubAction.vehicleCatalog => 6,
      HubAction.viceFm => 7,
      HubAction.lifeInvader || HubAction.exchange => 8,
      HubAction.vaultCracker => 9,
    };
    setState(() {
      switch (action) {
        case HubAction.saves:
          _savesTab = 0;
        case HubAction.heistPlanner:
          _savesTab = 1;
        case HubAction.viceCustoms:
          _customsTab = 0;
        case HubAction.vehicleCatalog:
          _customsTab = 1;
        case HubAction.arsenal:
          _codexTab = 1;
        case HubAction.lifeInvader:
          _lifeTab = 0;
        case HubAction.exchange:
          _lifeTab = 1;
        default:
      }
      if (action == HubAction.codes) {
        _codeSearchQuery = query ?? '';
        _codexTab = 0;
      }
      if (action == HubAction.checklist) {
        _guideSegment = ProgressGuideSegment.checklist;
      } else if (action == HubAction.cheats) {
        _guideSegment = ProgressGuideSegment.cheats;
      } else if (action == HubAction.guides) {
        _guideSegment = ProgressGuideSegment.bugs;
      }
      _selectedIndex = destination;
    });
  }

  @override
  Widget build(BuildContext context) {
    final isGerman = ref.watch(appLocaleProvider).languageCode == 'de';
    final onboardingComplete = ref.watch(
      sessionProfileProvider.select((profile) => profile.onboardingComplete),
    );

    ref.listen<String?>(mapFocusRequestProvider, (prev, next) {
      if (next != null && next.isNotEmpty && _selectedIndex != 1) {
        setState(() => _selectedIndex = 1);
      }
    });

    return Scaffold(
      extendBodyBehindAppBar: _selectedIndex == 1,
      appBar: onboardingComplete && _selectedIndex != 0
          ? AppBar(
              backgroundColor:
                  _selectedIndex == 1 ? Colors.black.withValues(alpha: 0.35) : null,
              elevation: _selectedIndex == 1 ? 0 : null,
              leading: IconButton(
                tooltip: isGerman ? 'Zurück zum Hub' : 'Back to hub',
                onPressed: () => setState(() => _selectedIndex = 0),
                icon: const Icon(Icons.arrow_back),
              ),
              title: Text(
                switch (_selectedIndex) {
                  1 => isGerman ? 'Karte' : 'Map',
                  2 => switch (_codexTab) {
                      0 => 'Codex & Codes',
                      1 => 'Ammu-Nation Arsenal',
                      _ => 'Survival-Lexikon',
                    },
                  3 => isGerman
                      ? '100 % · Cheats · Guides'
                      : 'Progress & Guides',
                  4 => switch (_savesTab) {
                      0 => 'Saves & Story',
                      1 => 'Heist-Planer',
                      _ => 'Vice Empire',
                    },
                  5 => isGerman ? 'Gerät & Backup' : 'Device & Backup',
                  6 => _customsTab == 0
                      ? 'Vice Customs'
                      : 'Leonida Autohaus & Fleet',
                  7 => 'Vice-FM Radio',
                  8 => _lifeTab == 0
                      ? 'LifeInvader Leonida'
                      : 'Leonida Exchange (BAWSAQ)',
                  9 => 'Neon Vault Cracker',
                  _ => AppConfig.appNameUpper,
                },
              ),
            )
          : null,
      body: !onboardingComplete
          ? OnboardingScreen(
              onCompleted: () => setState(() => _selectedIndex = 0),
            )
          : IndexedStack(
              index: _selectedIndex,
              children: [
                HomeHubScreen(onNavigate: _navigateFromHub),
                const MapScreen(),
                HubTabbedHost(
                  selected: _codexTab,
                  onChanged: (tab) => setState(() => _codexTab = tab),
                  tabs: [
                    HubTab(
                      label: 'Codes',
                      icon: Icons.lock_outline,
                      child: CodeVaultScreen(
                        initialSearchQuery: _codeSearchQuery,
                      ),
                    ),
                    const HubTab(
                      label: 'Ammu-Nation',
                      icon: Icons.gps_fixed,
                      child: AmmuNationScreen(),
                    ),
                    const HubTab(
                      label: 'Lexikon',
                      icon: Icons.menu_book_outlined,
                      child: SurvivalLexiconScreen(),
                    ),
                  ],
                ),
                ProgressGuidesScreen(initialSegment: _guideSegment),
                HubTabbedHost(
                  selected: _savesTab,
                  onChanged: (tab) => setState(() => _savesTab = tab),
                  tabs: [
                    HubTab(
                      label: 'Saves & Story',
                      icon: Icons.save_outlined,
                      child: const SavesStoryScreen(),
                    ),
                    HubTab(
                      label: 'Heist-Planer',
                      icon: Icons.account_balance_wallet_outlined,
                      child: HeistPlannerScreen(onNavigate: _navigateFromHub),
                    ),
                    const HubTab(
                      label: 'Vice Empire',
                      icon: Icons.nightlife_outlined,
                      child: ViceEmpireScreen(),
                    ),
                  ],
                ),
                const DeviceLegalScreen(),
                HubTabbedHost(
                  selected: _customsTab,
                  onChanged: (tab) => setState(() => _customsTab = tab),
                  tabs: [
                    const HubTab(
                      label: 'Vice Customs',
                      icon: Icons.directions_car_filled_outlined,
                      child: ViceCustomsScreen(),
                    ),
                    HubTab(
                      label: 'Autohaus & Fleet',
                      icon: Icons.garage_outlined,
                      child: VehicleCatalogScreen(onNavigate: _navigateFromHub),
                    ),
                  ],
                ),
                ViceFmScreen(onNavigate: _navigateFromHub),
                HubTabbedHost(
                  selected: _lifeTab,
                  onChanged: (tab) => setState(() => _lifeTab = tab),
                  tabs: const [
                    HubTab(
                      label: 'LifeInvader',
                      icon: Icons.dynamic_feed,
                      child: LifeInvaderScreen(),
                    ),
                    HubTab(
                      label: 'Leonida Exchange',
                      icon: Icons.candlestick_chart_outlined,
                      child: ExchangeScreen(),
                    ),
                  ],
                ),
                const VaultGameScreen(),
              ],
            ),
    );
  }
}
