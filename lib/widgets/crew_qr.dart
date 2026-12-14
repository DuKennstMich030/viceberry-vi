import 'package:flutter/material.dart';

import '../config/app_config.dart';
import '../utils/qr_code.dart';

const String kViceBerryWebUrl = 'https://dukennstmich030.github.io/viceberry-vi/';

/// QR-Code als echtes Widget-Grid (Column aus Rows), ohne CustomPaint.
class CrewQrBlock extends StatelessWidget {
  const CrewQrBlock({required this.data, this.size = 96, super.key});

  static const double quietZone = 10;

  final String data;
  final double size;

  @override
  Widget build(BuildContext context) {
    final qr = QrCode.encode(data);
    final cell = ((size - quietZone * 2) / qr.size).floorToDouble().clamp(1.0, 64.0);
    final rows = <Widget>[
      for (var r = 0; r < qr.size; r++)
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (var c = 0; c < qr.size; c++)
              SizedBox(
                width: cell,
                height: cell,
                child: ColoredBox(
                  color: qr.isDark(c, r)
                      ? const Color(0xFF000000)
                      : const Color(0xFFFFFFFF),
                ),
              ),
          ],
        ),
    ];
    return Container(
      width: size,
      height: size,
      color: Colors.white,
      padding: const EdgeInsets.all(quietZone),
      alignment: Alignment.center,
      child: Column(mainAxisSize: MainAxisSize.min, children: rows),
    );
  }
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
      title: Text('Vice-ID QR · ${AppConfig.creatorHandle}'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          CrewQrBlock(data: data, size: 240),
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
