/// Zentrale Branding-, Release- und Rechtskonfiguration.
abstract final class AppConfig {
  static const bool storeComplianceMode =
      bool.fromEnvironment('STORE_MODE', defaultValue: false);
  static const String appName = storeComplianceMode ? 'BLN030' : 'BLNVI';
  static const String appNameUpper = appName;
  static const String creatorHandle = 'DuKennstMich030';
  static const String appSubtitle =
      'Inoffizieller Offline-Guide · by DuKennstMich030';
  static const String tagline = appSubtitle;
  static const String appVersion = '6.0.0';
  static const int schemaVersion = 8;
  static const String backupFilePrefix = 'blnvi_dukennstmich030_backup';
  static const bool enablePlayableMinigames = !storeComplianceMode;
  static const bool enableSimulationModules = !storeComplianceMode;

  // Vorgesehene Store-Paket-ID: de.dukennstmich030.fieldguide
  static const String operatorName = '[PLATZHALTER: Name oder Firma]';
  static const String operatorAddress =
      '[PLATZHALTER: ladungsfähige Anschrift]';
  static const String operatorEmail = '[PLATZHALTER: E-Mail-Adresse]';
  static const String operatorPhone = '[PLATZHALTER: Telefonnummer]';
  static const String responsibleMStV =
      '[PLATZHALTER: Verantwortliche Person und Anschrift]';

  static bool get hasLegalPlaceholders =>
      <String>[
        operatorName,
        operatorAddress,
        operatorEmail,
        operatorPhone,
        responsibleMStV,
      ].any((value) => value.contains('['));
}
