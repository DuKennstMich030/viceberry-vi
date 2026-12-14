import 'dart:math' as math;

import 'package:flutter/material.dart';

enum VehicleBlueprintKind { supercar, muscle, bike, boat, helicopter }

/// Zeichnet einen Pfad mit Neon-Glow (wiederverwendet für Waffen-Silhouetten).
void paintNeonPath(
  Canvas canvas,
  Path path,
  Color color, {
  bool fill = false,
  double width = 1.8,
}) {
  if (fill) {
    canvas.drawPath(path, Paint()..color = color.withValues(alpha: 0.14));
  }
  canvas.drawPath(
    path,
    Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = width * 3
      ..strokeJoin = StrokeJoin.round
      ..strokeCap = StrokeCap.round
      ..color = color.withValues(alpha: 0.35)
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 3),
  );
  canvas.drawPath(
    path,
    Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = width
      ..strokeJoin = StrokeJoin.round
      ..strokeCap = StrokeCap.round
      ..color = Color.lerp(color, Colors.white, 0.65)!,
  );
}

/// Beleuchtete Neon-Vektor-Silhouette im Blueprint-Stil (virtuelle 200x80-Fläche).
class VehicleBlueprintPainter extends CustomPainter {
  const VehicleBlueprintPainter({required this.kind, required this.color});

  final VehicleBlueprintKind kind;
  final Color color;

