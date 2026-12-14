import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../app.dart';
import '../config/app_config.dart';
import '../providers/database_providers.dart';
import '../providers/global_counters_provider.dart';
import '../providers/ingame_apps_provider.dart';
import '../providers/map_filter_provider.dart';
import '../providers/overall_progress_provider.dart';
import '../providers/session_profile_provider.dart';
import '../providers/story_shield_provider.dart';
import '../providers/vice_cash_provider.dart';
import '../providers/vice_customs_provider.dart';
import '../services/progress_sync_service.dart';
import '../services/sync_codec.dart';
import 'crew_qr.dart';
import 'daily_contracts_card.dart';

class ViceIdCard extends ConsumerWidget {
  const ViceIdCard({
    this.onTapGarage,
    this.onTapArsenal,
    this.onTapMap,
    this.onTapCodex,
    super.key,
  });

  final VoidCallback? onTapGarage;
  final VoidCallback? onTapArsenal;
  final VoidCallback? onTapMap;
  final VoidCallback? onTapCodex;

  static Future<void> show(
    BuildContext context, {
    VoidCallback? onTapGarage,
    VoidCallback? onTapArsenal,
    VoidCallback? onTapMap,
    VoidCallback? onTapCodex,
  }) {
    return showModalBottomSheet<void>(
      context: context,
      backgroundColor: PalmGridTheme.surfaceBg,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (_) => ViceIdCard(
        onTapGarage: onTapGarage,
        onTapArsenal: onTapArsenal,
        onTapMap: onTapMap,
        onTapCodex: onTapCodex,
      ),
    );
  }

