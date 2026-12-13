import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../app.dart';
import '../config/app_config.dart';
import '../models/poi_model.dart';
import '../providers/database_providers.dart';
import '../providers/map_filter_provider.dart';
import '../providers/overall_progress_provider.dart';
import '../providers/session_profile_provider.dart';
import '../providers/vice_customs_provider.dart';

class ViceIdCard extends ConsumerWidget {
  const ViceIdCard({super.key});

  static Future<void> show(BuildContext context) {
    return showModalBottomSheet<void>(
      context: context,
      backgroundColor: PalmGridTheme.surfaceBg,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (_) => const ViceIdCard(),
    );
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
  Widget build(BuildContext context, WidgetRef ref) {
    final profile = ref.watch(sessionProfileProvider);
    final customs = ref.watch(viceCustomsProvider);
    final progress = ref.watch(overallProgressProvider);
    final pois = ref.watch(poiIndexProvider);
    final databaseFound =
        ref.watch(completedPoiIdsProvider).valueOrNull ?? const <String>{};
    final foundIds = <String>{...databaseFound, ...profile.checkedCardPins};
    final validPoiIds = <String>{for (final poi in pois) poi.id};
    foundIds.retainAll(validPoiIds);
    final safeIds = <String>{
      for (final poi in pois)
        if (poi.category == PoiCategory.safe) poi.id,
    };
    final foundSafes = foundIds.intersection(safeIds).length;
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
        ? 'ViceBerry VI Crew-Pass | ${profile.playerName.isEmpty ? AppConfig.appName : profile.playerName} ${AppConfig.creatorHandle} | Fokus: $characterFocus | Kennzeichen: $plate | Fortschritt: ${progress.percentage}% | Pins: ${foundIds.length}/${pois.length} | Safes: $foundSafes/${safeIds.length} | Session: ${_formatDuration(profile.sessionDuration)}'
        : 'ViceBerry VI Crew Pass | ${profile.playerName.isEmpty ? AppConfig.appName : profile.playerName} ${AppConfig.creatorHandle} | Focus: $characterFocus | Plate: $plate | Progress: ${progress.percentage}% | Pins: ${foundIds.length}/${pois.length} | Safes: $foundSafes/${safeIds.length} | Session: ${_formatDuration(profile.sessionDuration)}';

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
                          'V4',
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
                      value: '$foundSafes / ${safeIds.length}',
                      accent: accent,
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
  });

  final IconData icon;
  final String label;
  final String value;
  final Color accent;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 100,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: PalmGridTheme.surfaceElevated,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: PalmGridTheme.borderSubtle),
      ),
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
    );
  }
}
