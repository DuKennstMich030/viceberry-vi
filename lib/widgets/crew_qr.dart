import 'package:flutter/material.dart';

import '../config/app_config.dart';
import '../utils/qr_code.dart';

const String kViceBerryWebUrl = 'https://dukennstmich030.github.io/viceberry-vi/';

/// QR-Code als echtes Widget-Grid aus explizit schwarzen/weißen [SizedBox]-
/// Modulen auf weißem Grund (12 px Quiet-Zone), ohne CustomPaint.
///
/// Fehler beim Kodieren oder Aufbauen werden abgefangen; statt eines grauen
/// ErrorWidgets erscheint immer ein neutraler Link-Fallback.
class CrewQrWidget extends StatelessWidget {
  const CrewQrWidget({required this.data, this.size = 96, super.key});

  static const double quietZone = 12;

  final String data;
  final double size;

  @override
  Widget build(BuildContext context) {
    Widget child;
    try {
      child = _buildGrid();
    } catch (_) {
      child = _fallback();
    }
    return SizedBox(
      width: size,
      height: size,
      child: ColoredBox(color: Colors.white, child: child),
    );
  }

  Widget _buildGrid() {
    final qr = QrCode.encode(data);
    final inner = size - quietZone * 2;
    final cell = (inner / qr.size).floorToDouble().clamp(1.0, 64.0);
    const black = ColoredBox(color: Color(0xFF000000));
    const white = ColoredBox(color: Color(0xFFFFFFFF));
    final rows = <Widget>[
      for (var r = 0; r < qr.size; r++)
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (var c = 0; c < qr.size; c++)
              SizedBox(
                width: cell,
                height: cell,
                child: qr.isDark(c, r) ? black : white,
              ),
          ],
        ),
    ];
    return Padding(
      padding: const EdgeInsets.all(quietZone),
      child: Center(
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: Column(mainAxisSize: MainAxisSize.min, children: rows),
        ),
      ),
    );
  }

  Widget _fallback() => const Padding(
        padding: EdgeInsets.all(quietZone),
        child: Center(
          child: Text(
            kViceBerryWebUrl,
            textAlign: TextAlign.center,
            style: TextStyle(
              color: Color(0xFF000000),
              fontSize: 11,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
      );
}

Future<void> showCrewQrDialog(
  BuildContext context, {
  required String data,
  required String playerName,
  required int percentage,
  required Color accent,
}) {
  return showDialog<void>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: Text('Crew-Pass-QR · ${AppConfig.creatorHandle}'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          CrewQrWidget(data: data, size: 240),
          const SizedBox(height: 12),
          Text(
            '$playerName · $percentage % Fortschritt',
            style: TextStyle(color: accent, fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 4),
          const Text(
            'Mit der Handy-Kamera scannen',
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 12),
          ),
          const SizedBox(height: 2),
          const SelectableText(
            kViceBerryWebUrl,
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 11),
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(ctx).pop(),
          child: const Text('Schließen'),
        ),
      ],
    ),
  );
}
