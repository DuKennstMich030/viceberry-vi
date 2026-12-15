import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../app.dart';
import '../config/app_config.dart';
import '../models/hub_action.dart';
import '../providers/database_providers.dart';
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
import 'legal_screen.dart';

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
  Timer? _quickResumeWrite;

  static const String _quickResumeKey = 'viceberry_quick_resume';
  static const String _onboardingDisclaimerKey =
      'session_first_launch_disclaimer_shown';

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      unawaited(_showFirstLaunchDisclaimer());
    });
  }

  Future<void> _showFirstLaunchDisclaimer() async {
    if (!mounted) return;
    final preferences = ref.read(sharedPreferencesProvider);
    if (preferences.getBool(_onboardingDisclaimerKey) == true) return;
    await showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (context) => AlertDialog(
        title: const Text('Hinweis zum Fanprojekt'),
        content: const Text(
          '${AppConfig.appName} ist ein unabhängiger Offline-Guide, enthält kein Spiel und '
          'steht in keiner Verbindung zu Take-Two Interactive Software, Inc. '
          'Weiterführende Marken- und Rechtshinweise findest du unter '
          '„Rechtliches & Backup“.',
        ),
        actions: [
          FilledButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('Verstanden'),
          ),
        ],
      ),
    );
    if (mounted) await preferences.setBool(_onboardingDisclaimerKey, true);
  }

  void _scheduleQuickResumeWrite() {
    _quickResumeWrite?.cancel();
    _quickResumeWrite = Timer(const Duration(milliseconds: 300), () {
      final value = <int>[
        _selectedIndex,
        _codexTab,
        _savesTab,
        _customsTab,
        _lifeTab,
        _guideSegment.index,
      ].join(';');
      unawaited(
        ref.read(sharedPreferencesProvider).setString(_quickResumeKey, value),
      );
    });
  }

  void _quickResume() {
    final stored =
        ref.read(sharedPreferencesProvider).getString(_quickResumeKey);
    final parsed = stored?.split(';').map(int.tryParse).toList();
    final values = parsed?.map((value) => value ?? -1).toList();
    final route = values != null && values.isNotEmpty ? values[0] : 1;
    final hiddenStoreModule =
        (!AppConfig.enableSimulationModules && route == 8) ||
            (!AppConfig.enablePlayableMinigames && route == 9);
    if (route < 0 || route > 10 || hiddenStoreModule) {
      setState(() => _selectedIndex = 1);
      return;
    }
    setState(() {
      _selectedIndex = route;
      if (values != null && values.length == 6) {
        if (values[1] >= 0 && values[1] <= 2) _codexTab = values[1];
        if (values[2] >= 0 && values[2] <= 2) _savesTab = values[2];
        if (values[3] >= 0 && values[3] <= 1) _customsTab = values[3];
        if (values[4] >= 0 && values[4] <= 1) _lifeTab = values[4];
        final segment = values[5];
        if (segment >= 0 && segment < ProgressGuideSegment.values.length) {
          _guideSegment = ProgressGuideSegment.values[segment];
        }
      }
    });
  }

  void _navigateFromHub(HubAction action, {String? query}) {
    final destination = switch (action) {
      HubAction.map => 1,
      HubAction.codes || HubAction.arsenal || HubAction.lexicon => 2,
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
      HubAction.legal => 10,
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
        case HubAction.lexicon:
          _codexTab = 2;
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
    _scheduleQuickResumeWrite();
  }

  @override
  void dispose() {
    _quickResumeWrite?.cancel();
    super.dispose();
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
        _scheduleQuickResumeWrite();
      }
    });
    final selectedSaveTab = _savesTab >
            (AppConfig.enableSimulationModules ? 2 : 1)
        ? (AppConfig.enableSimulationModules ? 2 : 1)
        : _savesTab;
    final selectedLifeTab =
        AppConfig.enableSimulationModules ? _lifeTab : 0;

    return Scaffold(
      extendBodyBehindAppBar: _selectedIndex == 1,
      appBar: onboardingComplete && _selectedIndex != 0 && _selectedIndex != 1
          ? AppBar(
              backgroundColor:
                  _selectedIndex == 1 ? Colors.black.withValues(alpha: 0.35) : null,
              elevation: _selectedIndex == 1 ? 0 : null,
              leading: IconButton(
                tooltip: isGerman ? 'Zurück zum Hub' : 'Back to hub',
                onPressed: () {
                  setState(() => _selectedIndex = 0);
                  _scheduleQuickResumeWrite();
                },
                icon: const Icon(Icons.arrow_back),
              ),
              title: Text(
                switch (_selectedIndex) {
                  1 => isGerman ? 'Karte' : 'Map',
                  2 => switch (_codexTab) {
                      0 => 'Codes & Tresore',
                      1 => 'Ausrüstung',
                      _ => 'Überlebenswissen',
                    },
                  3 => 'Fortschritt · Cheats · Guides',
                  4 => switch (selectedSaveTab) {
                      0 => 'Spielstände & Story',
                      1 => 'Einsatzplanung',
                      _ => 'Crew-Verwaltung',
                    },
                  5 => 'Gerät & Einstellungen',
                  6 => _customsTab == 0
                      ? 'Taktik-Werkstatt'
                      : 'Fuhrpark',
                  7 => 'Funk-Kanal',
                  8 => selectedLifeTab == 0
                      ? 'Einsatz-Ticker'
                      : 'Syndikat-Börse',
                  9 => 'Tresortraining',
                  10 => 'Rechtliches & Backup',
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
              children: <Widget>[
                HomeHubScreen(
                  onNavigate: _navigateFromHub,
                  onQuickResume: _quickResume,
                ),
                MapScreen(onBack: () {
                  setState(() => _selectedIndex = 0);
                  _scheduleQuickResumeWrite();
                }),
                HubTabbedHost(
                  selected: _codexTab,
                  onChanged: (tab) {
                    setState(() => _codexTab = tab);
                    _scheduleQuickResumeWrite();
                  },
                  tabs: [
                    HubTab(
                      label: 'Codes',
                      icon: Icons.lock_outline,
                      child: CodeVaultScreen(
                        initialSearchQuery: _codeSearchQuery,
                      ),
                    ),
                    const HubTab(
                      label: 'Waffen',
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
                  selected: selectedSaveTab,
                  onChanged: (tab) {
                    setState(() => _savesTab = tab);
                    _scheduleQuickResumeWrite();
                  },
                  tabs: [
                    HubTab(
                      label: 'Spielstände',
                      icon: Icons.save_outlined,
                      child: const SavesStoryScreen(),
                    ),
                    HubTab(
                      label: 'Einsätze',
                      icon: Icons.account_balance_wallet_outlined,
                      child: HeistPlannerScreen(onNavigate: _navigateFromHub),
                    ),
                    if (AppConfig.enableSimulationModules)
                      const HubTab(
                        label: 'Crew',
                        icon: Icons.nightlife_outlined,
                        child: ViceEmpireScreen(),
                      ),
                  ],
                ),
                const DeviceLegalScreen(),
                HubTabbedHost(
                  selected: _customsTab,
                  onChanged: (tab) {
                    setState(() => _customsTab = tab);
                    _scheduleQuickResumeWrite();
                  },
                  tabs: [
                    const HubTab(
                      label: 'Taktik-Werkstatt',
                      icon: Icons.directions_car_filled_outlined,
                      child: ViceCustomsScreen(),
                    ),
                    HubTab(
                      label: 'Fuhrpark',
                      icon: Icons.garage_outlined,
                      child: VehicleCatalogScreen(onNavigate: _navigateFromHub),
                    ),
                  ],
                ),
                ViceFmScreen(onNavigate: _navigateFromHub),
                if (AppConfig.enableSimulationModules)
                  HubTabbedHost(
                    selected: selectedLifeTab,
                    onChanged: (tab) {
                      setState(() => _lifeTab = tab);
                      _scheduleQuickResumeWrite();
                    },
                    tabs: const [
                      HubTab(
                        label: 'Einsatz-Ticker',
                        icon: Icons.dynamic_feed,
                        child: LifeInvaderScreen(),
                      ),
                      HubTab(
                        label: 'Syndikat-Börse',
                        icon: Icons.candlestick_chart_outlined,
                        child: ExchangeScreen(),
                      ),
                    ],
                  )
                else
                  const SizedBox.shrink(),
                if (AppConfig.enablePlayableMinigames)
                  const VaultGameScreen()
                else
                  const SizedBox.shrink(),
                const LegalScreen(),
              ].asMap().entries.map((entry) => TickerMode(
                    enabled: entry.key == _selectedIndex,
                    child: entry.value,
                  )).toList(growable: false),
            ),
    );
  }
}
