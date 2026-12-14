import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart' hide Path;

import '../../app.dart';
import 'leonida_geometry.dart';

/// Detailed, screen-space vector base map for the Leonida guide.
class LeonidaAtlasPainter extends CustomPainter {
  const LeonidaAtlasPainter({
    required this.camera,
    required this.includeNorthFog,
    this.routeFrom,
    this.routeTo,
  });

  final MapCamera camera;
  final bool includeNorthFog;

  /// Optionale Neon-GPS-Route (Karten-Koordinaten 0..1000).
  final Offset? routeFrom;
  final Offset? routeTo;


  Offset _screen(double x, double y) => camera.latLngToScreenOffset(
        LatLng(-y * 0.08, x * 0.08),
      );

  Path _path(List<Offset> points, {bool close = false}) {
    final path = Path();
    if (points.isEmpty) return path;
    final first = _screen(points.first.dx, points.first.dy);
    path.moveTo(first.dx, first.dy);
    for (final point in points.skip(1)) {
      final screenPoint = _screen(point.dx, point.dy);
      path.lineTo(screenPoint.dx, screenPoint.dy);
    }
    if (close) path.close();
    return path;
  }

  void _line(Canvas canvas, List<Offset> points, Paint paint) {
    canvas.drawPath(_path(points), paint);
  }

  void _bridge(Canvas canvas, List<Offset> points) {
    _line(
      canvas,
      points,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 12
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round
        ..color = const Color(0xFF17272A),
    );
    _line(
      canvas,
      points,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 8
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round
        ..color = const Color(0xFF89968B),
    );
    _line(
      canvas,
      points,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.5
        ..strokeCap = StrokeCap.round
        ..color = const Color(0xFFE0B77A),
    );

    for (final point in points.skip(1).take(points.length - 2)) {
      final support = _screen(point.dx, point.dy);
      canvas.drawCircle(
        support,
        2.5,
        Paint()..color = const Color(0xFFBAC2B5).withValues(alpha: 0.75),
      );
    }
  }


  void _dashed(
    Canvas canvas,
    List<Offset> points,
    Paint paint, {
    double dash = 9,
    double gap = 6,
  }) {
    for (final metric in _path(points).computeMetrics()) {
      var distance = 0.0;
      while (distance < metric.length) {
        canvas.drawPath(
          metric.extractPath(distance, distance + dash),
          paint,
        );
        distance += dash + gap;
      }
    }
  }

