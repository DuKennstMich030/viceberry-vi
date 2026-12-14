import 'dart:convert';

/// Kompakter Crew-Sync-Code für den QR-Code (Offline, ohne externe Pakete).
///
/// Format: `<url>#vb=<base64url(name|prozent)>`. Passt der Code nicht in die
/// QR-Kapazität ([maxQrBytes]), wird stattdessen nur die nackte URL geliefert.
abstract final class SyncCodec {
  /// Max. Nutzbytes des internen QR-Encoders (Version 6, ECC M).
  static const int maxQrBytes = 106;
  static const String _key = '#vb=';

  static String crewQrData(String url, {required String name, required int percentage}) {
    final cleanName = name.replaceAll(RegExp(r'[\u0000-\u001F\u007F|]'), '').trim();
    final pct = percentage.clamp(0, 100);
    var shortName = cleanName.runes.take(24).toList();
    while (true) {
      final payload = base64UrlEncode(
        utf8.encode('${String.fromCharCodes(shortName)}|$pct'),
      ).replaceAll('=', '');
      final data = '$url$_key$payload';
      if (utf8.encode(data).length <= maxQrBytes) return data;
      if (shortName.isEmpty) return url;
      shortName = shortName.sublist(0, shortName.length - 1);
    }
  }

  /// Liest Name und Fortschritt aus einem Crew-QR-Link; `null` bei Fehlern.
  static ({String name, int percentage})? decodeCrewQr(String data) {
    try {
      final index = data.indexOf(_key);
      if (index < 0) return null;
      var raw = data.substring(index + _key.length);
      raw = raw.padRight((raw.length + 3) ~/ 4 * 4, '=');
      final parts = utf8.decode(base64Url.decode(raw)).split('|');
      if (parts.length != 2) return null;
      final pct = int.tryParse(parts[1]);
      if (pct == null || pct < 0 || pct > 100) return null;
      return (name: parts[0], percentage: pct);
    } catch (_) {
      return null;
    }
  }
}
