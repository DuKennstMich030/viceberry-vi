/// Zentrale Branding- und Release-Konfiguration (Single Source of Truth).
///
/// Einmal hier ändern -> wirkt konsistent auf AppBar, Disclaimer, Datenschutz,
/// Backup-Dateinamen und Lizenzseite.
abstract final class AppConfig {
  static const String appName = 'Montana361';
  static const String appNameUpper = 'MONTANA361';
  static const String appSubtitle = 'Unofficial Offline Field Guide';
  static const String appVersion = '1.1.0';
  static const String backupFilePrefix = 'montana361_backup';
  static const String creatorHandle = '@Montana361';
}
