import 'dart:ui' show FontFeature, ImageFilter;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../app.dart';
import '../config/app_config.dart';
import '../models/mission_model.dart';
import '../models/poi_model.dart';
import '../models/safe_code_model.dart';
import '../providers/database_providers.dart';
import '../providers/exchange_provider.dart';
import '../providers/global_counters_provider.dart';
import '../providers/map_filter_provider.dart';
import '../providers/overall_progress_provider.dart';
import '../providers/ingame_apps_provider.dart';
import '../providers/session_profile_provider.dart';
import '../providers/story_shield_provider.dart';
import '../providers/vice_cash_provider.dart';
import '../services/ifruit_feedback_service.dart';
import '../widgets/spotlight_search_sheet.dart';
import '../widgets/vice_id_card.dart';
import 'lifeinvader_screen.dart';
import 'vice_fm_screen.dart';

enum HubAction {
  map,
  codes,
  checklist,
  saves,
  cheats,
  guides,
  device,
  oledHud,
  viceCustoms,
  viceFm,
  heistPlanner,
  lifeInvader,
  vaultCracker,
  exchange,
  vehicleCatalog,
  arsenal,
}

class _NextMove {
  const _NextMove({
    required this.label,
    required this.text,
    required this.icon,
    required this.onTap,
  });

  final String label;
  final String text;
  final IconData icon;
  final VoidCallback onTap;
}

class _HubActionData {
  const _HubActionData(
    this.action,
    this.label,
    this.icon,
    this.gradient,
  );

  final HubAction action;
  final String label;
  final IconData icon;
  final List<Color> gradient;
}

class _ChapterProgressBadge extends StatelessWidget {
  const _ChapterProgressBadge({
    required this.chapter,
    required this.completed,
    required this.total,
    required this.active,
    required this.accent,
  });

  final int chapter;
  final int completed;
  final int total;
  final bool active;
  final Color accent;

  @override
  Widget build(BuildContext context) {
    final percent = total == 0 ? 0 : (completed * 100 / total).round();
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 4),
      decoration: BoxDecoration(
        color: active ? accent.withValues(alpha: 0.18) : Colors.white10,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(
          color: active ? accent.withValues(alpha: 0.7) : Colors.white12,
        ),
      ),
      child: Text(
        'K$chapter · $percent %',
        style: TextStyle(
          color: active ? accent : Colors.white70,
          fontSize: 9,
          fontWeight: FontWeight.w800,
        ),
      ),
    );
  }
}

class HomeHubScreen extends ConsumerStatefulWidget {
  const HomeHubScreen({
    required this.onNavigate,
    required this.onQuickResume,
    super.key,
  });

  final void Function(HubAction action, {String? query}) onNavigate;
  final VoidCallback onQuickResume;

  @override
  ConsumerState<HomeHubScreen> createState() => _HomeHubScreenState();
}

class _HomeHubScreenState extends ConsumerState<HomeHubScreen> {
  static const List<List<_HubActionData>> _launcherRows = [
    [
      _HubActionData(HubAction.map, 'Karte', Icons.map_rounded,
          [Color(0xFF00C6FF), Color(0xFF0072FF)]),
      _HubActionData(HubAction.codes, 'Codex', Icons.dialpad_rounded,
          [Color(0xFFB721FF), Color(0xFF21D4FD)]),
      _HubActionData(HubAction.checklist, '100 %', Icons.checklist_rounded,
          [Color(0xFF7CFF6B), Color(0xFF00B09B)]),
      _HubActionData(HubAction.heistPlanner, 'Raubzüge',
          Icons.account_balance_rounded, [Color(0xFFFF512F), Color(0xFFDD2476)]),
    ],
    [
      _HubActionData(HubAction.viceCustoms, 'Werkstatt',
          Icons.directions_car_filled_rounded,
          [Color(0xFFFFB347), Color(0xFFFF5E62)]),
      _HubActionData(HubAction.viceFm, 'Vice-FM', Icons.radio_rounded,
          [Color(0xFFFF65C3), Color(0xFF7F5AF0)]),
      _HubActionData(HubAction.lifeInvader, 'LifeInvader',
          Icons.dynamic_feed_rounded, [Color(0xFF4FACFE), Color(0xFF8E2DE2)]),
      _HubActionData(HubAction.vaultCracker, 'Tresor', Icons.lock_open_rounded,
          [Color(0xFF11998E), Color(0xFF38EF7D)]),
    ],
  ];

  final TextEditingController _safeSearchController = TextEditingController();

  @override
  void dispose() {
    _safeSearchController.dispose();
    super.dispose();
  }

  String _formatDuration(Duration duration) {
    final totalSeconds = duration.inSeconds;
    final hours = totalSeconds ~/ 3600;
    final minutes = (totalSeconds % 3600) ~/ 60;
    final seconds = totalSeconds % 60;
    String twoDigits(int value) => value.toString().padLeft(2, '0');

    return hours > 0
        ? '${twoDigits(hours)}:${twoDigits(minutes)}:${twoDigits(seconds)}'
        : '${twoDigits(minutes)}:${twoDigits(seconds)}';
  }