  static const double _w = 200;
  static const double _h = 80;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawRect(
      Offset.zero & size,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: <Color>[
            const Color(0xFF07111C),
            color.withValues(alpha: 0.16),
          ],
        ).createShader(Offset.zero & size),
    );

    final grid = Paint()
      ..strokeWidth = 0.6
      ..color = color.withValues(alpha: 0.12);
    for (var x = 0.0; x <= size.width; x += 16) {
      canvas.drawLine(Offset(x, 0), Offset(x, size.height), grid);
    }
    for (var y = 0.0; y <= size.height; y += 16) {
      canvas.drawLine(Offset(0, y), Offset(size.width, y), grid);
    }

    final scale = math.min(size.width / _w, size.height / _h) * 0.9;
    canvas.save();
    canvas.translate(
      (size.width - _w * scale) / 2,
      (size.height - _h * scale) / 2,
    );
    canvas.scale(scale);
    switch (kind) {
      case VehicleBlueprintKind.supercar:
        _supercar(canvas);
      case VehicleBlueprintKind.muscle:
        _muscle(canvas);
      case VehicleBlueprintKind.bike:
        _bike(canvas);
      case VehicleBlueprintKind.boat:
        _boat(canvas);
      case VehicleBlueprintKind.helicopter:
        _helicopter(canvas);
    }
    canvas.restore();
  }

  void _neon(Canvas canvas, Path path, {bool fill = false, double width = 1.8}) =>
      paintNeonPath(canvas, path, color, fill: fill, width: width);

  Path _poly(List<Offset> pts, {bool close = true}) {
    final path = Path()..moveTo(pts.first.dx, pts.first.dy);
    for (final p in pts.skip(1)) {
      path.lineTo(p.dx, p.dy);
    }
    if (close) path.close();
    return path;
  }

  void _wheel(Canvas canvas, double cx, double cy, double r) {
    final tire = Path()..addOval(Rect.fromCircle(center: Offset(cx, cy), radius: r));
    final rim =
        Path()..addOval(Rect.fromCircle(center: Offset(cx, cy), radius: r * 0.5));
    _neon(canvas, tire, fill: true);
    _neon(canvas, rim, width: 1.2);
    for (var i = 0; i < 5; i++) {
      final a = i * 2 * math.pi / 5;
      canvas.drawLine(
        Offset(cx, cy),
        Offset(cx + math.cos(a) * r * 0.5, cy + math.sin(a) * r * 0.5),
        Paint()
          ..strokeWidth = 0.8
          ..color = color.withValues(alpha: 0.8),
      );
    }
  }

  void _supercar(Canvas canvas) {
    _neon(
      canvas,
      _poly(const <Offset>[
        Offset(8, 58), Offset(16, 52), Offset(42, 48), Offset(66, 36),
        Offset(100, 27), Offset(132, 29), Offset(156, 42), Offset(184, 48),
        Offset(194, 56), Offset(190, 63), Offset(12, 63),
      ]),
      fill: true,
    );
    _neon(
      canvas,
      _poly(const <Offset>[
        Offset(72, 39), Offset(100, 31), Offset(128, 33), Offset(146, 44),
        Offset(70, 46),
      ]),
      width: 1.2,
    );
    _neon(canvas, _poly(const <Offset>[Offset(168, 49), Offset(188, 52)], close: false), width: 1.2);
    _neon(canvas, _poly(const <Offset>[Offset(10, 56), Offset(34, 55)], close: false), width: 1.2);
    _wheel(canvas, 48, 63, 11);
    _wheel(canvas, 152, 63, 11);
  }

  void _muscle(Canvas canvas) {
    _neon(
      canvas,
      _poly(const <Offset>[
        Offset(8, 60), Offset(10, 46), Offset(50, 42), Offset(68, 25),
        Offset(130, 25), Offset(150, 41), Offset(188, 45), Offset(194, 60),
      ]),
      fill: true,
    );
    _neon(
      canvas,
      _poly(const <Offset>[
        Offset(72, 29), Offset(126, 29), Offset(142, 41), Offset(68, 41),
      ]),
      width: 1.2,
    );
    _neon(canvas, _poly(const <Offset>[Offset(20, 43), Offset(24, 36), Offset(44, 36), Offset(48, 42)], close: false), width: 1.2);
    _wheel(canvas, 46, 60, 12);
    _wheel(canvas, 154, 60, 12);
  }

  void _bike(Canvas canvas) {
    _wheel(canvas, 48, 56, 18);
    _wheel(canvas, 152, 56, 18);
    _neon(canvas, _poly(const <Offset>[Offset(48, 56), Offset(86, 40), Offset(122, 42), Offset(152, 56)], close: false));
    _neon(canvas, _poly(const <Offset>[Offset(86, 40), Offset(96, 28), Offset(118, 29), Offset(124, 41)]), fill: true);
    _neon(canvas, _poly(const <Offset>[Offset(60, 34), Offset(88, 33), Offset(92, 38), Offset(64, 40)]), fill: true);
    _neon(canvas, _poly(const <Offset>[Offset(152, 56), Offset(138, 28), Offset(146, 22)], close: false));
    _neon(canvas, _poly(const <Offset>[Offset(100, 44), Offset(118, 44), Offset(116, 56), Offset(98, 56)]), width: 1.2);
  }

  void _boat(Canvas canvas) {
    _neon(
      canvas,
      _poly(const <Offset>[
        Offset(8, 46), Offset(178, 44), Offset(196, 32), Offset(176, 64),
        Offset(28, 64),
      ]),
      fill: true,
    );
    _neon(
      canvas,
      _poly(const <Offset>[Offset(66, 45), Offset(82, 28), Offset(128, 28), Offset(144, 44)]),
      fill: true,
    );
    _neon(canvas, _poly(const <Offset>[Offset(90, 32), Offset(122, 32), Offset(132, 42), Offset(84, 42)]), width: 1.2);
    final wave = Path()..moveTo(6, 70);
    for (var x = 6.0; x < 194; x += 24) {
      wave.quadraticBezierTo(x + 6, 65, x + 12, 70);
      wave.quadraticBezierTo(x + 18, 75, x + 24, 70);
    }
    _neon(canvas, wave, width: 1);
  }

  void _helicopter(Canvas canvas) {
    final body = Path()
      ..addOval(Rect.fromCenter(center: const Offset(88, 46), width: 84, height: 38));
    _neon(canvas, body, fill: true);
    _neon(canvas, _poly(const <Offset>[Offset(124, 42), Offset(184, 36), Offset(184, 42), Offset(124, 52)]), fill: true);
    _neon(canvas, Path()..addOval(Rect.fromCircle(center: const Offset(186, 38), radius: 8)), width: 1.2);
    _neon(canvas, _poly(const <Offset>[Offset(52, 44), Offset(66, 34), Offset(92, 34), Offset(92, 46), Offset(52, 48)]), width: 1.2);
    _neon(canvas, _poly(const <Offset>[Offset(88, 28), Offset(88, 18)], close: false));
    _neon(canvas, _poly(const <Offset>[Offset(24, 18), Offset(152, 18)], close: false));
    _neon(canvas, _poly(const <Offset>[Offset(50, 70), Offset(128, 70)], close: false));
    _neon(canvas, _poly(const <Offset>[Offset(70, 62), Offset(66, 70)], close: false), width: 1.2);
    _neon(canvas, _poly(const <Offset>[Offset(108, 62), Offset(112, 70)], close: false), width: 1.2);
  }

  @override
  bool shouldRepaint(covariant VehicleBlueprintPainter oldDelegate) =>
      oldDelegate.kind != kind || oldDelegate.color != color;
}