  VoidCallback? _closeAnd(BuildContext context, VoidCallback? action) {
    if (action == null) return null;
    return () {
      Navigator.of(context).pop();
      action();
    };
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

  Future<void> _showProgressSyncDialog(
    BuildContext context,
    WidgetRef ref, {
    required bool isGerman,
    required String code,
  }) async {
    final controller = TextEditingController();
    final importedCode = await showDialog<String>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(
          isGerman ? 'Fortschritts-Code Sync' : 'Progress code sync',
        ),
        content: SizedBox(
          width: 440,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  isGerman
                      ? 'Kopiere den Code auf dem alten Gerät und füge ihn hier auf dem neuen Gerät ein.'
                      : 'Copy the code on your old device and paste it here on your new device.',
                  style: Theme.of(dialogContext).textTheme.bodySmall,
                ),
                const SizedBox(height: 12),
                SelectableText(
                  code,
                  maxLines: 4,
                  style: const TextStyle(
                    fontSize: 10,
                    color: PalmGridTheme.textSecondary,
                  ),
                ),
                const SizedBox(height: 8),
                OutlinedButton.icon(
                  onPressed: () async {
                    await Clipboard.setData(ClipboardData(text: code));
                    if (!dialogContext.mounted) return;
                    HapticFeedback.lightImpact();
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        content: Text(
                          isGerman
                              ? 'Fortschritts-Code kopiert.'
                              : 'Progress code copied.',
                        ),
                      ),
                    );
                  },
                  icon: const Icon(Icons.copy, size: 18),
                  label: Text(isGerman ? 'Code kopieren' : 'Copy code'),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: controller,
                  minLines: 2,
                  maxLines: 4,
                  maxLength: ProgressSyncPayload.maxCodeLength,
                  decoration: InputDecoration(
                    labelText: isGerman
                        ? 'Fortschritts-Code einfügen'
                        : 'Paste progress code',
                    alignLabelWithHint: true,
                  ),
                ),
              ],
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(),
            child: Text(isGerman ? 'Schließen' : 'Close'),
          ),
          FilledButton.icon(
            onPressed: () => Navigator.of(dialogContext).pop(controller.text),
            icon: const Icon(Icons.download),
            label: Text(isGerman ? 'Importieren' : 'Import'),
          ),
        ],
      ),
    );
    controller.dispose();

    if (importedCode == null ||
        importedCode.trim().isEmpty ||
        !context.mounted) {
      return;
    }

    try {
      final payload = ProgressSyncPayload.decode(importedCode);
      final knownPoiIds = <String>{
        for (final poi in ref.read(poiIndexProvider)) poi.id,
      };
      final importedPoiIds = payload.completedPoiIds
          .where(knownPoiIds.contains)
          .toSet();
      await ref
          .read(userProgressDbProvider)
          .mergeCompletedPoiIds(importedPoiIds);
      await ref
          .read(sessionProfileProvider.notifier)
          .mergeCheckedPins(importedPoiIds);

      final settings = payload.settings;
      final profileNotifier = ref.read(sessionProfileProvider.notifier);
      await profileNotifier.setPlayerName(settings['playerName'] as String);
      await profileNotifier.setCharacterFocus(
        CharacterFocus.values.byName(settings['characterFocus'] as String),
      );
      await profileNotifier.setHubAccentTheme(
        HubAccentTheme.values.byName(settings['hubAccentTheme'] as String),
      );
      await profileNotifier.setClipModeEnabled(
        settings['clipModeEnabled'] as bool,
      );
      await profileNotifier.setHapticsEnabled(
        settings['hapticsEnabled'] as bool,
      );
      await profileNotifier.setSoundEnabled(settings['soundEnabled'] as bool);
      await profileNotifier.setFieldNotes(settings['fieldNotes'] as String);

      final storyNotifier = ref.read(storyShieldProvider.notifier);
      await storyNotifier.setChapter(settings['maxStoryChapter'] as int);
      await storyNotifier
          .setMaxSpoilerTier(settings['maxSpoilerTier'] as int);
      await storyNotifier
          .setMysteryMode(settings['storyMysteryMode'] as bool);

      final mapFilterNotifier = ref.read(mapFilterProvider.notifier);
      await mapFilterNotifier
          .setCategoryMask(settings['activeCategoryMask'] as int);
      await mapFilterNotifier
          .setHideCompleted(settings['mapHideCompleted'] as bool);
      await ref.read(appLocaleProvider.notifier).setLanguageCode(
            settings['languageCode'] as String,
          );

      final customsNotifier = ref.read(viceCustomsProvider.notifier);
      await customsNotifier.setPlateText(settings['plateText'] as String);
      await customsNotifier.setPlateDesign(
        PlateDesign.values.byName(settings['plateDesign'] as String),
      );
      final targetPresets = (settings['savedTuningPresets'] as List<dynamic>)
          .map((name) => TuningPreset.values.byName(name as String))
          .toSet();
      final currentPresets = ref.read(viceCustomsProvider).savedPresets;
      for (final preset in currentPresets.difference(targetPresets)) {
        await customsNotifier.savePreset(preset, false);
      }
      for (final preset in targetPresets.difference(currentPresets)) {
        await customsNotifier.savePreset(preset, true);
      }
      final activePresetName = settings['activeTuningPreset'] as String?;
      await customsNotifier.setActivePreset(
        activePresetName == null
            ? null
            : TuningPreset.values.byName(activePresetName),
      );

      if (!context.mounted) return;
      HapticFeedback.lightImpact();
      final ignoredCount =
          payload.completedPoiIds.length - importedPoiIds.length;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            isGerman
                ? 'Sync abgeschlossen: ${importedPoiIds.length} Pins übernommen${ignoredCount > 0 ? ' · $ignoredCount unbekannte Pins übersprungen' : ''}.'
                : 'Sync complete: ${importedPoiIds.length} pins merged${ignoredCount > 0 ? ' · skipped $ignoredCount unknown pins' : ''}.',
          ),
        ),
      );
    } on FormatException catch (error) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            isGerman
                ? 'Fortschritts-Code ungültig: ${error.message}'
                : 'Invalid progress code: ${error.message}',
          ),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final profile = ref.watch(sessionProfileProvider);
    final customs = ref.watch(viceCustomsProvider);
    final vault = ref.watch(vaultStatsProvider);
    final counters = ref.watch(globalCountersProvider);
    final safeCodesTotal = counters.codesTotal;
    final stalkedCount = ref.watch(lifeInvaderProvider).stalkedIds.length;
    final progress = ref.watch(overallProgressProvider);
    final mapFilters = ref.watch(mapFilterProvider);
    final storyShield = ref.watch(storyShieldProvider);
    final languageCode = ref.watch(appLocaleProvider).languageCode;
    final pois = ref.watch(poiIndexProvider);
    final foundIds = ref.watch(foundPoiIdsProvider);
    final foundSafes = counters.codesFound;
    final completedPoiIds = <String>{...foundIds};
    final syncCode = ProgressSyncPayload.encode(
      completedPoiIds: completedPoiIds,
      settings: <String, Object?>{
        'playerName': profile.playerName,
        'fieldNotes': profile.fieldNotes,
        'characterFocus': profile.characterFocus.name,
        'hubAccentTheme': profile.hubAccentTheme.name,
        'clipModeEnabled': profile.clipModeEnabled,
        'hapticsEnabled': profile.hapticsEnabled,
        'soundEnabled': profile.soundEnabled,
        'maxStoryChapter': storyShield.maxStoryChapter,
        'maxSpoilerTier': storyShield.maxSpoilerTier,
        'storyMysteryMode': storyShield.mysteryMode,
        'activeCategoryMask': mapFilters.activeCategoryMask,
        'mapHideCompleted': mapFilters.hideCompleted,
        'languageCode': languageCode,
        'plateText': customs.plateText,
        'plateDesign': customs.plateDesign.name,
        'savedTuningPresets': customs.savedPresets
            .map((preset) => preset.name)
            .toList()
          ..sort(),
        'activeTuningPreset': customs.activePreset?.name,
      },
    );
    final accent = Color(profile.hubAccentTheme.colorValue);
    final isGerman = Localizations.localeOf(context).languageCode == 'de';
    final characterFocus = switch (profile.characterFocus) {
      CharacterFocus.lucia => 'Lucia',
      CharacterFocus.jason => 'Jason',
      CharacterFocus.both => 'Lucia & Jason',
    };
    final plate = customs.plateText.trim().isEmpty
        ? (isGerman ? 'Nicht gesetzt' : 'Not set')
        : customs.plateText.trim();
    final crewStatus = isGerman
        ? 'ViceBerry VI Crew-Pass | ${profile.playerName.isEmpty ? AppConfig.appName : profile.playerName} ${AppConfig.creatorHandle} | Fokus: $characterFocus | Kennzeichen: $plate | Fortschritt: ${progress.percentage}% | Pins: ${foundIds.length}/${pois.length} | Safes: $foundSafes/$safeCodesTotal | Session: ${_formatDuration(profile.sessionDuration)} | Neon Vault: ${vault.rankTitle} | LifeInvader: $stalkedCount'
        : 'ViceBerry VI Crew Pass | ${profile.playerName.isEmpty ? AppConfig.appName : profile.playerName} ${AppConfig.creatorHandle} | Focus: $characterFocus | Plate: $plate | Progress: ${progress.percentage}% | Pins: ${foundIds.length}/${pois.length} | Safes: $foundSafes/$safeCodesTotal | Session: ${_formatDuration(profile.sessionDuration)} | Neon Vault: ${vault.rankTitle} | LifeInvader: $stalkedCount';

    return SafeArea(
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.sizeOf(context).height * 0.9,
        ),
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(18, 18, 18, 24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Container(
                padding: const EdgeInsets.all(18),
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [
                      accent.withValues(alpha: 0.24),
                      PalmGridTheme.surfaceElevated,
                      PalmGridTheme.surfaceBg,
                    ],
                  ),
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(color: accent.withValues(alpha: 0.65)),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Icon(Icons.badge_outlined, color: accent, size: 26),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            isGerman
                                ? 'VICE-ID · CREW-PASS'
                                : 'VICE ID · CREW PASS',
                            style: TextStyle(
                              color: accent,
                              fontWeight: FontWeight.w900,
                              letterSpacing: 1.2,
                            ),
                          ),
                        ),
                        Text(
                          'v${AppConfig.appVersion}',
                          style: TextStyle(
                            color: accent,
                            fontWeight: FontWeight.w900,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 18),
                    Text(
                      profile.playerName.isEmpty
                          ? AppConfig.appName
                          : profile.playerName,
                      style: Theme.of(context).textTheme.headlineSmall,
                    ),
                    Text(
                      AppConfig.creatorHandle,
                      style: TextStyle(
                        color: accent,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 10),
                    _CrewRankBadge(
                      rank: counters.crewRank,
                      score: counters.crewScore,
                      accent: accent,
                      isGerman: isGerman,
                    ),
                    const Divider(height: 26),
                    _IdCardDetail(
                      icon: Icons.person_pin_circle_outlined,
                      label: isGerman ? 'Charakter-Fokus' : 'Character focus',
                      value: characterFocus,
                    ),
                    _IdCardDetail(
                      icon: Icons.directions_car_outlined,
                      label:
                          isGerman ? 'Aktives Kennzeichen' : 'Active plate',
                      value: plate,
                    ),
                    _IdCardDetail(
                      icon: Icons.attach_money,
                      label: 'Vice-Cash',
                      value: formatViceCash(counters.balance),
                    ),
                    _IdCardDetail(
                      icon: Icons.lock_open_outlined,
                      label: 'Neon Vault',
                      value: vault.rankTitle,
                    ),
                    _IdCardDetail(
                      icon: Icons.visibility_outlined,
                      label: isGerman
                          ? 'LifeInvader gestalkt'
                          : 'LifeInvader stalked',
                      value: '$stalkedCount',
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 14),
              Row(
                children: [
                  Expanded(
                    child: _IdCardStat(
                      icon: Icons.pie_chart_outline,
                      label: isGerman ? 'Gesamtfortschritt' : 'Total progress',
                      value: '${progress.percentage}%',
                      accent: accent,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: _IdCardStat(
                      icon: Icons.push_pin_outlined,
                      label: isGerman ? 'Pins gefunden' : 'Pins found',
                      value: '${foundIds.length} / ${pois.length}',
                      accent: accent,
                      onTap: _closeAnd(context, onTapMap),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: _IdCardStat(
                      icon: Icons.lock_open_outlined,
                      label: isGerman ? 'Safes geknackt' : 'Safes cracked',
                      value: '$foundSafes / $safeCodesTotal',
                      accent: accent,
                      onTap: _closeAnd(context, onTapCodex),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: _IdCardStat(
                      icon: Icons.timer_outlined,
                      label: isGerman ? 'Session-Zeit' : 'Session time',
                      value: _formatDuration(profile.sessionDuration),
                      accent: accent,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: _IdCardStat(
                      icon: Icons.garage_outlined,
                      label: 'Fahrzeuge',
                      value: 'Garage: ${counters.garageOwned}/${counters.garageTotal}',
                      accent: accent,
                      onTap: _closeAnd(context, onTapGarage),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: _IdCardStat(
                      icon: Icons.gps_fixed,
                      label: 'Waffen',
                      value: 'Arsenal: ${counters.arsenalOwned}/${counters.arsenalTotal}',
                      accent: accent,
                      onTap: _closeAnd(context, onTapArsenal),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: PalmGridTheme.surfaceElevated,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: PalmGridTheme.borderSubtle),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Center(
                      child: Container(
                        width: 160,
                        height: 160,
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: const RepaintBoundary(
                          child: SizedBox(
                            width: 160,
                            height: 160,
                            child: CrewQrWidget(data: kViceBerryWebUrl, size: 160),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 10),
                    Text(
                      'Vice-ID QR-Code',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        color: accent,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                    Text(
                      '${progress.percentage} % · Kamera-scannbarer Web-Link',
                      textAlign: TextAlign.center,
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        Expanded(
                          child: FilledButton.icon(
                            style: FilledButton.styleFrom(
                              backgroundColor: accent,
                              foregroundColor: Colors.black,
                            ),
                            onPressed: () async {
                              final messenger = ScaffoldMessenger.of(context);
                              await Clipboard.setData(
                                const ClipboardData(text: kViceBerryWebUrl),
                              );
                              if (!context.mounted) return;
                              HapticFeedback.lightImpact();
                              messenger.showSnackBar(
                                SnackBar(
                                  content: Text(
                                    isGerman
                                        ? 'Crew-Link kopiert.'
                                        : 'Crew link copied.',
                                  ),
                                ),
                              );
                            },
                            icon: const Icon(Icons.link, size: 18),
                            label: Text(
                              isGerman ? 'Crew-Link kopieren' : 'Copy crew link',
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        IconButton.outlined(
                          tooltip: 'QR vergrößern',
                          onPressed: () => showCrewQrDialog(
                            context,
                            data: SyncCodec.crewQrData(
                              kViceBerryWebUrl,
                              name: profile.playerName,
                              percentage: progress.percentage,
                            ),
                            playerName: profile.playerName.isEmpty
                                ? AppConfig.appName
                                : profile.playerName,
                            percentage: progress.percentage,
                            accent: accent,
                          ),
                          icon: const Icon(Icons.qr_code_2),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    OutlinedButton.icon(
                      onPressed: () => _showProgressSyncDialog(
                        context,
                        ref,
                        isGerman: isGerman,
                        code: syncCode,
                      ),
                      icon: const Icon(Icons.sync_alt, size: 18),
                      label: FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(
                          isGerman
                              ? 'Crew-Sync-Code (Export/Import)'
                              : 'Crew sync code (export/import)',
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 10),
              const DailyContractsCard(collapsible: true),
              const SizedBox(height: 16),
              FilledButton.icon(
                style: FilledButton.styleFrom(
                  backgroundColor: accent,
                  foregroundColor: Colors.black,
                ),
                onPressed: () async {
                  final messenger = ScaffoldMessenger.of(context);
                  await Clipboard.setData(ClipboardData(text: crewStatus));
                  if (!context.mounted) return;
                  HapticFeedback.lightImpact();
                  messenger.showSnackBar(
                    SnackBar(
                      content: Text(
                        isGerman
                            ? 'Crew-Status kopiert – ab zu WhatsApp oder Discord!'
                            : 'Crew status copied – share it on WhatsApp or Discord!',
                      ),
                    ),
                  );
                },
                icon: const Icon(Icons.copy),
                label: Text(
                  isGerman ? 'Crew-Status kopieren' : 'Copy crew status',
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _CrewRankBadge extends StatelessWidget {
  const _CrewRankBadge({
    required this.rank,
    required this.score,
    required this.accent,
    required this.isGerman,
  });

  final CrewRank rank;
  final int score;
  final Color accent;
  final bool isGerman;

  @override
  Widget build(BuildContext context) {
    final next = rank.next;
    final span = next == null ? 1 : next.minScore - rank.minScore;
    final progress =
        next == null ? 1.0 : ((score - rank.minScore) / span).clamp(0.0, 1.0);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
          decoration: BoxDecoration(
            color: accent.withValues(alpha: 0.18),
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: accent),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.military_tech, size: 18, color: accent),
              const SizedBox(width: 6),
              Flexible(
                child: Text(
                  rank.title.toUpperCase(),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: accent,
                    fontWeight: FontWeight.w900,
                    letterSpacing: 1,
                    fontSize: 12,
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 6),
        ClipRRect(
          borderRadius: BorderRadius.circular(4),
          child: LinearProgressIndicator(
            value: progress,
            minHeight: 5,
            color: accent,
            backgroundColor: Colors.white12,
          ),
        ),
        const SizedBox(height: 3),
        Text(
          next == null
              ? (isGerman ? 'Höchster Crew-Rang erreicht' : 'Top crew rank reached')
              : (isGerman
                  ? 'Nächster Rang: ${next.title} ab ${next.minScore} Crew-Punkten ($score)'
                  : 'Next rank: ${next.title} at ${next.minScore} crew points ($score)'),
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          style: Theme.of(context).textTheme.bodySmall,
        ),
      ],
    );
  }
}

class _IdCardDetail extends StatelessWidget {
  const _IdCardDetail({
    required this.icon,
    required this.label,
    required this.value,
  });

  final IconData icon;
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: Row(
        children: [
          Icon(icon, size: 18, color: PalmGridTheme.textSecondary),
          const SizedBox(width: 10),
          Text('$label: ', style: Theme.of(context).textTheme.bodySmall),
          Expanded(
            child: Text(
              value,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: Theme.of(context).textTheme.bodyMedium,
            ),
          ),
        ],
      ),
    );
  }
}

class _IdCardStat extends StatelessWidget {
  const _IdCardStat({
    required this.icon,
    required this.label,
    required this.value,
    required this.accent,
    this.onTap,
  });

  final VoidCallback? onTap;
  final IconData icon;
  final String label;
  final String value;
  final Color accent;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: PalmGridTheme.surfaceElevated,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: const BorderSide(color: PalmGridTheme.borderSubtle),
      ),
      child: InkWell(
        onTap: onTap == null
            ? null
            : () {
                HapticFeedback.selectionClick();
                onTap!();
              },
        borderRadius: BorderRadius.circular(12),
        child: Container(
      height: 100,
      padding: const EdgeInsets.all(12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 19, color: accent),
          const Spacer(),
          Text(
            value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(fontWeight: FontWeight.w800),
          ),
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: Theme.of(context).textTheme.bodySmall,
          ),
        ],
      ),
        ),
      ),
    );
  }
}
