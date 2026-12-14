/// Zentrale Branding- und Release-Konfiguration (Single Source of Truth).
///
/// Einmal hier ändern -> wirkt konsistent auf AppBar, Disclaimer, Datenschutz,
/// Backup-Dateinamen und Lizenzseite.
abstract final class AppConfig {
  static const String appName = 'ViceBerry VI';
  static const String appNameUpper = 'VICEBERRY VI';
  static const String tagline = 'Century Companion Edition: Spotlight-Suche, Daily Contracts, scannbarer Vice-ID-QR & nativer Synth-Sound';
  static const String creatorHandle = '@DuKennstMich030';
  static const String appVersion = '3.1.0-alpha.1';
  static const String backupFilePrefix = 'viceberry_vi_backup';
}
