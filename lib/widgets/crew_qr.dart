import 'package:flutter/material.dart';

import '../config/app_config.dart';
import '../utils/qr_code.dart';

const String kViceBerryWebUrl = 'https://dukennstmich030.github.io/viceberry-vi/';

class CrewQrPainter extends CustomPainter {
  CrewQrPainter(this.data) : _qr = QrCode.encode(data);

  final String data;
  final QrCode _qr;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawRect(Offset.zero & size, Paint()..color = Colors.white);
    // 4 Module Ruhezone gemäß ISO/IEC 18004 – wichtig für Kamera-Scanner.
    const quiet = 4;
    final cell = size.shortestSide / (_qr.size + quiet * 2);
    final dark = Paint()..color = Colors.black;
    for (var r = 0; r < _qr.size; r++) {
      for (var c = 0; c < _qr.size; c++) {
        if (!_qr.isDark(c, r)) continue;
        canvas.drawRect(
          Rect.fromLTWH(
            (c + quiet) * cell,
            (r + quiet) * cell,
            cell + 0.4,
            cell + 0.4,
          ),
          dark,
        );
      }
    }
  }

  @override
  bool shouldRepaint(covariant CrewQrPainter oldDelegate) =>
      oldDelegate.data != data;
}

class CrewQrBlock extends StatelessWidget {
  const CrewQrBlock({required this.data, this.size = 96, super.key});

  final String data;
  final double size;

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(8),
      child: SizedBox(
        width: size,
        height: size,
        child: CustomPaint(painter: CrewQrPainter(data)),
      ),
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
