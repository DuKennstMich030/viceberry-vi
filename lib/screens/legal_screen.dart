import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../config/app_config.dart';
import '../providers/app_locale_provider.dart';
import '../providers/custom_map_pins_provider.dart';
import '../providers/database_providers.dart';
import '../providers/exchange_provider.dart';
import '../providers/heist_events_provider.dart';
import '../providers/ingame_apps_provider.dart';
import '../providers/map_filter_provider.dart';
import '../providers/route_stops_provider.dart';
import '../providers/safehouse_income_provider.dart';
import '../providers/session_profile_provider.dart';
import '../providers/story_shield_provider.dart';
import '../providers/vice_cash_provider.dart';
import '../providers/vice_customs_provider.dart';
import '../providers/vice_empire_provider.dart';
import '../services/backup_service.dart';
import '../theme/tactical_theme.dart';

class LegalScreen extends ConsumerStatefulWidget {
  const LegalScreen({super.key});

  @override
  ConsumerState<LegalScreen> createState() => _LegalScreenState();
}

class _LegalScreenState extends ConsumerState<LegalScreen> {
  late final TextEditingController _backupController;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _backupController = TextEditingController();
  }

  @override
  void dispose() {
    _backupController.dispose();
    super.dispose();
  }

  Future<void> _exportBackup() async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      final raw = await BackupService(
        ref.read(sharedPreferencesProvider),
      ).exportProgressJson();
      await Clipboard.setData(ClipboardData(text: raw));
      if (!mounted) return;
      _backupController.text = raw;
      _message('Fortschritt gesichert und in die Zwischenablage kopiert.');
    } catch (error) {
      if (mounted) _message('Backup konnte nicht erstellt werden: $error');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _importBackup() async {
    if (_busy) return;
    final raw = _backupController.text.trim();
    if (raw.isEmpty) {
      _message('Füge zuerst ein Backup in das Textfeld ein.');
      return;
    }
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Fortschritt überschreiben?'),
        content: const Text(
          'Das Backup ersetzt alle lokal gespeicherten Einstellungen und '
          'Preferences. Erstelle vorher eine Sicherung, wenn du den aktuellen '
          'Stand behalten möchtest.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Abbrechen'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Backup einspielen'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;

    setState(() => _busy = true);
    try {
      await BackupService(
        ref.read(sharedPreferencesProvider),
      ).importProgressJson(raw);
      _refreshPreferenceProviders();
      if (mounted) _message('Backup wurde erfolgreich eingespielt.');
    } catch (error) {
      if (mounted) _message('Backup konnte nicht eingespielt werden: $error');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _message(String text) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(text)));
  }

  void _refreshPreferenceProviders() {
    ref
      ..invalidate(appLocaleProvider)
      ..invalidate(customMapPinsProvider)
      ..invalidate(exchangeProvider)
      ..invalidate(heistEventProvider)
      ..invalidate(completedHeistsProvider)
      ..invalidate(lifeInvaderProvider)
      ..invalidate(vaultStatsProvider)
      ..invalidate(mapFilterProvider)
      ..invalidate(routeStopsProvider)
      ..invalidate(safehouseIncomeProvider)
      ..invalidate(sessionProfileProvider)
      ..invalidate(sessionSpoilerUnlocksProvider)
      ..invalidate(storyShieldProvider)
      ..invalidate(viceCashProvider)
      ..invalidate(dailyContractsProvider)
      ..invalidate(viceCustomsProvider)
      ..invalidate(customsVehicleProvider)
      ..invalidate(viceEmpireProvider)
      ..invalidate(importedCatalogBundleProvider);
  }

  Widget _section(String title, Widget child) => Container(
        margin: const EdgeInsets.only(bottom: 12),
        padding: const EdgeInsets.all(14),
        decoration: TacticalTheme.cardDecoration(),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(title, style: Theme.of(context).textTheme.titleMedium),
            const SizedBox(height: 10),
            child,
          ],
        ),
      );

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Rechtliches & Backup')),
      body: ListView(
        padding: const EdgeInsets.all(12),
        children: [
          if (AppConfig.hasLegalPlaceholders)
            Container(
              padding: const EdgeInsets.all(14),
              margin: const EdgeInsets.only(bottom: 12),
              decoration: BoxDecoration(
                color: TacticalTheme.warmCoral.withValues(alpha: 0.13),
                border: Border.all(color: TacticalTheme.warmCoral, width: 1.5),
                borderRadius: BorderRadius.circular(12),
              ),
              child: const Text(
                'Impressumsangaben sind noch Platzhalter. Vor einer '
                'Veröffentlichung müssen die Pflichtangaben ergänzt werden.',
                style: TextStyle(
                  color: TacticalTheme.warmCoral,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          Text(
            '${AppConfig.appName} · entwickelt von DuKennstMich030',
            style: Theme.of(context).textTheme.titleLarge,
          ),
          const SizedBox(height: 4),
          const Text(AppConfig.appSubtitle),
          const SizedBox(height: 14),
          _section(
            'Nicht-Affiliation und Markenhinweis',
            Text(
              'Deutsch\n'
              '${AppConfig.appName} ist ein unabhängiges, inoffizielles Fanprojekt und steht '
              'in keiner Verbindung zu Take-Two Interactive Software, Inc. '
              'oder deren Tochtergesellschaften. Es wird weder unterstützt, '
              'gesponsert noch genehmigt. „Grand Theft Auto“, „Grand Theft '
              'Auto VI“, „GTA“, „GTA VI“, „Vice City“, „Vice City Leonida“ '
              'und „Leonida“ sind Marken von Take-Two Interactive Software, '
              'Inc. Die Nennung erfolgt ausschließlich zur beschreibenden '
              'Identifikation gemäß § 23 Abs. 1 Nr. 3 MarkenG und Art. 14 '
              'Abs. 1 lit. c UMV. Diese App enthält kein Spiel.\n\n'
              'English\n'
              '${AppConfig.appName} is an independent, unofficial fan project and is not '
              'affiliated with, endorsed, sponsored, or approved by Take-Two '
              'Interactive Software, Inc. or its subsidiaries. “Grand Theft '
              'Auto,” “Grand Theft Auto VI,” “GTA,” “GTA VI,” “Vice City,” '
              '“Vice City Leonida,” and “Leonida” are trademarks of Take-Two '
              'Interactive Software, Inc. References are solely descriptive '
              'and nominative under § 23(1)(3) MarkenG / Art. 14(1)(c) EUTMR. '
              'This app does not contain a game.',
            ),
          ),
          _section(
            'Impressum · § 5 DDG und § 18 Abs. 2 MStV',
            Text(
              'Betreiber: ${AppConfig.operatorName}\n'
              'Anschrift: ${AppConfig.operatorAddress}\n'
              'E-Mail: ${AppConfig.operatorEmail}\n'
              'Telefon: ${AppConfig.operatorPhone}\n\n'
              'Inhaltlich verantwortlich nach § 18 Abs. 2 MStV:\n'
              '${AppConfig.responsibleMStV}',
            ),
          ),
          _section(
            'Datenschutz und Lizenzen',
            const Text(
              'Die App speichert Daten ausschließlich lokal auf deinem Gerät. '
              'Keine Tracker, keine Telemetrie und keine Übertragung an einen '
              'Server. Offline nutzbar.\n\n'
              'Schriftarten: Inter und Anton, SIL Open Font License (OFL). '
              'Community-Daten sind in den jeweiligen Bereichen zugeordnet; '
              'Flutter und Drift verwenden ihre jeweiligen Open-Source-Lizenzen.',
            ),
          ),
          _section(
            'Offline-Backup',
            Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Text(
                  'Bei Safari auf dem iPhone kann inaktive Web-App-Datenhaltung '
                  'nach etwa sieben Tagen entfernt werden. Sichere dein Backup '
                  'regelmäßig außerhalb der App.',
                ),
                const SizedBox(height: 10),
                OutlinedButton.icon(
                  onPressed: _busy ? null : _exportBackup,
                  icon: const Icon(Icons.copy_all_outlined),
                  label: Text(
                    _busy
                        ? 'Backup wird verarbeitet …'
                        : 'Fortschritt sichern (JSON kopieren)',
                  ),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: _backupController,
                  minLines: 3,
                  maxLines: 8,
                  keyboardType: TextInputType.multiline,
                  decoration: const InputDecoration(
                    hintText: 'Backup-JSON hier einfügen',
                    alignLabelWithHint: true,
                  ),
                ),
                const SizedBox(height: 8),
                FilledButton.icon(
                  onPressed: _busy ? null : _importBackup,
                  icon: const Icon(Icons.restore),
                  label: const Text('Backup einspielen (JSON einfügen)'),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
