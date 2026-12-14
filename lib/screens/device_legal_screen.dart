import 'dart:convert';
import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

import '../app.dart';
import '../config/app_config.dart';
import '../providers/database_providers.dart';
import '../providers/session_profile_provider.dart';
import '../providers/story_shield_provider.dart';
import '../services/json_catalog_service.dart';
import '../services/update_checker.dart';
import '../utils/backup_download_stub.dart'
    if (dart.library.html) '../utils/backup_download_web.dart'
    as backup_download;

/// Tab 5: Geräte-Einstellungen (DE/EN-Sprache, Story-Shield-Reset,
/// Offline-Fortschritts-Backups (SQLite nativ, JSON im Web) sowie 100 % offline
/// lesbares Impressum (§ 5 DDG / § 18 Abs. 2 MStV), Pflicht-Disclaimer & Credits.
class DeviceLegalScreen extends ConsumerStatefulWidget {
  const DeviceLegalScreen({super.key});

  @override
  ConsumerState<DeviceLegalScreen> createState() => _DeviceLegalScreenState();
}

class _DeviceLegalScreenState extends ConsumerState<DeviceLegalScreen> {
  bool _isExportingBackup = false;
  bool _isImportingBackup = false;
  bool _isImportingJsonPackage = false;
  bool _isCheckingUpdate = false;
  late final TextEditingController _fieldNotesController;

  static const List<int> _sqliteHeader = <int>[
    0x53,
    0x51,
    0x4c,
    0x69,
    0x74,
    0x65,
    0x20,
    0x66,
    0x6f,
    0x72,
    0x6d,
    0x61,
    0x74,
    0x20,
    0x33,
    0x00,
  ];

  @override
  void initState() {
    super.initState();
    _fieldNotesController = TextEditingController(
      text: ref.read(sessionProfileProvider).fieldNotes,
    );
  }

  @override
  void dispose() {
    _fieldNotesController.dispose();
    super.dispose();
  }

