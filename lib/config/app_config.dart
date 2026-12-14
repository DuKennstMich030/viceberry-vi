/// Zentrale Branding- und Release-Konfiguration (Single Source of Truth).
///
/// Einmal hier ändern -> wirkt konsistent auf AppBar, Disclaimer, Datenschutz,
/// Backup-Dateinamen und Lizenzseite.
abstract final class AppConfig {
  static const String appName = 'ViceBerry VI';
  static const String appNameUpper = 'VICEBERRY VI';
  static const String tagline = 'Release Candidate 1.0 – AAA Studio Edition: Leonida-Weltkarte, Ammu-Nation Arsenal & Synthwave Vice-FM';
  static const String creatorHandle = '@DuKennstMich030';
  static const String appVersion = '1.0.0-rc.1';
  static const String backupFilePrefix = 'viceberry_vi_backup';
}
