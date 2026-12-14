import 'package:flutter/material.dart';

import '../config/app_config.dart';

const String kViceBerryWebUrl = 'https://dukennstmich030.github.io/viceberry-vi/';

const int _modules = 29;

/// Deterministische QR-Optik-Matrix (Finder-Squares, Timing, Alignment und
/// eine aus den Nutzdaten abgeleitete Datenmatrix). Dekorativer Crew-Pass-Code,
/// kein normkonformer QR-Standard.
List<List<bool>> buildCrewMatrix(String data) {
  final grid = List.generate(_modules, (_) => List<bool>.filled(_modules, false));
  final reserved =
      List.generate(_modules, (_) => List<bool>.filled(_modules, false));

  void finder(int row, int col) {
    for (var r = -1; r <= 7; r++) {
      for (var c = -1; c <= 7; c++) {
        final rr = row + r;
        final cc = col + c;
        if (rr < 0 || cc < 0 || rr >= _modules || cc >= _modules) continue;
        reserved[rr][cc] = true;
        final inside = r >= 0 && r <= 6 && c >= 0 && c <= 6;
        final ring = r == 0 || r == 6 || c == 0 || c == 6;
        final core = r >= 2 && r <= 4 && c >= 2 && c <= 4;
        grid[rr][cc] = inside && (ring || core);
      }
    }
  }

  finder(0, 0);
  finder(0, _modules - 7);
  finder(_modules - 7, 0);

  for (var i = 8; i < _modules - 8; i++) {
    reserved[6][i] = true;
    reserved[i][6] = true;
    grid[6][i] = i.isEven;
    grid[i][6] = i.isEven;
  }

  const ac = _modules - 9;
  for (var r = -2; r <= 2; r++) {
    for (var c = -2; c <= 2; c++) {
      reserved[ac + r][ac + c] = true;
      grid[ac + r][ac + c] =
          r.abs() == 2 || c.abs() == 2 || (r == 0 && c == 0);
    }
  }

  // FNV-1a-Hash als Startwert, danach xorshift32 für die Datenmodule.
  var state = 0x811C9DC5;
  for (final unit in data.codeUnits) {
    state = ((state ^ unit) * 0x01000193) & 0xFFFFFFFF;
  }
  if (state == 0) state = 0x2545F491;
  for (var r = 0; r < _modules; r++) {
    for (var c = 0; c < _modules; c++) {
      if (reserved[r][c]) continue;
      state ^= (state << 13) & 0xFFFFFFFF;
      state ^= state >> 17;
      state ^= (state << 5) & 0xFFFFFFFF;
      grid[r][c] = (state & 1) == 1;
    }
  }
  return grid;
}

class CrewQrPainter extends CustomPainter {
  CrewQrPainter(this.data) : _matrix = buildCrewMatrix(data);

  final String data;
  final List<List<bool>> _matrix;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawRect(Offset.zero & size, Paint()..color = Colors.white);
    const quiet = 2;
    final cell = size.shortestSide / (_modules + quiet * 2);
    final dark = Paint()..color = Colors.black;
    for (var r = 0; r < _modules; r++) {
      for (var c = 0; c < _modules; c++) {
        if (!_matrix[r][c]) continue;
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
      title: Text('Crew-QR · ${AppConfig.creatorHandle}'),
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
            kViceBerryWebUrl,
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 12),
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
