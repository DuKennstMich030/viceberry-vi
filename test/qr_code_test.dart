import 'package:flutter_test/flutter_test.dart';
import 'package:palmgrid_guide/services/sync_codec.dart';
import 'package:palmgrid_guide/utils/qr_code.dart';

void main() {
  const url = 'https://dukennstmich030.github.io/viceberry-vi/';

  test('URL wird als QR-Version 4 mit Finder-, Timing- und Format-Patterns kodiert', () {
    final qr = QrCode.encode(url);
    expect(qr.version, 4);
    expect(qr.size, 33);

    // Finder-Pattern oben links, oben rechts und unten links.
    for (final origin in <List<int>>[
      [0, 0],
      [qr.size - 7, 0],
      [0, qr.size - 7],
    ]) {
      for (var y = 0; y < 7; y++) {
        for (var x = 0; x < 7; x++) {
          final ring = x == 0 || y == 0 || x == 6 || y == 6;
          final core = x >= 2 && x <= 4 && y >= 2 && y <= 4;
          expect(qr.isDark(origin[0] + x, origin[1] + y), ring || core);
        }
      }
    }

    // Timing-Patterns und das feste dunkle Modul.
    for (var i = 8; i < qr.size - 8; i++) {
      expect(qr.isDark(i, 6), i.isEven);
      expect(qr.isDark(6, i), i.isEven);
    }
    expect(qr.isDark(8, qr.size - 8), isTrue);
  });

  test('Format-Info (ECC M) enthält die gewählte Maske per BCH-Code', () {
    final qr = QrCode.encode(url);
    var bits = 0;
    for (var i = 0; i <= 5; i++) {
      bits |= (qr.isDark(8, i) ? 1 : 0) << i;
    }
    bits |= (qr.isDark(8, 7) ? 1 : 0) << 6;
    bits |= (qr.isDark(8, 8) ? 1 : 0) << 7;
    bits |= (qr.isDark(7, 8) ? 1 : 0) << 8;
    for (var i = 9; i < 15; i++) {
      bits |= (qr.isDark(14 - i, 8) ? 1 : 0) << i;
    }
    final data = (bits ^ 0x5412) >> 10;
    expect(data, qr.mask); // ECC M = 0b00, darunter die 3 Mask-Bits
  });

  test('Zu lange Texte werden abgelehnt', () {
    expect(() => QrCode.encode('x' * 200), throwsArgumentError);
  });

  test('Längere Nutzdaten (Version 5/6, mehrere Blöcke) werfen keinen Fehler', () {
    expect(QrCode.encode('x' * 64).version, 5);
    expect(QrCode.encode('x' * 106).version, 6);
  });

  test('Crew-Sync-Code passt immer in die QR-Kapazität', () {
    final data = SyncCodec.crewQrData(url, name: 'Ä' * 40, percentage: 57);
    expect(() => QrCode.encode(data), returnsNormally);
    expect(SyncCodec.decodeCrewQr(data)?.percentage, 57);
  });
}