  void _openStoryShield() {
    HapticFeedback.selectionClick();
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: PalmGridTheme.surfaceBg,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(18)),
      ),
      builder: (context) => const _HomeStoryShieldSheet(),
    );
  }

  void _openPlayerCockpit() {
    HapticFeedback.selectionClick();
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: PalmGridTheme.surfaceBg,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(18)),
      ),
      builder: (context) => const _PlayerCockpitSheet(),
    );
  }

  void _openQuickControl() {
    ref.read(iFruitFeedbackProvider).tap();
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: PalmGridTheme.surfaceBg,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(18)),
      ),
      builder: (sheetContext) => _QuickControlSheet(
        onOpenDevice: () {
          Navigator.of(sheetContext).pop();
          widget.onNavigate(HubAction.device);
        },
      ),
    );
  }

  void _openCodeSearch(SafeCodeModel code) {
    widget.onNavigate(
      HubAction.codes,
      query: code.title.resolve(ref.read(appLocaleProvider).languageCode),
    );
  }

  void _tapAction(HubAction action) {
    ref.read(iFruitFeedbackProvider).tap();
    if (action == HubAction.oledHud) {
      ref.read(sessionProfileProvider.notifier).setOledHudEnabled(true);
    } else {
      widget.onNavigate(action);
    }
  }

  String? _badgeFor(HubAction action) {
    switch (action) {
      case HubAction.map:
        final open = ref.watch(globalCountersProvider.select((c) => c.pinsOpen));
        return open > 0 ? '$open' : null;
      case HubAction.vaultCracker:
        return _compactCash(ref.watch(viceCashProvider).balance);
      case HubAction.lifeInvader:
        final stalked = ref.watch(
          lifeInvaderProvider.select((state) => state.stalkedIds),
        );
        final unread = lifeInvaderFeedPostIds
            .where((id) => !stalked.contains(id))
            .length;
        return unread > 0 ? '$unread' : null;
      default:
        return null;
    }
  }

  String _compactCash(int value) {
    if (value >= 1000000) return '\$${(value / 1000000).toStringAsFixed(1)}M';
    if (value >= 1000) return '\$${(value / 1000).round()}k';
    return '\$$value';
  }

  Widget _buildAppIcon(_HubActionData data) {
    final badge = _badgeFor(data.action);
    final isCash = data.action == HubAction.vaultCracker;
    return Expanded(
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () => _tapAction(data.action),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            SizedBox(
              width: 66,
              height: 62,
              child: Stack(
                clipBehavior: Clip.none,
                alignment: Alignment.center,
                children: [
                  Container(
                    width: 58,
                    height: 58,
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(16),
                      gradient: LinearGradient(
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                        colors: data.gradient,
                      ),
                      border: Border.all(
                        color: Colors.white.withValues(alpha: 0.35),
                      ),
                      boxShadow: [
                        BoxShadow(
                          color: data.gradient.first.withValues(alpha: 0.55),
                          blurRadius: 14,
                          spreadRadius: 0.5,
                        ),
                      ],
                    ),
                    child: Icon(data.icon, color: Colors.white, size: 30),
                  ),
                  if (badge != null)
                    Positioned(
                      top: 0,
                      right: 0,
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 5,
                          vertical: 1.5,
                        ),
                        decoration: BoxDecoration(
                          color: isCash
                              ? const Color(0xFF6BFF9E)
                              : const Color(0xFFFF3B6B),
                          borderRadius: BorderRadius.circular(9),
                          border: Border.all(color: Colors.black, width: 1),
                        ),
                        child: Text(
                          badge,
                          style: TextStyle(
                            color: isCash ? Colors.black : Colors.white,
                            fontSize: 9.5,
                            fontWeight: FontWeight.w900,
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(height: 4),
            Text(
              data.label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                color: Colors.white,
                fontSize: 11,
                fontWeight: FontWeight.w700,
                shadows: [Shadow(color: Colors.black87, blurRadius: 4)],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildPlayerProfile() {
    final profile = ref.watch(sessionProfileProvider);
    final progress = ref.watch(overallProgressProvider);
    final accent = Color(profile.hubAccentTheme.colorValue);
    final focus = switch (profile.characterFocus) {
      CharacterFocus.lucia => 'Lucia',
      CharacterFocus.jason => 'Jason',
      CharacterFocus.both => 'Beide',
    };

    return Material(
      color: Colors.black.withValues(alpha: 0.42),
      borderRadius: BorderRadius.circular(13),
      child: InkWell(
        onTap: () => ViceIdCard.show(
          context,
          onTapGarage: () => widget.onNavigate(HubAction.vehicleCatalog),
          onTapArsenal: () => widget.onNavigate(HubAction.arsenal),
          onTapMap: () => widget.onNavigate(HubAction.map),
          onTapCodex: () => widget.onNavigate(HubAction.codes),
        ),
        onLongPress: _openPlayerCockpit,
        borderRadius: BorderRadius.circular(13),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 4),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(13),
            border: Border.all(color: Colors.white.withValues(alpha: 0.18)),
          ),
          child: Row(
            children: [
              const Icon(Icons.person_outline, size: 15),
              const SizedBox(width: 2),
              Expanded(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: Text(
                    '${profile.playerName.isEmpty ? AppConfig.appName : profile.playerName} · $focus',
                    maxLines: 1,
                    softWrap: false,
                    style: const TextStyle(
                      fontSize: 9.5,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 3),
              Tooltip(
                message:
                    '${progress.completedCount} / ${progress.totalCount} · ${progress.percentage}%',
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
                  decoration: BoxDecoration(
                    color: accent.withValues(alpha: 0.16),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text(
                    '${progress.percentage}%',
                    style: TextStyle(
                      color: accent,
                      fontSize: 9.5,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildSessionTimer() {
    final profile = ref.watch(sessionProfileProvider);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 3),
      decoration: BoxDecoration(
        color: Colors.black.withValues(alpha: 0.42),
        borderRadius: BorderRadius.circular(13),
        border: Border.all(color: Colors.white.withValues(alpha: 0.18)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          IconButton(
            tooltip: profile.sessionRunning ? 'Session pausieren' : 'Session starten',
            visualDensity: VisualDensity.compact,
            constraints: const BoxConstraints.tightFor(width: 28, height: 30),
            padding: EdgeInsets.zero,
            icon: Icon(
              profile.sessionRunning ? Icons.pause : Icons.play_arrow,
              size: 17,
            ),
            onPressed: () {
              final notifier = ref.read(sessionProfileProvider.notifier);
              if (profile.sessionRunning) {
                notifier.pauseSessionTimer();
              } else {
                notifier.startSessionTimer();
              }
            },
          ),
          Text(
            _formatDuration(profile.sessionDuration),
            style: const TextStyle(
              fontFeatures: [FontFeature.tabularFigures()],
              fontSize: 11,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(width: 6),
        ],
      ),
    );
  }

  Widget _buildPhoneBar() {
    final accent = Color(
      ref.watch(sessionProfileProvider).hubAccentTheme.colorValue,
    );
    return InkWell(
      onTap: _openQuickControl,
      child: Container(
      height: 22,
      color: Colors.black.withValues(alpha: 0.55),
      padding: const EdgeInsets.symmetric(horizontal: 12),
      child: Row(
        children: [
          Icon(Icons.signal_cellular_alt, size: 11, color: accent),
          const SizedBox(width: 4),
          Expanded(
            child: Text(
              'VICE-NET 5G · LEONIDA OS · 100 %',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: accent,
                fontSize: 9,
                fontWeight: FontWeight.w800,
                letterSpacing: 1,
              ),
            ),
          ),
          Icon(Icons.tune, size: 11, color: accent),
          const SizedBox(width: 6),
          const Icon(Icons.battery_full, size: 12, color: Colors.white70),
        ],
      ),
    ),
    );
  }

  Widget _buildSpotlightButton() {
    final accent = Color(
      ref.watch(sessionProfileProvider).hubAccentTheme.colorValue,
    );
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 6, 12, 0),
      child: Material(
        color: Colors.black.withValues(alpha: 0.42),
        borderRadius: BorderRadius.circular(13),
        child: InkWell(
          borderRadius: BorderRadius.circular(13),
          onTap: () => SpotlightSearchSheet.show(
            context,
            onNavigate: widget.onNavigate,
          ),
          child: Container(
            height: 36,
            padding: const EdgeInsets.symmetric(horizontal: 12),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(13),
              border: Border.all(color: Colors.white.withValues(alpha: 0.18)),
            ),
            child: Row(
              children: [
                Icon(Icons.search, size: 18, color: accent),
                const SizedBox(width: 8),
                const Expanded(
                  child: Text(
                    'Spotlight – Pins, Codes, Autos, Waffen …',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: Colors.white70,
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildStatusBar(int chapter) {
    final accent = Color(
      ref.watch(sessionProfileProvider).hubAccentTheme.colorValue,
    );
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 6, 12, 0),
      child: Row(
        children: [
          Expanded(child: _buildPlayerProfile()),
          const SizedBox(width: 5),
          _buildSessionTimer(),
          const SizedBox(width: 4),
          IconButton(
            tooltip: 'OLED-Tischmodus',
            visualDensity: VisualDensity.compact,
            style: IconButton.styleFrom(
              backgroundColor: Colors.black.withValues(alpha: 0.42),
              foregroundColor: Colors.white,
              side: BorderSide(color: Colors.white.withValues(alpha: 0.18)),
            ),
            onPressed: () => ref
                .read(sessionProfileProvider.notifier)
                .setOledHudEnabled(true),
            icon: const Icon(Icons.dark_mode_outlined, size: 19),
          ),
          const SizedBox(width: 2),
          IconButton(
            tooltip: 'Story-Shield Kapitel $chapter',
            visualDensity: VisualDensity.compact,
            style: IconButton.styleFrom(
              backgroundColor: Colors.black.withValues(alpha: 0.42),
              foregroundColor: accent,
              side: BorderSide(color: Colors.white.withValues(alpha: 0.18)),
            ),
            onPressed: _openStoryShield,
            icon: const Icon(Icons.shield_outlined, size: 19),
          ),
        ],
      ),
    );
  }

  Widget _buildQuickSafeDial(
    List<SafeCodeModel> matches,
    String languageCode,
    bool hasQuickSearch,
  ) {
    final accent = Color(
      ref.watch(sessionProfileProvider).hubAccentTheme.colorValue,
    );
    return ClipRRect(
      borderRadius: BorderRadius.circular(14),
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 12, sigmaY: 12),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
          decoration: BoxDecoration(
            color: Colors.black.withValues(alpha: 0.48),
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: Colors.white.withValues(alpha: 0.2)),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              SizedBox(
                height: 42,
                child: TextField(
                  controller: _safeSearchController,
                  onChanged: (_) => setState(() {}),
                  onSubmitted: (_) {
                    if (matches.isNotEmpty) _openCodeSearch(matches.first);
                  },
                  textInputAction: TextInputAction.search,
                  style: const TextStyle(fontSize: 13, color: Colors.white),
                  decoration: InputDecoration(
                    isDense: true,
                    hintText: 'Quick-Safe-Dial · Code oder Ort',
                    hintStyle: const TextStyle(
                      color: Colors.white70,
                      fontSize: 12,
                    ),
                    prefixIcon: Icon(
                      Icons.dialpad_outlined,
                      size: 18,
                      color: accent,
                    ),
                    suffixIcon: _safeSearchController.text.isEmpty
                        ? null
                        : IconButton(
                            visualDensity: VisualDensity.compact,
                            icon: const Icon(Icons.close, size: 16),
                            onPressed: () {
                              _safeSearchController.clear();
                              setState(() {});
                            },
                          ),
                  ),
                ),
              ),
              if (hasQuickSearch && matches.isNotEmpty)
                InkWell(
                  onTap: () => _openCodeSearch(matches.first),
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(4, 6, 4, 2),
                    child: Row(
                      children: [
                        Icon(
                          Icons.lock_open_outlined,
                          size: 16,
                          color: accent,
                        ),
                        const SizedBox(width: 7),
                        Expanded(
                          child: Text(
                            matches.first.title.resolve(languageCode),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                        const Icon(
                          Icons.north_east,
                          size: 15,
                          color: Colors.white70,
                        ),
                      ],
                    ),
                  ),
                ),
              if (hasQuickSearch && matches.isEmpty)
                const Padding(
                  padding: EdgeInsets.only(top: 5),
                  child: Align(
                    alignment: Alignment.centerLeft,
                    child: Text(
                      'Kein freigegebener Safe/Code gefunden',
                      style: TextStyle(color: Colors.white70, fontSize: 11),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  /// Ermittelt den nächsten offenen Schritt: PONR-Anker > offener Safe > Trophäe.
  _NextMove _nextMove(
    List<MissionModel> chapterWarnings,
    int chapter,
    String languageCode,
  ) {
    final shield = ref.watch(storyShieldProvider);
    final completedMissions =
        ref.watch(completedMissionIdsProvider).valueOrNull ??
            const <String>{};
    final foundPois = ref.watch(foundPoiIdsProvider);
    final unlockedTrophies =
        ref.watch(unlockedTrophyIdsProvider).valueOrNull ?? const <String>{};

    for (final warning in chapterWarnings) {
      if (completedMissions.contains(warning.id)) continue;
      final warningText = warning.ponrWarning.isNotEmpty
          ? warning.ponrWarning.resolve(languageCode)
          : warning.financialWarning.isNotEmpty
              ? warning.financialWarning.resolve(languageCode)
              : warning.mechanicsNote.resolve(languageCode);
      return _NextMove(
        label: 'NEXT BEST MOVE · PONR · K$chapter',
        text: '${warning.title.resolve(languageCode)}: $warningText',
        icon: Icons.warning_amber_rounded,
        onTap: () => widget.onNavigate(HubAction.heistPlanner),
      );
    }

    for (final safe in ref.watch(safeCodesCatalogProvider)) {
      final poiId = safe.linkedPoiId;
      if (poiId == null || poiId.isEmpty || foundPois.contains(poiId)) continue;
      if (!shield.isVisible(
        storyChapter: safe.storyChapter,
        spoilerTier: safe.spoilerTier,
      )) {
        continue;
      }
      final title = safe.title.resolve(languageCode);
      return _NextMove(
        label: 'NEXT BEST MOVE · SAFE · K$chapter',
        text: 'Offener Safe: $title',
        icon: Icons.lock_outline,
        onTap: () => widget.onNavigate(HubAction.codes, query: title),
      );
    }

    for (final trophy in ref.watch(checklistCatalogProvider).trophies) {
      if (unlockedTrophies.contains(trophy.id) ||
          trophy.isSecret ||
          trophy.storyChapter > chapter) {
        continue;
      }
      return _NextMove(
        label: 'NEXT BEST MOVE · TROPHÄE · K$chapter',
        text: trophy.title.resolve(languageCode),
        icon: Icons.emoji_events_outlined,
        onTap: () => widget.onNavigate(HubAction.checklist),
      );
    }

    return _NextMove(
      label: 'NEXT BEST MOVE · K$chapter',
      text: 'Alles erledigt – zocke Neon Vault oder stöbere in LifeInvader.',
      icon: Icons.check_circle_outline,
      onTap: () => widget.onNavigate(HubAction.vaultCracker),
    );
  }

  Widget _buildPonrBanner(_NextMove move) {
    final accent = Color(
      ref.watch(sessionProfileProvider).hubAccentTheme.colorValue,
    );

    return Container(
      decoration: BoxDecoration(
        color: const Color(0xDD1B0E23),
        borderRadius: BorderRadius.circular(13),
        border: Border.all(color: accent.withValues(alpha: 0.65)),
        boxShadow: [
          BoxShadow(
            color: accent.withValues(alpha: 0.2),
            blurRadius: 16,
            spreadRadius: 1,
          ),
        ],
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(13),
        onTap: move.onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 8),
          child: Row(
            children: [
              Icon(
                move.icon,
                color: accent,
                size: 20,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      move.label,
                      style: TextStyle(
                        color: accent,
                        fontSize: 9,
                        letterSpacing: 1.1,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      move.text,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 11,
                        height: 1.15,
                      ),
                    ),
                  ],
                ),
              ),
              const Icon(
                Icons.chevron_right,
                size: 18,
                color: Colors.white70,
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildMiniRadio() {
    final fm = ref.watch(viceFmControllerProvider);
    return ListenableBuilder(
      listenable: fm,
      builder: (context, _) {
        if (!fm.active) return const SizedBox.shrink();
        final station = fm.station;
        final accent = station.accent;
        final track = fm.currentTrack;
        return Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: () => widget.onNavigate(HubAction.viceFm),
            child: Container(
              padding: const EdgeInsets.fromLTRB(12, 6, 6, 6),
              decoration: BoxDecoration(
                color: Colors.black.withValues(alpha: 0.45),
                borderRadius: BorderRadius.circular(18),
                border: Border.all(color: accent.withValues(alpha: 0.6)),
              ),
              child: Row(
                children: [
                  Icon(Icons.radio, color: accent, size: 22),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          '${station.title} · ${station.frequency}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: accent,
                            fontSize: 12,
                            fontWeight: FontWeight.w900,
                          ),
                        ),
                        Text(
                          '${track.title} – ${track.artist}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: Colors.white70,
                            fontSize: 11,
                          ),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    tooltip: fm.playing ? 'Pause' : 'Play',
                    visualDensity: VisualDensity.compact,
                    onPressed: () {
                      HapticFeedback.selectionClick();
                      fm.togglePlayback();
                    },
                    icon: Icon(
                      fm.playing ? Icons.pause_circle_filled : Icons.play_circle_fill,
                      color: accent,
                      size: 30,
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _buildActionGrid() {
    return Container(
      padding: const EdgeInsets.fromLTRB(6, 12, 6, 8),
      decoration: BoxDecoration(
        color: Colors.black.withValues(alpha: 0.3),
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: Colors.white.withValues(alpha: 0.14)),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (var i = 0; i < _launcherRows.length; i++) ...[
            if (i > 0) const SizedBox(height: 10),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: _launcherRows[i].map(_buildAppIcon).toList(growable: false),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildMissionControl() {
    final theme = Theme.of(context);
    final accent = Color(
      ref.watch(sessionProfileProvider).hubAccentTheme.colorValue,
    );
    final missions = ref.watch(missionsCatalogProvider);
    final completedMissions =
        ref.watch(completedMissionIdsProvider).valueOrNull ??
            const <String>{};
    final progressByChapter = <int, ({int done, int total})>{};
    var activeChapter = 5;
    for (var chapter = 1; chapter <= 5; chapter++) {
      final chapterMissions =
          missions.where((mission) => mission.chapter == chapter);
      var total = 0;
      var done = 0;
      for (final mission in chapterMissions) {
        total++;
        if (completedMissions.contains(mission.id)) done++;
      }
      progressByChapter[chapter] = (done: done, total: total);
      if (activeChapter == 5 &&
          total > 0 &&
          done < total &&
          missions.any(
            (mission) =>
                mission.chapter < chapter &&
                !completedMissions.contains(mission.id),
          ) ==
              false) {
        activeChapter = chapter;
      }
    }

    final poiIndex = ref.watch(poiIndexProvider);
    final poiDetails = ref.watch(poiByIdProvider);
    final foundPins = ref.watch(foundPoiIdsProvider);
    final shield = ref.watch(storyShieldProvider);
    PoiIndexEntry? nextTarget;
    for (final poi in poiIndex) {
      if (foundPins.contains(poi.id) ||
          !shield.isVisible(
            storyChapter: poi.storyChapter,
            spoilerTier: poi.spoilerTier,
          )) {
        continue;
      }
      nextTarget = poi;
      break;
    }
    final nextTitle = nextTarget == null
        ? null
        : poiDetails[nextTarget.id]?.title.resolve('de');
    final counters = ref.watch(globalCountersProvider);
    final exchange = ref.watch(exchangeProvider);
    var mover = exchangeStocks.first;
    for (final stock in exchangeStocks.skip(1)) {
      if (exchange.changePercent(stock.symbol).abs() >
          exchange.changePercent(mover.symbol).abs()) {
        mover = stock;
      }
    }
    final moverDelta = exchange.changePercent(mover.symbol);
    final moverLabel =
        '${mover.symbol} · ${moverDelta >= 0 ? '+' : ''}'
        '${moverDelta.toStringAsFixed(2).replaceAll('.', ',')} %';

    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: const Color(0xDD10111B),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: accent.withValues(alpha: 0.62)),
        boxShadow: [
          BoxShadow(color: accent.withValues(alpha: 0.14), blurRadius: 16),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Icon(Icons.radar_rounded, color: accent, size: 19),
              const SizedBox(width: 7),
              Expanded(
                child: Text(
                  'EINSATZLEITUNG · LIVE-STATUS',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: accent,
                    fontSize: 10,
                    fontWeight: FontWeight.w900,
                    letterSpacing: 0.7,
                  ),
                ),
              ),
              Text(
                counters.crewRank.title,
                style: TextStyle(
                  color: accent,
                  fontSize: 11,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 5,
            runSpacing: 5,
            children: [
              for (var chapter = 1; chapter <= 5; chapter++)
                _ChapterProgressBadge(
                  chapter: chapter,
                  completed: progressByChapter[chapter]?.done ?? 0,
                  total: progressByChapter[chapter]?.total ?? 0,
                  active: chapter == activeChapter,
                  accent: accent,
                ),
            ],
          ),
          const SizedBox(height: 8),
          LayoutBuilder(
            builder: (context, constraints) {
              final wide = constraints.maxWidth >= 420;
              final targetContent = Row(
                children: [
                  Icon(
                    nextTarget == null
                        ? Icons.check_circle_outline
                        : Icons.place_outlined,
                    color: accent,
                    size: 17,
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      nextTarget == null
                          ? 'Alle sichtbaren Karten-Ziele erledigt'
                          : 'Nächstes Ziel: ${nextTitle ?? nextTarget.id}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.bodySmall,
                    ),
                  ),
                  if (nextTarget != null)
                    IconButton(
                      tooltip: 'Ziel auf der Karte öffnen',
                      visualDensity: VisualDensity.compact,
                      onPressed: () => ref
                          .read(mapFocusRequestProvider.notifier)
                          .focusPoi(nextTarget!.id),
                      icon: Icon(Icons.near_me_outlined, color: accent, size: 18),
                    ),
                ],
              );
              final moverContent = Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(
                    Icons.candlestick_chart_outlined,
                    color: Color(0xFF63E6BE),
                    size: 16,
                  ),
                  const SizedBox(width: 5),
                  Text(
                    'BAWSAQ $moverLabel',
                    style: const TextStyle(
                      color: Color(0xFF63E6BE),
                      fontSize: 10,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ],
              );
              return wide
                  ? Row(
                      children: [
                        Expanded(child: targetContent),
                        const SizedBox(width: 8),
                        moverContent,
                      ],
                    )
                  : Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        targetContent,
                        const SizedBox(height: 2),
                        Align(
                          alignment: Alignment.centerRight,
                          child: moverContent,
                        ),
                      ],
                    );
            },
          ),
          const SizedBox(height: 6),
          Align(
            alignment: Alignment.centerRight,
            child: ActionChip(
              avatar: const Icon(Icons.play_arrow_rounded, size: 17),
              label: const Text('Schnell fortsetzen'),
              onPressed: widget.onQuickResume,
              visualDensity: VisualDensity.compact,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildOledOverlay(
    Duration duration,
    int chapter,
    Color accent,
  ) {
    final formattedTime = _formatDuration(duration);
    return Positioned.fill(
      child: ColoredBox(
        color: Colors.black,
        child: SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              children: [
                Align(
                  alignment: Alignment.topRight,
                  child: IconButton(
                    tooltip: 'OLED-Tischmodus schließen',
                    onPressed: () => ref
                        .read(sessionProfileProvider.notifier)
                        .setOledHudEnabled(false),
                    icon: const Icon(Icons.close, color: Colors.white70),
                  ),
                ),
                const Spacer(),
                Text(
                  formattedTime,
                  style: TextStyle(
                    color: accent,
                    fontSize: 64,
                    fontWeight: FontWeight.w300,
                    letterSpacing: 5,
                    fontFeatures: [FontFeature.tabularFigures()],
                    shadows: [
                      Shadow(
                        color: accent.withValues(alpha: 0.67),
                        blurRadius: 34,
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
                Text(
                  '${AppConfig.appNameUpper}  ·  STORY-SHIELD K$chapter',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: accent,
                    letterSpacing: 2,
                    fontSize: 12,
                    shadows: [
                      Shadow(
                        color: accent.withValues(alpha: 0.58),
                        blurRadius: 18,
                      ),
                    ],
                  ),
                ),
                const Spacer(),
                Row(
                  children: [
                    Expanded(
                      child: FilledButton.icon(
                        onPressed: () {
                          ref
                              .read(sessionProfileProvider.notifier)
                              .setOledHudEnabled(false);
                          widget.onNavigate(HubAction.map);
                        },
                        icon: const Icon(Icons.map_outlined),
                        label: const Text('Karte'),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: FilledButton.icon(
                        onPressed: () {
                          ref
                              .read(sessionProfileProvider.notifier)
                              .setOledHudEnabled(false);
                          widget.onNavigate(HubAction.codes);
                        },
                        icon: const Icon(Icons.dialpad),
                        label: const Text('Codes'),
                      ),
                    ),
                  ],
                ),
                TextButton.icon(
                  onPressed: () =>
                      ref.read(sessionProfileProvider.notifier).resetSessionTimer(),
                  icon: const Icon(Icons.restart_alt, size: 17),
                  label: const Text('Session zurücksetzen'),
                  style: TextButton.styleFrom(
                    foregroundColor: Colors.white60,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final profile = ref.watch(sessionProfileProvider);
    final accent = Color(profile.hubAccentTheme.colorValue);
    final chapter = ref.watch(
      storyShieldProvider.select((shield) => shield.maxStoryChapter),
    );
    final languageCode = ref.watch(appLocaleProvider).languageCode;
    final storyShield = ref.watch(storyShieldProvider);
    final query = _safeSearchController.text.trim();
    final hasQuickSearch =
        query.isNotEmpty && (query.length >= 2 || RegExp(r'\D').hasMatch(query));
    final unlocks = ref.watch(sessionSpoilerUnlocksProvider);
    final matches = !hasQuickSearch
        ? const <SafeCodeModel>[]
        : ref
            .watch(safeCodesCatalogProvider)
            .where(
              (code) =>
                  code.matchesSearch(query) &&
                  (storyShield.isVisible(
                        storyChapter: code.storyChapter,
                        spoilerTier: code.spoilerTier,
                      ) ||
                      unlocks.contains(code.id)),
            )
            .take(3)
            .toList(growable: false);
    final missions = ref.watch(missionsCatalogProvider);
    final chapterWarnings = missions
        .where(
          (mission) =>
              mission.chapter == chapter &&
              (mission.isPointOfNoReturn ||
                  mission.ponrWarning.isNotEmpty ||
                  mission.financialWarning.isNotEmpty),
        )
        .toList()
      ..sort((a, b) {
        if (a.isPointOfNoReturn != b.isPointOfNoReturn) {
          return a.isPointOfNoReturn ? -1 : 1;
        }
        return a.globalOrder.compareTo(b.globalOrder);
      });

    return Stack(
      fit: StackFit.expand,
      children: [
        Image.asset(
          'assets/images/vice_beach_bg.jpg',
          fit: BoxFit.cover,
          errorBuilder: (context, error, stackTrace) => const ColoredBox(
            color: Color(0xFF160B28),
          ),
        ),
        const DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [
                Color(0xAA10071C),
                Color(0x160A0710),
                Color(0xAA0A0710),
                Color(0xE6080710),
              ],
              stops: [0, 0.34, 0.7, 1],
            ),
          ),
        ),
        SafeArea(
          child: Column(
            children: [
              _buildPhoneBar(),
              _buildStatusBar(chapter),
              _buildSpotlightButton(),
              Expanded(
                child: Align(
                  alignment: Alignment.bottomCenter,
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.fromLTRB(12, 0, 12, 8),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        _buildQuickSafeDial(
                          matches,
                          languageCode,
                          hasQuickSearch,
                        ),
                        const SizedBox(height: 8),
                        _buildPonrBanner(
                          _nextMove(chapterWarnings, chapter, languageCode),
                        ),
                        const SizedBox(height: 4),
                        _buildMiniRadio(),
                        const SizedBox(height: 8),
                        _buildMissionControl(),
                        const SizedBox(height: 8),
                        _buildActionGrid(),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
        if (profile.clipModeEnabled)
          Positioned(
            top: 58,
            right: 12,
            child: IgnorePointer(
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                decoration: BoxDecoration(
                  color: const Color(0xCC160B28),
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(
                    color: accent.withValues(alpha: 0.7),
                  ),
                  boxShadow: <BoxShadow>[
                    BoxShadow(
                      color: accent.withValues(alpha: 0.28),
                      blurRadius: 12,
                      spreadRadius: 1,
                    ),
                  ],
                ),
                child: Text(
                  '${AppConfig.appName} · ${AppConfig.creatorHandle}',
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 10,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 0.4,
                  ),
                ),
              ),
            ),
          ),
        if (profile.oledHudEnabled)
          _buildOledOverlay(
            profile.sessionDuration,
            chapter,
            Color(profile.hubAccentTheme.colorValue),
          ),
      ],
    );
  }
}

class _HomeStoryShieldSheet extends ConsumerStatefulWidget {
  const _HomeStoryShieldSheet();

  @override
  ConsumerState<_HomeStoryShieldSheet> createState() =>
      _HomeStoryShieldSheetState();
}

class _HomeStoryShieldSheetState
    extends ConsumerState<_HomeStoryShieldSheet> {
  @override
  Widget build(BuildContext context) {
    final shield = ref.watch(storyShieldProvider);
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'Story-Shield · Kapitel ${shield.maxStoryChapter}',
              style: Theme.of(context).textTheme.titleLarge,
            ),
            const SizedBox(height: 14),
            SegmentedButton<int>(
              showSelectedIcon: false,
              segments: const [
                ButtonSegment(value: 1, label: Text('K1')),
                ButtonSegment(value: 2, label: Text('K2')),
                ButtonSegment(value: 3, label: Text('K3')),
                ButtonSegment(value: 4, label: Text('K4')),
                ButtonSegment(value: 5, label: Text('K5')),
              ],
              selected: {shield.maxStoryChapter},
              onSelectionChanged: (selection) {
                ref
                    .read(storyShieldProvider.notifier)
                    .setChapter(selection.first);
              },
            ),
            const SizedBox(height: 8),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Mystery-Modus auf der Karte'),
              value: shield.mysteryMode,
              onChanged: (enabled) => ref
                  .read(storyShieldProvider.notifier)
                  .setMysteryMode(enabled),
            ),
          ],
        ),
      ),
    );
  }
}

class _PlayerCockpitSheet extends ConsumerStatefulWidget {
  const _PlayerCockpitSheet();

  @override
  ConsumerState<_PlayerCockpitSheet> createState() =>
      _PlayerCockpitSheetState();
}

class _PlayerCockpitSheetState extends ConsumerState<_PlayerCockpitSheet> {
  late final TextEditingController _nameController;

  @override
  void initState() {
    super.initState();
    _nameController = TextEditingController(
      text: ref.read(sessionProfileProvider).playerName,
    );
  }

  @override
  void dispose() {
    _nameController.dispose();
    super.dispose();
  }

  String _formatDuration(Duration duration) {
    final hours = duration.inHours;
    final minutes = duration.inMinutes.remainder(60);
    final seconds = duration.inSeconds.remainder(60);
    String twoDigits(int value) => value.toString().padLeft(2, '0');
    return hours > 0
        ? '${twoDigits(hours)}:${twoDigits(minutes)}:${twoDigits(seconds)}'
        : '${twoDigits(minutes)}:${twoDigits(seconds)}';
  }

  @override
  Widget build(BuildContext context) {
    final profile = ref.watch(sessionProfileProvider);
    final accent = Color(profile.hubAccentTheme.colorValue);
    final lang = ref.watch(appLocaleProvider).languageCode;
    final isGerman = lang == 'de';
    final pins = ref.watch(poiByIdProvider);

    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              isGerman ? 'Spieler-Cockpit' : 'Player Cockpit',
              style: Theme.of(context).textTheme.titleLarge,
            ),
            const SizedBox(height: 16),
            TextField(
              controller: _nameController,
              maxLength: 24,
              textInputAction: TextInputAction.done,
              decoration: InputDecoration(
                labelText: isGerman ? 'Spielername' : 'Player name',
                suffixIcon: IconButton(
                  tooltip: isGerman ? 'Namen speichern' : 'Save name',
                  icon: const Icon(Icons.check),
                  onPressed: () => ref
                      .read(sessionProfileProvider.notifier)
                      .setPlayerName(_nameController.text),
                ),
              ),
              onSubmitted: (value) => ref
                  .read(sessionProfileProvider.notifier)
                  .setPlayerName(value),
            ),
            const SizedBox(height: 8),
            Text(
              isGerman ? 'Charakter-Fokus' : 'Character focus',
              style: Theme.of(context).textTheme.titleSmall,
            ),
            const SizedBox(height: 8),
            SegmentedButton<CharacterFocus>(
              showSelectedIcon: false,
              segments: [
                ButtonSegment(
                  value: CharacterFocus.lucia,
                  label: Text(isGerman ? 'Lucia' : 'Lucia'),
                ),
                ButtonSegment(
                  value: CharacterFocus.jason,
                  label: Text(isGerman ? 'Jason' : 'Jason'),
                ),
                ButtonSegment(
                  value: CharacterFocus.both,
                  label: Text(isGerman ? 'Beide' : 'Both'),
                ),
              ],
              selected: {profile.characterFocus},
              onSelectionChanged: (selection) => ref
                  .read(sessionProfileProvider.notifier)
                  .setCharacterFocus(selection.first),
            ),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: Text(
                isGerman ? 'Creator-Modus' : 'Creator mode',
              ),
              value: profile.clipModeEnabled,
              onChanged: (enabled) => ref
                  .read(sessionProfileProvider.notifier)
                  .setClipModeEnabled(enabled),
            ),
            const Divider(height: 20),
            Row(
              children: [
                Icon(Icons.timer_outlined, color: accent),
                const SizedBox(width: 8),
                Text(
                  isGerman ? 'Session-Zeit' : 'Session time',
                  style: Theme.of(context).textTheme.titleSmall,
                ),
                const Spacer(),
                Text(
                  _formatDuration(profile.sessionDuration),
                  style: const TextStyle(
                    fontFeatures: [FontFeature.tabularFigures()],
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Text(
              isGerman ? 'Zuletzt abgehakte Pins' : 'Recently checked pins',
              style: Theme.of(context).textTheme.titleSmall,
            ),
            const SizedBox(height: 6),
            if (profile.recentPinIds.isEmpty)
              Text(
                isGerman
                    ? 'Noch keine Pins abgehakt.'
                    : 'No pins checked yet.',
                style: Theme.of(context).textTheme.bodySmall,
              )
            else
              ...profile.recentPinIds.take(5).map((id) {
                final poi = pins[id];
                if (poi == null) return const SizedBox.shrink();
                return ListTile(
                  contentPadding: EdgeInsets.zero,
                  dense: true,
                  leading: Icon(
                    Icons.check_circle_outline,
                    color: accent,
                  ),
                  title: Text(
                    poi.title.resolve(lang),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  subtitle: Text(
                    isGerman
                        ? 'Kapitel ${poi.storyChapter}'
                        : 'Chapter ${poi.storyChapter}',
                  ),
                );
              }),
          ],
        ),
      ),
    );
  }
}

/// iFruit-Kontrollzentrum: schnelle Umschalter für Theme, Clip-Mode, Sound & Haptik.
class _QuickControlSheet extends ConsumerWidget {
  const _QuickControlSheet({required this.onOpenDevice});

  final VoidCallback onOpenDevice;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final profile = ref.watch(sessionProfileProvider);
    final notifier = ref.read(sessionProfileProvider.notifier);
    final accent = Color(profile.hubAccentTheme.colorValue);

    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(Icons.signal_cellular_alt, color: accent),
                const SizedBox(width: 8),
                Text(
                  'VICE-NET 5G · Kontrollzentrum',
                  style: Theme.of(context).textTheme.titleMedium?.copyWith(
                        color: accent,
                        fontWeight: FontWeight.w900,
                      ),
                ),
              ],
            ),
            const SizedBox(height: 14),
            const Text(
              'iFruit-Theme',
              style: TextStyle(fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 6,
              children: [
                for (final theme in HubAccentTheme.values)
                  ChoiceChip(
                    avatar: CircleAvatar(
                      backgroundColor: Color(theme.colorValue),
                      radius: 7,
                    ),
                    label: Text(switch (theme) {
                      HubAccentTheme.viceSunsetPink => 'Sunset',
                      HubAccentTheme.midnightCyan => 'Cyan',
                      HubAccentTheme.classicIfruitLime => 'Lime',
                    }),
                    selected: profile.hubAccentTheme == theme,
                    onSelected: (_) {
                      HapticFeedback.selectionClick();
                      notifier.setHubAccentTheme(theme);
                    },
                  ),
              ],
            ),
            const SizedBox(height: 6),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              secondary: const Icon(Icons.videocam_outlined),
              title: const Text('Clip-Mode'),
              value: profile.clipModeEnabled,
              onChanged: (value) => notifier.setClipModeEnabled(value),
            ),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              secondary: const Icon(Icons.volume_up_outlined),
              title: const Text('iFruit-Sound'),
              value: profile.soundEnabled,
              onChanged: (value) => notifier.setSoundEnabled(value),
            ),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              secondary: const Icon(Icons.vibration),
              title: const Text('iFruit-Haptik'),
              value: profile.hapticsEnabled,
              onChanged: (value) => notifier.setHapticsEnabled(value),
            ),
            const SizedBox(height: 6),
            FilledButton.icon(
              style: FilledButton.styleFrom(
                backgroundColor: accent,
                foregroundColor: Colors.black,
              ),
              onPressed: onOpenDevice,
              icon: const Icon(Icons.settings_outlined),
              label: const Text('Gerät & Backup'),
            ),
          ],
        ),
      ),
    );
  }
}