  /// Stadtblöcke: Lücken zwischen den Rechtecken bilden das Straßennetz.
  void _drawCompassRose(Canvas canvas, Offset mapPosition) {
    final center = _screen(mapPosition.dx, mapPosition.dy);
    final radius = 23.0;
    canvas.drawCircle(
      center,
      radius,
      Paint()..color = const Color(0xCC0A1820),
    );
    canvas.drawCircle(
      center,
      radius,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.2
        ..color = const Color(0xFFB7CFBE).withValues(alpha: 0.7),
    );
    final rosePaint = Paint()
      ..strokeWidth = 1.4
      ..strokeCap = StrokeCap.round
      ..color = const Color(0xFFD8E1D2);
    canvas.drawLine(
      Offset(center.dx, center.dy - radius + 7),
      Offset(center.dx, center.dy + radius - 7),
      rosePaint,
    );
    canvas.drawLine(
      Offset(center.dx - radius + 7, center.dy),
      Offset(center.dx + radius - 7, center.dy),
      rosePaint,
    );
    final north = Path()
      ..moveTo(center.dx, center.dy - radius + 5)
      ..lineTo(center.dx - 5, center.dy + 1)
      ..lineTo(center.dx + 5, center.dy + 1)
      ..close();
    canvas.drawPath(north, Paint()..color = const Color(0xFFFF758E));
    final northLabel = TextPainter(
      text: const TextSpan(
        text: 'N',
        style: TextStyle(
          color: Color(0xFFE7F2EE),
          fontSize: 8,
          fontWeight: FontWeight.w900,
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    northLabel.paint(
      canvas,
      Offset(center.dx - northLabel.width / 2, center.dy - radius - 12),
    );
  }

  void _label(
    Canvas canvas,
    String text,
    Offset at, {
    double size = 12,
    bool major = false,
  }) {
    final painter = TextPainter(
      text: TextSpan(
        text: text.toUpperCase(),
        style: TextStyle(
          color: major
              ? const Color(0xFFE7F2EE)
              : const Color(0xFFB2C7C4).withValues(alpha: 0.84),
          fontSize: size,
          fontWeight: major ? FontWeight.w800 : FontWeight.w600,
          letterSpacing: major ? 1.5 : 1.1,
          shadows: const <Shadow>[
            Shadow(color: Color(0xFF040C13), offset: Offset(-1.2, -1.2)),
            Shadow(color: Color(0xFF040C13), offset: Offset(1.2, -1.2)),
            Shadow(color: Color(0xFF040C13), offset: Offset(-1.2, 1.2)),
            Shadow(color: Color(0xFF040C13), offset: Offset(1.2, 1.2)),
            Shadow(color: Color(0xE6040C13), blurRadius: 5),
          ],
        ),
      ),
      textDirection: TextDirection.ltr,
      maxLines: 1,
    )..layout();
    final position = _screen(at.dx, at.dy);
    painter.paint(
      canvas,
      Offset(position.dx - painter.width / 2, position.dy - painter.height / 2),
    );
  }

  /// Unterteilt Kanten und versetzt die Zwischenpunkte pseudo-zufällig,
  /// damit Küstenlinien fein gezackt statt geradlinig wirken.
  static List<Offset> _jag(
    List<Offset> pts, {
    required int seed,
    double amp = 4,
    double step = 14,
  }) {
    final rnd = math.Random(seed);
    final out = <Offset>[];
    for (var i = 0; i < pts.length; i++) {
      final a = pts[i];
      final b = pts[(i + 1) % pts.length];
      out.add(a);
      final delta = b - a;
      final len = delta.distance;
      final n = math.max(1, (len / step).round());
      if (len == 0) continue;
      final normal = Offset(-delta.dy / len, delta.dx / len);
      for (var k = 1; k < n; k++) {
        final t = k / n;
        final shift = (rnd.nextDouble() - 0.5) * 2 * amp;
        out.add(a + delta * t + normal * shift);
      }
    }
    return out;
  }

  static final List<Offset> _mainlandJ =
      _jag(LeonidaGeometry.mainland, seed: 3, amp: 5);
  static final List<Offset> _barrierNJ =
      _jag(LeonidaGeometry.barrierNorth, seed: 5, amp: 3.5, step: 11);
  static final List<Offset> _barrierSJ =
      _jag(LeonidaGeometry.barrierSouth, seed: 8, amp: 3, step: 11);
  static final List<Offset> _starfishJ =
      _jag(LeonidaGeometry.starfish, seed: 11, amp: 2, step: 9);
  static final List<List<Offset>> _keysJ = <List<Offset>>[
    for (var i = 0; i < LeonidaGeometry.keys.length; i++)
      _jag(LeonidaGeometry.keys[i], seed: 20 + i, amp: 2, step: 8),
  ];
  static final List<List<Offset>> _isletsJ = <List<Offset>>[
    for (var i = 0; i < LeonidaGeometry.islets.length; i++)
      _jag(LeonidaGeometry.islets[i], seed: 40 + i, amp: 1.5, step: 7),
  ];

  static const Color _water = Color(0xFF082233);

  Paint _stroke(double width, Color color, {StrokeCap cap = StrokeCap.round}) =>
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = width
        ..strokeCap = cap
        ..strokeJoin = StrokeJoin.round
        ..color = color;

  void _drawOceanDepth(Canvas canvas) {
    final contour = _stroke(1, const Color(0xFF4E8792).withValues(alpha: 0.2));
    for (var k = 0; k < 4; k++) {
      final points = <Offset>[
        for (var y = -500.0; y <= 1100.0; y += 100)
          Offset(
            850 + k * 42 + math.sin(y / 140 + k) * 18,
            y,
          ),
      ];
      _line(canvas, points, contour);
    }
    for (var k = 0; k < 2; k++) {
      final points = <Offset>[
        for (var x = -300.0; x <= 1300.0; x += 100)
          Offset(x, 1005 + k * 45 + math.sin(x / 120 + k) * 12),
      ];
      _line(canvas, points, contour);
    }
  }

  void _grid(
    Canvas canvas,
    Rect rect,
    double step,
    Paint paint, {
    bool vertical = true,
    bool horizontal = true,
  }) {
    if (vertical) {
      for (var x = rect.left; x <= rect.right; x += step) {
        _line(canvas, <Offset>[Offset(x, rect.top), Offset(x, rect.bottom)],
            paint);
      }
    }
    if (horizontal) {
      for (var y = rect.top; y <= rect.bottom; y += step) {
        _line(canvas, <Offset>[Offset(rect.left, y), Offset(rect.right, y)],
            paint);
      }
    }
  }

  void _drawMainlandDetails(Canvas canvas) {
    canvas.save();
    canvas.clipPath(_path(_mainlandJ, close: true));

    // Sumpf der Grassrivers
    final swampFill = Paint()..color = const Color(0xFF1E4A3C);
    final swampEdge = _stroke(1.2, const Color(0xFF58A07E).withValues(alpha: 0.5));
    for (final swamp in LeonidaGeometry.swamps) {
      final path = _path(_jag(swamp, seed: 61, amp: 6, step: 10), close: true);
      canvas.drawPath(path, swampFill);
      canvas.drawPath(path, swampEdge);
    }
    final reed = _stroke(1, const Color(0xFF79C79A).withValues(alpha: 0.5));
    final rnd = math.Random(99);
    for (final swamp in LeonidaGeometry.swamps) {
      final cx = swamp.map((p) => p.dx).reduce((a, b) => a + b) / swamp.length;
      final cy = swamp.map((p) => p.dy).reduce((a, b) => a + b) / swamp.length;
      for (var i = 0; i < 14; i++) {
        final p = Offset(cx + (rnd.nextDouble() - 0.5) * 80,
            cy + (rnd.nextDouble() - 0.5) * 60);
        _line(canvas, <Offset>[p, p + const Offset(0, -5)], reed);
        _line(canvas, <Offset>[p + const Offset(-3, 0), p + const Offset(3, 0)],
            reed);
      }
    }

    // Parks und Golfplatz in Ambrosia
    final park = Paint()..color = const Color(0xFF2F6B45).withValues(alpha: 0.8);
    for (final rect in const <Rect>[
      Rect.fromLTRB(190, 110, 270, 150),
      Rect.fromLTRB(330, 250, 392, 292),
      Rect.fromLTRB(135, 395, 195, 440),
    ]) {
      canvas.drawPath(
        _path(<Offset>[
          rect.topLeft,
          rect.topRight,
          rect.bottomRight,
          rect.bottomLeft,
        ], close: true),
        park,
      );
    }

    // Stadtraster: Downtown, Port Vice und Vororte von Ambrosia
    final urban = Paint()..color = const Color(0xFF2A3A3C);
    for (final rect in const <Rect>[
      Rect.fromLTRB(380, 372, 560, 580),
      Rect.fromLTRB(470, 585, 600, 730),
      Rect.fromLTRB(250, 205, 470, 345),
    ]) {
      canvas.drawPath(
        _path(<Offset>[
          rect.topLeft,
          rect.topRight,
          rect.bottomRight,
          rect.bottomLeft,
        ], close: true),
        urban,
      );
    }
    final street = _stroke(1.6, const Color(0xFF6F8C86).withValues(alpha: 0.75));
    _grid(canvas, const Rect.fromLTRB(380, 372, 560, 580), 18, street);
    _grid(canvas, const Rect.fromLTRB(470, 585, 600, 730), 24, street);
    _grid(
      canvas,
      const Rect.fromLTRB(250, 205, 470, 345),
      30,
      _stroke(1.2, const Color(0xFF6F8C86).withValues(alpha: 0.45)),
    );

    // Flüsse und Kanäle
    for (final river in LeonidaGeometry.rivers) {
      _line(canvas, river,
          _stroke(8, const Color(0xFF3A93A0).withValues(alpha: 0.45)));
      _line(canvas, river, _stroke(5, const Color(0xFF0F3547)));
    }
    canvas.restore();
  }

  void _drawBarrierDetails(Canvas canvas) {
    for (final entry in <(List<Offset>, Rect)>[
      (_barrierNJ, const Rect.fromLTRB(700, 50, 776, 580)),
      (_barrierSJ, const Rect.fromLTRB(676, 605, 752, 810)),
    ]) {
      canvas.save();
      canvas.clipPath(_path(entry.$1, close: true));
      final rect = entry.$2;
      final street = _stroke(1.4, const Color(0xFF8AA6A0).withValues(alpha: 0.6));
      _grid(canvas, rect, 14, street, vertical: false);
      _grid(canvas, rect, 26, street, horizontal: false);
      canvas.restore();
    }
  }

  void _drawPiers(Canvas canvas) {
    final casing = _stroke(7, const Color(0xFF1C2425), cap: StrokeCap.butt);
    final plank = _stroke(4, const Color(0xFF9A8763), cap: StrokeCap.butt);
    for (final pier in <List<Offset>>[
      ...LeonidaGeometry.piers,
      ...LeonidaGeometry.docks,
    ]) {
      _line(canvas, pier, casing);
      _line(canvas, pier, plank);
      final tip = _screen(pier.last.dx, pier.last.dy);
      canvas.drawRect(
        Rect.fromCenter(center: tip, width: 8, height: 8),
        Paint()..color = const Color(0xFFD7A15E),
      );
    }
  }

  void _drawKeysHighway(Canvas canvas) {
    final centers = <Offset>[
      for (final key in LeonidaGeometry.keys)
        Offset(
          key.map((p) => p.dx).reduce((a, b) => a + b) / key.length,
          key.map((p) => p.dy).reduce((a, b) => a + b) / key.length,
        ),
    ];
    final road = <Offset>[const Offset(560, 842), ...centers];
    _dashed(canvas, road, _stroke(3, const Color(0xFFE0B77A).withValues(alpha: 0.9)),
        dash: 7, gap: 4);
  }

  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawRect(Offset.zero & size, Paint()..color = _water);
    _drawOceanDepth(canvas);

    final lands = <List<Offset>>[
      _mainlandJ,
      _barrierNJ,
      _barrierSJ,
      _starfishJ,
      ..._keysJ,
      ..._isletsJ,
    ];
    final paths = <Path>[for (final l in lands) _path(l, close: true)];

    // Flachwasser-Verläufe (Tiefenlinien) rund um jede Küste
    final shallow = <(double, double)>[
      (54, 0.07),
      (38, 0.10),
      (24, 0.14),
      (13, 0.2),
    ];
    for (final band in shallow) {
      final paint = _stroke(
        band.$1,
        const Color(0xFF2E9CAA).withValues(alpha: band.$2),
      );
      for (final path in paths) {
        canvas.drawPath(path, paint);
      }
    }
    // goldener Sandstrand
    final sand = _stroke(9, const Color(0xFFE2C98A).withValues(alpha: 0.95));
    for (final path in paths) {
      canvas.drawPath(path, sand);
    }

    for (var i = 0; i < paths.length; i++) {
      final fill = i == 0
          ? const Color(0xFF27403A)
          : i == 1 || i == 2
              ? const Color(0xFF304A41)
              : const Color(0xFF2F5240);
      canvas.drawPath(paths[i], Paint()..color = fill);
    }
    // Schaumkante
    final foam = _stroke(1.6, const Color(0xFFBFE7E2).withValues(alpha: 0.8));
    for (final path in paths) {
      canvas.drawPath(path, foam);
    }

    _drawMainlandDetails(canvas);
    _drawBarrierDetails(canvas);

    // Kanal um Starfish Island
    canvas.drawPath(
      _path(_starfishJ, close: true),
      _stroke(10, _water.withValues(alpha: 0.85)),
    );
    canvas.drawPath(paths[3], Paint()..color = const Color(0xFF365A44));
    canvas.drawPath(paths[3], foam);

    // Straßennetz
    final casing = _stroke(7, const Color(0xFF182A2B));
    final highway = _stroke(3.2, const Color(0xFFE0B77A).withValues(alpha: 0.92));
    final mainRoad = _stroke(2, const Color(0xFFB9C5B2).withValues(alpha: 0.8));
    for (final road in LeonidaGeometry.mainRoads) {
      _line(canvas, road, _stroke(5, const Color(0xFF182A2B)));
      _line(canvas, road, mainRoad);
    }
    for (final road in LeonidaGeometry.highways) {
      _line(canvas, road, casing);
      _line(canvas, road, highway);
    }
    _drawKeysHighway(canvas);
    _drawPiers(canvas);
    for (final bridge in LeonidaGeometry.bridges) {
      _bridge(canvas, bridge);
    }

    _drawCompassRose(canvas, const Offset(905, 585));

    _label(canvas, 'Vice Beach', const Offset(850, 170), size: 14, major: true);
    _label(canvas, 'Ocean Drive', const Offset(852, 430), size: 11, major: true);
    _label(canvas, 'Downtown Vice', const Offset(440, 470), size: 12, major: true);
    _label(canvas, 'Port Vice', const Offset(660, 715), size: 12, major: true);
    _label(canvas, 'Grassrivers', const Offset(300, 745), size: 12, major: true);
    _label(canvas, 'Ambrosia', const Offset(285, 190), size: 12, major: true);
    _label(canvas, 'Leonida Keys', const Offset(330, 1000), size: 11, major: true);
    _label(canvas, 'STARFISH ISLAND', const Offset(627, 530), size: 8);
    _label(canvas, 'BISCAYNE BAY', const Offset(655, 335), size: 8);
    _label(canvas, 'ATLANTIC OCEAN', const Offset(915, 330), size: 9);
    _label(canvas, 'GULF OF LEONIDA', const Offset(240, 915), size: 8);

    if (includeNorthFog) {
      final fog = Path()
        ..addRect(
          Rect.fromPoints(_screen(25, 25), _screen(975, 420)),
        );
      canvas.drawPath(
        fog,
        Paint()..color = PalmGridTheme.scaffoldBg.withValues(alpha: 0.5),
      );
    }

    final from = routeFrom;
    final to = routeTo;
    if (from != null && to != null) _drawRoute(canvas, from, to);
  }

  void _drawRoute(Canvas canvas, Offset from, Offset to) {
    final a = _screen(from.dx, from.dy);
    final b = _screen(to.dx, to.dy);
    final delta = b - a;
    if (delta.distance < 2) return;
    final mid = Offset.lerp(a, b, 0.5)!;
    final normal = Offset(-delta.dy, delta.dx) / delta.distance;
    final control = mid + normal * (delta.distance * 0.12);
    final path = Path()
      ..moveTo(a.dx, a.dy)
      ..quadraticBezierTo(control.dx, control.dy, b.dx, b.dy);

    const neon = Color(0xFF00F0FF);
    canvas.drawPath(path, _stroke(14, neon.withValues(alpha: 0.18)));
    canvas.drawPath(path, _stroke(7, neon.withValues(alpha: 0.28)));

    final dashed = Path();
    for (final metric in path.computeMetrics()) {
      var d = 0.0;
      while (d < metric.length) {
        dashed.addPath(metric.extractPath(d, d + 14), Offset.zero);
        d += 24;
      }
    }
    canvas.drawPath(dashed, _stroke(3.2, neon));

    canvas.drawCircle(a, 9, Paint()..color = neon.withValues(alpha: 0.25));
    canvas.drawCircle(a, 5, Paint()..color = Colors.white);
    canvas.drawCircle(b, 11, Paint()..color = const Color(0xFFFF4FA3).withValues(alpha: 0.3));
  }

  @override
  bool shouldRepaint(covariant LeonidaAtlasPainter oldDelegate) =>
      oldDelegate.camera != camera ||
      oldDelegate.includeNorthFog != includeNorthFog ||
      oldDelegate.routeFrom != routeFrom ||
      oldDelegate.routeTo != routeTo;
}