  Future<void> _exportSqliteBackup(bool isGerman) async {
    if (_isExportingBackup ||
        _isImportingBackup ||
        _isImportingJsonPackage) {
      return;
    }
    setState(() => _isExportingBackup = true);

    try {
      HapticFeedback.mediumImpact();
      if (kIsWeb) {
        final backup = await ref
            .read(userProgressDbProvider)
            .exportProgressBackupJson();
        final backupName =
            '${AppConfig.backupFilePrefix}_${DateTime.now().toUtc().millisecondsSinceEpoch}.json';
        backup_download.downloadBytes(
          utf8.encode(backup),
          backupName,
          'application/json',
        );
        return;
      }

      final tempDir = await getTemporaryDirectory();
      final stamp = DateTime.now()
          .toUtc()
          .toIso8601String()
          .replaceAll(':', '-')
          .split('.')
          .first;
      final backupPath = p.join(
        tempDir.path,
        '${AppConfig.backupFilePrefix}_$stamp.sqlite',
      );

      final exportedFile =
          await ref.read(userProgressDbProvider).exportBackupToFile(backupPath);

      await Share.shareXFiles(
        <XFile>[XFile(exportedFile.path)],
        subject: isGerman
            ? '${AppConfig.appName} Offline-Fortschritt-Backup'
            : '${AppConfig.appName} Offline Progress Backup',
      );
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            behavior: SnackBarBehavior.floating,
            content: Text(
              isGerman
                  ? 'Backup fehlgeschlagen: $error'
                  : 'Backup failed: $error',
            ),
          ),
        );
    } finally {
      if (mounted) {
        setState(() => _isExportingBackup = false);
      }
    }
  }

  Future<void> _importSqliteBackup(bool isGerman) async {
    if (_isImportingBackup ||
        _isExportingBackup ||
        _isImportingJsonPackage) {
      return;
    }
    setState(() => _isImportingBackup = true);
    File? temporaryCopy;

    try {
      HapticFeedback.mediumImpact();
      final selection = await FilePicker.platform.pickFiles(
        type: FileType.any,
        withData: true,
      );
      if (selection == null || selection.files.isEmpty) return;

      final bytes = selection.files.single.bytes;
      if (kIsWeb) {
        if (bytes == null) {
          throw const FormatException(
            'Die gewählte Datei konnte nicht gelesen werden.',
          );
        }
        await ref
            .read(userProgressDbProvider)
            .importProgressBackupJson(utf8.decode(bytes));
      } else {
        if (bytes == null ||
            bytes.length < _sqliteHeader.length ||
            !_sqliteHeader.asMap().entries.every(
              (entry) => bytes[entry.key] == entry.value,
            )) {
          throw const FormatException(
            'Datei besitzt keinen SQLite-Format-3-Header.',
          );
        }

        final tempDir = await getTemporaryDirectory();
        final stamp = DateTime.now().toUtc().millisecondsSinceEpoch;
        temporaryCopy = File(
          p.join(
            tempDir.path,
            '${AppConfig.backupFilePrefix}_import_$stamp.sqlite',
          ),
        );
        await temporaryCopy.writeAsBytes(bytes, flush: true);
        await ref
            .read(userProgressDbProvider)
            .importBackupFile(temporaryCopy.path);
      }

      if (!mounted) return;
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            behavior: SnackBarBehavior.floating,
            content: Text(
              isGerman
                  ? 'Fortschritts-Backup erfolgreich importiert.'
                  : 'Progress backup imported successfully.',
            ),
          ),
        );
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            behavior: SnackBarBehavior.floating,
            content: Text(
              isGerman
                  ? 'Backup-Import fehlgeschlagen: $error'
                  : 'Backup import failed: $error',
            ),
          ),
        );
    } finally {
      try {
        if (!kIsWeb &&
            temporaryCopy != null &&
            await temporaryCopy.exists()) {
          await temporaryCopy.delete();
        }
      } finally {
        if (mounted) setState(() => _isImportingBackup = false);
      }
    }
  }

  static const String _actionsUrl =
      'https://github.com/DuKennstMich030/viceberry-vi/actions';
  static const String _webAppUrl =
      'https://dukennstmich030.github.io/viceberry-vi/';

  Future<void> _copyLink(String url, String message) async {
    final messenger = ScaffoldMessenger.of(context);
    await Clipboard.setData(ClipboardData(text: url));
    if (!mounted) return;
    HapticFeedback.lightImpact();
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _checkForUpdates() async {
    if (_isCheckingUpdate) return;
    setState(() => _isCheckingUpdate = true);
    String message;
    try {
      final result = await checkForUpdate();
      message = switch (result.status) {
        UpdateStatus.upToDate =>
          'Alles aktuell: Version ${AppConfig.appVersion}.',
        UpdateStatus.updateAvailable =>
          'Update verfügbar: ${result.remoteVersion} (installiert: '
              '${AppConfig.appVersion}). Lade die neue APK von '
              '$_actionsUrl (Link über „Actions-Link kopieren“).',
        UpdateStatus.ahead =>
          'Dev-Build ${AppConfig.appVersion} ist neuer als main '
              '(${result.remoteVersion}).',
      };
    } catch (error) {
      message = 'Update-Prüfung fehlgeschlagen: $error';
    }
    if (!mounted) return;
    setState(() => _isCheckingUpdate = false);
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _importJsonDataPackage(bool isGerman) async {
    if (_isImportingJsonPackage ||
        _isImportingBackup ||
        _isExportingBackup) {
      return;
    }
    setState(() => _isImportingJsonPackage = true);

    try {
      HapticFeedback.mediumImpact();
      final selection = await FilePicker.platform.pickFiles(
        type: FileType.any,
        withData: true,
      );
      if (selection == null || selection.files.isEmpty) return;
      final bytes = selection.files.single.bytes;
      if (bytes == null) {
        throw const FormatException('Die gewählte Datei konnte nicht gelesen werden.');
      }

      final rawJson = utf8.decode(bytes);
      final service = JsonCatalogService();
      final base = ref.read(catalogBundleProvider);
      final merged = service.mergeImportedContent(base, rawJson);
      await ref
          .read(sharedPreferencesProvider)
          .setString(JsonCatalogService.importedContentPrefsKey, rawJson);
      ref.invalidate(importedCatalogBundleProvider);

      if (!mounted) return;
      final addedPins = merged.pois.length - base.pois.length;
      final addedCodes = merged.safeCodes.length - base.safeCodes.length;
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            behavior: SnackBarBehavior.floating,
            content: Text(
              isGerman
                  ? 'Datenpaket importiert: $addedPins Pins, $addedCodes Codes.'
                  : 'Data package imported: $addedPins pins, $addedCodes codes.',
            ),
          ),
        );
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            behavior: SnackBarBehavior.floating,
            content: Text(
              isGerman
                  ? 'JSON-Import fehlgeschlagen: $error'
                  : 'JSON import failed: $error',
            ),
          ),
        );
    } finally {
      if (mounted) setState(() => _isImportingJsonPackage = false);
    }
  }

  void _openLegalSheet({
    required String title,
    required String body,
  }) {
    HapticFeedback.selectionClick();
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: PalmGridTheme.surfaceBg,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
      ),
      builder: (BuildContext sheetContext) {
        return _LegalTextBottomSheet(title: title, body: body);
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final locale = ref.watch(appLocaleProvider);
    final isGerman = locale.languageCode == 'de';
    final shield = ref.watch(storyShieldProvider);
    final sessionProfile = ref.watch(sessionProfileProvider);
    final theme = Theme.of(context);

    return ListView(
      padding: const EdgeInsets.fromLTRB(12, 12, 12, 24),
      children: <Widget>[
        _SectionHeader(
          title: isGerman ? 'Sprache & Anzeige' : 'Language & Display',
        ),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                Text(
                  isGerman
                      ? 'App-Sprache (Zweisprachige Suche bleibt immer aktiv)'
                      : 'App Language (Bilingual DE/EN search always stays active)',
                  style: theme.textTheme.titleMedium,
                ),
                const SizedBox(height: 10),
                SegmentedButton<String>(
                  showSelectedIcon: false,
                  segments: const <ButtonSegment<String>>[
                    ButtonSegment<String>(
                      value: 'de',
                      label: Text('Deutsch (DE)'),
                    ),
                    ButtonSegment<String>(
                      value: 'en',
                      label: Text('English (EN)'),
                    ),
                  ],
                  selected: <String>{locale.languageCode},
                  onSelectionChanged: (Set<String> next) {
                    HapticFeedback.selectionClick();
                    ref
                        .read(appLocaleProvider.notifier)
                        .setLanguageCode(next.first);
                  },
                ),
                const Divider(height: 24),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: Text(isGerman ? 'Clip-Mode' : 'Clip Mode'),
                  value: sessionProfile.clipModeEnabled,
                  onChanged: ref
                      .read(sessionProfileProvider.notifier)
                      .setClipModeEnabled,
                ),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('iFruit-Haptik'),
                  value: sessionProfile.hapticsEnabled,
                  onChanged: ref
                      .read(sessionProfileProvider.notifier)
                      .setHapticsEnabled,
                ),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('iFruit-Sound'),
                  value: sessionProfile.soundEnabled,
                  onChanged: ref
                      .read(sessionProfileProvider.notifier)
                      .setSoundEnabled,
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 16),
        _SectionHeader(
          title: isGerman ? 'Story-Shield & Daten' : 'Story-Shield & Data',
        ),
        Card(
          child: Column(
            children: <Widget>[
              ListTile(
                leading: const Icon(
                  Icons.shield_outlined,
                  color: PalmGridTheme.oceanAccent,
                ),
                title: Text(
                  isGerman
                      ? 'Story-Shield auf Kapitel 1 zurücksetzen'
                      : 'Reset Story-Shield to Chapter 1',
                  style: theme.textTheme.titleMedium,
                ),
                subtitle: Text(
                  isGerman
                      ? 'Aktuell: Kapitel ${shield.maxStoryChapter} · Spoiler-Stufe T${shield.maxSpoilerTier}'
                      : 'Current: Chapter ${shield.maxStoryChapter} · Spoiler Tier T${shield.maxSpoilerTier}',
                  style: theme.textTheme.bodySmall,
                ),
                trailing: TextButton(
                  onPressed: () async {
                    HapticFeedback.mediumImpact();
                    await ref
                        .read(storyShieldProvider.notifier)
                        .resetToChapterOne();
                    ref
                        .read(sessionSpoilerUnlocksProvider.notifier)
                        .clearAll();
                  },
                  child: Text(isGerman ? 'Reset' : 'Reset'),
                ),
              ),
              const Divider(),
              ListTile(
                leading: _isExportingBackup
                    ? const SizedBox(
                        width: 20,
                        height: 20,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(
                        Icons.backup_outlined,
                        color: PalmGridTheme.coralAccent,
                      ),
                title: Text(
                  kIsWeb
                      ? (isGerman
                          ? 'Fortschritts-Backup herunterladen'
                          : 'Download Progress Backup')
                      : (isGerman
                          ? 'Fortschritt als SQLite-Backup exportieren'
                          : 'Export Progress as SQLite Backup'),
                  style: theme.textTheme.titleMedium,
                ),
                subtitle: Text(
                  kIsWeb
                      ? (isGerman
                          ? 'Speichert deine Pins, Favoriten & Save-Slots als JSON-Datei.'
                          : 'Downloads your pins, favorites & save slots as a JSON file.')
                      : (isGerman
                          ? 'Transaktionssicherer Offline-Export (VACUUM INTO) deiner abgehakten Pins, Favoriten & Save-Slots.'
                          : 'Transaction-safe offline export (VACUUM INTO) of your checked pins, favorites & save slots.'),
                  style: theme.textTheme.bodySmall,
                ),
                onTap: () => _exportSqliteBackup(isGerman),
              ),
              const Divider(),
              ListTile(
                leading: _isImportingBackup
                    ? const SizedBox(
                        width: 20,
                        height: 20,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(
                        Icons.file_download_outlined,
                        color: PalmGridTheme.oceanAccent,
                      ),
                title: Text(
                  kIsWeb
                      ? (isGerman
                          ? 'Fortschritts-Backup importieren'
                          : 'Import Progress Backup')
                      : (isGerman
                          ? 'SQLite-Backup importieren'
                          : 'Import SQLite Backup'),
                  style: theme.textTheme.titleMedium,
                ),
                subtitle: Text(
                  kIsWeb
                      ? (isGerman
                          ? 'Stellt den lokalen Fortschritt aus einer JSON-Datei wieder her.'
                          : 'Restores local progress from a JSON file.')
                      : (isGerman
                          ? 'Prüft den SQLite-Header und stellt den lokalen Fortschritt wieder her.'
                          : 'Checks the SQLite header and restores local progress.'),
                  style: theme.textTheme.bodySmall,
                ),
                onTap: () => _importSqliteBackup(isGerman),
              ),
              const Divider(),
              ListTile(
                leading: _isImportingJsonPackage
                    ? const SizedBox(
                        width: 20,
                        height: 20,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(
                        Icons.data_object_outlined,
                        color: PalmGridTheme.coralAccent,
                      ),
                title: Text(
                  isGerman
                      ? 'JSON-Datenpaket importieren'
                      : 'Import JSON data package',
                  style: theme.textTheme.titleMedium,
                ),
                subtitle: Text(
                  isGerman
                      ? 'Ergänzt Pins und Codes direkt aus "pois" und/oder "safeCodes" – ohne APK-Neubau.'
                      : 'Adds pins and codes from "pois" and/or "safeCodes" without rebuilding the APK.',
                  style: theme.textTheme.bodySmall,
                ),
                onTap: () => _importJsonDataPackage(isGerman),
              ),
              const Divider(),
              ListTile(
                leading: _isCheckingUpdate
                    ? const SizedBox(
                        width: 20,
                        height: 20,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(
                        Icons.system_update_alt,
                        color: PalmGridTheme.oceanAccent,
                      ),
                title: Text(
                  isGerman ? 'Nach Updates suchen' : 'Check for updates',
                  style: theme.textTheme.titleMedium,
                ),
                subtitle: Text(
                  'Version ${AppConfig.appVersion} · vergleicht mit main auf GitHub.',
                  style: theme.textTheme.bodySmall,
                ),
                onTap: _checkForUpdates,
              ),
              ListTile(
                leading: const Icon(
                  Icons.open_in_new,
                  color: PalmGridTheme.oceanAccent,
                ),
                title: Text(
                  isGerman
                      ? 'Actions-Link kopieren (neueste APK)'
                      : 'Copy Actions link (latest APK)',
                  style: theme.textTheme.titleMedium,
                ),
                subtitle: Text(
                  _actionsUrl,
                  style: theme.textTheme.bodySmall,
                ),
                onTap: () => _copyLink(
                  _actionsUrl,
                  isGerman
                      ? 'Actions-Link kopiert – im Browser einfügen.'
                      : 'Actions link copied – paste it in your browser.',
                ),
              ),
              ListTile(
                leading: const Icon(
                  Icons.phone_iphone,
                  color: PalmGridTheme.oceanAccent,
                ),
                title: Text(
                  isGerman
                      ? 'Web-App-Link für iPhone/Crew kopieren'
                      : 'Copy web app link for iPhone/crew',
                  style: theme.textTheme.titleMedium,
                ),
                subtitle: Text(
                  _webAppUrl,
                  style: theme.textTheme.bodySmall,
                ),
                onTap: () => _copyLink(
                  _webAppUrl,
                  isGerman
                      ? 'Web-App-Link kopiert – an iPhone/Crew senden!'
                      : 'Web app link copied – send it to your crew!',
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        _SectionHeader(
          title: isGerman ? 'PS5 Field Notes' : 'PS5 Field Notes',
        ),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: TextField(
              controller: _fieldNotesController,
              minLines: 4,
              maxLines: 8,
              textCapitalization: TextCapitalization.sentences,
              onChanged: (notes) {
                ref.read(sessionProfileProvider.notifier).setFieldNotes(notes);
              },
              decoration: InputDecoration(
                hintText: isGerman
                    ? 'Notizen für deine PS5-Session …'
                    : 'Notes for your PS5 session …',
                alignLabelWithHint: true,
                prefixIcon: const Padding(
                  padding: EdgeInsets.only(bottom: 62),
                  child: Icon(Icons.edit_note),
                ),
              ),
            ),
          ),
        ),
        const SizedBox(height: 16),
        _SectionHeader(
          title: isGerman
              ? 'Rechtliches, Impressum & Lizenzen (100 % Offline)'
              : 'Legal, Imprint & Licenses (100% Offline)',
        ),
        Card(
          child: Column(
            children: <Widget>[
              ListTile(
                leading: const Icon(Icons.gavel_outlined),
                title: Text(
                  isGerman
                      ? 'Haftungsausschluss & Markenhinweis (DE)'
                      : 'Disclaimer & Trademark Notice (DE)',
                  style: theme.textTheme.titleMedium,
                ),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => _openLegalSheet(
                  title: 'Haftungsausschluss & Markenhinweis (DE)',
                  body: _germanDisclaimerText,
                ),
              ),
              const Divider(),
              ListTile(
                leading: const Icon(Icons.policy_outlined),
                title: Text(
                  isGerman
                      ? 'Disclaimer & IP Notice (EN)'
                      : 'Disclaimer & IP Notice (EN)',
                  style: theme.textTheme.titleMedium,
                ),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => _openLegalSheet(
                  title: 'Disclaimer & IP Notice (EN)',
                  body: _englishDisclaimerText,
                ),
              ),
              const Divider(),
              ListTile(
                leading: const Icon(Icons.business_outlined),
                title: Text(
                  isGerman
                      ? 'Impressum (§ 5 DDG / § 18 Abs. 2 MStV)'
                      : 'Imprint (§ 5 DDG / § 18 Abs. 2 MStV)',
                  style: theme.textTheme.titleMedium,
                ),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => _openLegalSheet(
                  title: 'Impressum (§ 5 DDG)',
                  body: _imprintText,
                ),
              ),
              const Divider(),
              ListTile(
                leading: const Icon(Icons.attribution_outlined),
                title: Text(
                  isGerman
                      ? 'Open-Data-Quellen & Lizenzen'
                      : 'Open-Data Sources & Licenses',
                  style: theme.textTheme.titleMedium,
                ),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => _openLegalSheet(
                  title: isGerman
                      ? 'Open-Data-Quellen & Lizenzen'
                      : 'Open-Data Sources & Licenses',
                  body: _creditsText,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        Center(
          child: Text(
            '${AppConfig.appName} · ${AppConfig.tagline} · v${AppConfig.appVersion}',
            style: theme.textTheme.bodySmall,
            textAlign: TextAlign.center,
          ),
        ),
        const SizedBox(height: 16),
        Center(
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(24),
              border: Border.all(
                color: const Color(0xFFFFD54F).withValues(alpha: 0.7),
              ),
              gradient: LinearGradient(
                colors: [
                  const Color(0xFFFF8AD6).withValues(alpha: 0.16),
                  const Color(0xFF53E5F2).withValues(alpha: 0.16),
                ],
              ),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(
                  Icons.workspace_premium,
                  size: 16,
                  color: Color(0xFFFFD54F),
                ),
                const SizedBox(width: 8),
                Flexible(
                  child: Text(
                    '${AppConfig.appName} v7.0 · Created by ${AppConfig.creatorHandle}',
                    textAlign: TextAlign.center,
                    style: theme.textTheme.bodySmall?.copyWith(
                      fontWeight: FontWeight.w800,
                      letterSpacing: 0.6,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 24),
      ],
    );
  }
}

class _SectionHeader extends StatelessWidget {
  const _SectionHeader({required this.title});

  final String title;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(left: 4, bottom: 8),
      child: Text(
        title,
        style: Theme.of(context).textTheme.titleMedium?.copyWith(
              color: PalmGridTheme.oceanAccent,
            ),
      ),
    );
  }
}

class _LegalTextBottomSheet extends StatelessWidget {
  const _LegalTextBottomSheet({
    required this.title,
    required this.body,
  });

  final String title;
  final String body;

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.of(context).size.height * 0.78,
        ),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 14, 20, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              Center(
                child: Container(
                  width: 36,
                  height: 4,
                  decoration: BoxDecoration(
                    color: PalmGridTheme.borderSubtle,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              const SizedBox(height: 12),
              Text(
                title,
                style: Theme.of(context).textTheme.titleLarge,
              ),
              const SizedBox(height: 12),
              Flexible(
                child: SingleChildScrollView(
                  child: SelectableText(
                    body,
                    style: Theme.of(context).textTheme.bodyMedium,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

const String _germanDisclaimerText = '''
HAFTUNGSAUSSCHLUSS & MARKENRECHTLICHER HINWEIS (INOFFIZIELLE FAN-APP)

${AppConfig.appName} ist eine unabhängige, inoffizielle Begleit- und Informations-App von ${AppConfig.creatorHandle} für Spieler von Grand Theft Auto VI. Diese App steht in keinerlei Verbindung zu Rockstar Games, Take-Two Interactive Software, Inc. oder deren Tochtergesellschaften und wird von diesen weder unterstützt, gesponsert noch genehmigt.

„Grand Theft Auto“, „Grand Theft Auto VI“, „GTA“, „GTA VI“, „Vice City“, „Leonida“ sowie alle zugehörigen Namen, Begriffe und Marken sind eingetragene oder geschützte Marken der Take-Two Interactive Software, Inc. Alle Nennungen in dieser App erfolgen ausschließlich beschreibend zur sachlichen Identifikation des Spiels (§ 23 Abs. 1 Nr. 3 MarkenG / Art. 14 Abs. 1 lit. c UMV).

Sämtliche Benutzeroberflächen, Icons, Illustrationen, Texte und Karten-Grafiken dieser App wurden eigenständig erstellt. Diese App enthält kein Spiel und ermöglicht kein Spielen von Grand Theft Auto VI.

Urheberrechts- oder Markenhinweise (Notice & Takedown) richten Sie bitte direkt an: [legal@deine-domain.de]. Berechtigte Beanstandungen werden unverzüglich geprüft und entfernt.
''';

const String _englishDisclaimerText = '''
DISCLAIMER & INTELLECTUAL PROPERTY NOTICE (UNOFFICIAL FAN APP)

${AppConfig.appName} is an independent, unofficial companion and reference app created by ${AppConfig.creatorHandle} for players of Grand Theft Auto VI. This app is not affiliated with, endorsed, sponsored, or approved by Rockstar Games, Take-Two Interactive Software, Inc., or any of their subsidiaries.

"Grand Theft Auto," "Grand Theft Auto VI," "GTA," "GTA VI," "Vice City," "Leonida," and all related titles, names, and indicia are trademarks or registered trademarks of Take-Two Interactive Software, Inc. All references to third-party trademarks are made strictly for nominative, informational, and descriptive identification purposes.

All user interface elements, icons, original artwork, guides, and map renderings in this app are independently created. This app is a companion utility only and does not include or run the game Grand Theft Auto VI.

For copyright, trademark, or DMCA inquiries, please contact [legal@your-domain.com]. Valid notices will be reviewed and addressed promptly.
''';

const String _imprintText = '''
Angaben gemäß § 5 Digitale-Dienste-Gesetz (DDG):

[Vorname Nachname / Firmenname]
[Ladungsfähige Straße und Hausnummer]
[PLZ Ort, Deutschland]

Kontakt:
E-Mail: [kontakt@deine-domain.de]
Telefon: [+49 (0) ...]

Verantwortlich für den Inhalt nach § 18 Abs. 2 MStV:
[Vorname Nachname]
[Anschrift wie oben]

Hinweis: Dieses Impressum ist 100 % offline in der App hinterlegt und auch im Flugmodus jederzeit abrufbar.
''';

const String _creditsText = '''
Eigenständige Assets & Typografie:
• Benutzeroberfläche, Icons und schematische Basiskarte: Eigene Original-Grafiken (Legal-by-Design).
• Schriftarten: Inter & Anton (SIL Open Font License / Google Fonts).

Community-Daten & Open-Source-Lizenzen:
• Ausgewählte Community-Koordinaten: gtadb.org (Lizenz: CC BY 4.0).
• Redaktionelle Fakten-Abgleiche: Community-Wikis (Lizenz: CC BY-SA).
• Karten-Engine: Flutter InteractiveViewer (BSD-3-Clause, Flutter SDK).
• Lokale Datenbank: Drift / SQLite (MIT / Public Domain).
''';
