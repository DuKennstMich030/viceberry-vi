import 'package:flutter/foundation.dart';

/// Zweisprachiger Text-Container (Deutsch / Englisch) für alle Katalog-Modelle.
///
/// Ermöglicht konsistente Anzeige der deutschen PS5/Xbox-Menünamen zusammen mit
/// internationalen englischen Originaltiteln sowie gleichzeitige DE/EN-Suche.
@immutable
class LocalizedText {
  const LocalizedText({
    required this.de,
    required this.en,
  });

  const LocalizedText.empty()
      : de = '',
        en = '';

  factory LocalizedText.fromJson(dynamic json) {
    if (json is Map) {
      final rawDe = (json['de'] as String?)?.trim() ?? '';
      final rawEn = (json['en'] as String?)?.trim() ?? '';
      return LocalizedText(
        de: rawDe.isNotEmpty ? rawDe : rawEn,
        en: rawEn.isNotEmpty ? rawEn : rawDe,
      );
    }
    if (json is String) {
      final trimmed = json.trim();
      return LocalizedText(de: trimmed, en: trimmed);
    }
    return const LocalizedText.empty();
  }

  final String de;
  final String en;

  bool get isEmpty => de.trim().isEmpty && en.trim().isEmpty;

  bool get isNotEmpty => !isEmpty;

  /// Gibt den Text in der gewählten App-Sprache zurück (mit Fallback).
  String resolve(String languageCode) {
    final isGerman = languageCode.toLowerCase().startsWith('de');
    if (isGerman) {
      return de.isNotEmpty ? de : en;
    }
    return en.isNotEmpty ? en : de;
  }

  /// Gibt bei unterschiedlichen Titeln beide Sprachen aus (z. B. `Rohre verlegen (Pipework)`).
  /// Unterdrückt automatisch Dopplungen bei identischen Namen (z. B. `Power Play`).
  String bilingual(String languageCode) {
    final primary = resolve(languageCode);
    final isGerman = languageCode.toLowerCase().startsWith('de');
    final secondary = isGerman ? en : de;

    if (secondary.isEmpty ||
        primary.toLowerCase() == secondary.toLowerCase()) {
      return primary;
    }
    return '$primary ($secondary)';
  }

  /// Durchsucht immer beide Sprachen gleichzeitig (unabhängig von der UI-Sprache).
  bool matchesQuery(String query) {
    final normalized = query.trim().toLowerCase();
    if (normalized.isEmpty) return true;
    return de.toLowerCase().contains(normalized) ||
        en.toLowerCase().contains(normalized);
  }

  Map<String, dynamic> toJson() => <String, dynamic>{
        'de': de,
        'en': en,
      };

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is LocalizedText && other.de == de && other.en == en;
  }

  @override
  int get hashCode => Object.hash(de, en);

  @override
  String toString() => 'LocalizedText(de: $de, en: $en)';
}
