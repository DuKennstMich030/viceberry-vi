/// Zentrale Branding- und Release-Konfiguration (Single Source of Truth).
///
/// Einmal hier ändern -> wirkt konsistent auf AppBar, Disclaimer, Datenschutz,
/// Backup-Dateinamen und Lizenzseite.
abstract final class AppConfig {
  static const String appName = 'ViceBerry VI';
  static const String appNameUpper = 'VICEBERRY VI';
  static const String tagline = 'AAA Studio Gold Edition: GPS-Radar, Vice Customs Tuning, Schießstand & Crew-Rang';
  static const String creatorHandle = '@DuKennstMich030';
  static const String appVersion = '6.0.0';
  static const int schemaVersion = 6;
  static const String backupFilePrefix = 'viceberry_vi_backup';
}
