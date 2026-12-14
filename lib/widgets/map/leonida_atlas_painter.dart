import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../../app.dart';
import 'atlas_projection.dart';
import 'leonida_geometry.dart';

/// Render-Modi der Leonida-Karte (1-Tap-Stilwechsel).
enum AtlasStyle { gtaClassic, neonBlueprint, nightSatellite }

/// Vollständige Farbpalette eines [AtlasStyle].
class AtlasPalette {
  const AtlasPalette({
    required this.water,
    required this.contour,
    required this.shallow,
    required this.sand,
    required this.foam,
    required this.mainland,
    required this.barrier,
    required this.keys,
    required this.starfish,
    required this.swamp,
    required this.swampEdge,
    required this.reed,
    required this.park,
    required this.urban,
    required this.street,
    required this.barrierStreet,
    required this.river,
    required this.riverCore,
    required this.casing,
    required this.highway,
    required this.mainRoad,
    required this.bridge,
    required this.pier,
    required this.label,
    required this.labelMinor,
    required this.labelShadow,
    required this.compassAccent,
    required this.routeLine,
    required this.routeTarget,
  });

  final Color water;
  final Color contour;
  final Color shallow;
  final Color sand;
  final Color foam;
  final Color mainland;
  final Color barrier;
  final Color keys;
  final Color starfish;
  final Color swamp;
  final Color swampEdge;
  final Color reed;
  final Color park;
  final Color urban;
  final Color street;
  final Color barrierStreet;
  final Color river;
  final Color riverCore;
  final Color casing;
  final Color highway;
  final Color mainRoad;
  final Color bridge;
  final Color pier;
  final Color label;
  final Color labelMinor;
  final Color labelShadow;
  final Color compassAccent;
  final Color routeLine;
  final Color routeTarget;

  static const AtlasPalette gtaClassic = AtlasPalette(
    water: Color(0xFF082233),
    contour: Color(0xFF4E8792),
    shallow: Color(0xFF2E9CAA),
    sand: Color(0xFFE2C98A),
    foam: Color(0xFFBFE7E2),
    mainland: Color(0xFF27403A),
    barrier: Color(0xFF304A41),
    keys: Color(0xFF2F5240),
    starfish: Color(0xFF365A44),
    swamp: Color(0xFF1E4A3C),
    swampEdge: Color(0xFF58A07E),
    reed: Color(0xFF79C79A),
    park: Color(0xFF2F6B45),
    urban: Color(0xFF2A3A3C),
    street: Color(0xFF6F8C86),
    barrierStreet: Color(0xFF8AA6A0),
    river: Color(0xFF3A93A0),
    riverCore: Color(0xFF0F3547),
    casing: Color(0xFF182A2B),
    highway: Color(0xFFE0B77A),
    mainRoad: Color(0xFFB9C5B2),
    bridge: Color(0xFF89968B),
    pier: Color(0xFF9A8763),
    label: Color(0xFFE7F2EE),
    labelMinor: Color(0xFFB2C7C4),
    labelShadow: Color(0xFF040C13),
    compassAccent: Color(0xFFFF758E),
    routeLine: Color(0xFF00F0FF),
    routeTarget: Color(0xFFFF4FA3),
  );

  static const AtlasPalette neonBlueprint = AtlasPalette(
    water: Color(0xFF06122E),
    contour: Color(0xFF3D6DFF),
    shallow: Color(0xFF2F7BFF),
    sand: Color(0xFF00E5FF),
    foam: Color(0xFF7FDBFF),
    mainland: Color(0xFF0B1F4D),
    barrier: Color(0xFF0E2A63),
    keys: Color(0xFF0D2B5E),
    starfish: Color(0xFF123578),
    swamp: Color(0xFF14397A),
    swampEdge: Color(0xFF4DA3FF),
    reed: Color(0xFF6CC4FF),
    park: Color(0xFF0F3C8A),
    urban: Color(0xFF0A2457),
    street: Color(0xFF3F7DFF),
    barrierStreet: Color(0xFF4F8CFF),
    river: Color(0xFF00B8FF),
    riverCore: Color(0xFF04163A),
    casing: Color(0xFF041032),
    highway: Color(0xFFFF2BD6),
    mainRoad: Color(0xFF00E5FF),
    bridge: Color(0xFF8FB8FF),
    pier: Color(0xFFFFD84D),
    label: Color(0xFFD6F4FF),
    labelMinor: Color(0xFF8CC8FF),
    labelShadow: Color(0xFF020818),
    compassAccent: Color(0xFFFF2BD6),
    routeLine: Color(0xFFFFE600),
    routeTarget: Color(0xFFFF2BD6),
  );

  static const AtlasPalette nightSatellite = AtlasPalette(
    water: Color(0xFF02070D),
    contour: Color(0xFF1F3A44),
    shallow: Color(0xFF14505A),
    sand: Color(0xFF6B6048),
    foam: Color(0xFF5C7C80),
    mainland: Color(0xFF111A14),
    barrier: Color(0xFF151F18),
    keys: Color(0xFF16231A),
    starfish: Color(0xFF1B2B1F),
    swamp: Color(0xFF0B1F18),
    swampEdge: Color(0xFF2E5A47),
    reed: Color(0xFF3F7A5C),
    park: Color(0xFF123320),
    urban: Color(0xFF3A2F18),
    street: Color(0xFFFFB347),
    barrierStreet: Color(0xFFFFA726),
    river: Color(0xFF1B5E6B),
    riverCore: Color(0xFF040E14),
    casing: Color(0xFF050A0A),
    highway: Color(0xFFFFC857),
    mainRoad: Color(0xFFFFE9B0),
    bridge: Color(0xFF8A8F96),
    pier: Color(0xFFB59A62),
    label: Color(0xFFF2E9D0),
    labelMinor: Color(0xFFB7AE94),
    labelShadow: Color(0xFF000000),
    compassAccent: Color(0xFFFF6B6B),
    routeLine: Color(0xFF7CFFB2),
    routeTarget: Color(0xFFFF6B6B),
  );

  static AtlasPalette of(AtlasStyle style) => switch (style) {
        AtlasStyle.gtaClassic => gtaClassic,
        AtlasStyle.neonBlueprint => neonBlueprint,
        AtlasStyle.nightSatellite => nightSatellite,
      };
}

/// Detailed, screen-space vector base map for the Leonida guide.
class LeonidaAtlasPainter extends CustomPainter {
  LeonidaAtlasPainter({
    required this.transform,
    required this.includeNorthFog,
    this.style = AtlasStyle.gtaClassic,
    this.routeFrom,
    this.routeTo,
    this.routeStops = const <Offset>[],
  }) : super(repaint: transform);

  /// Gemeinsame Kamera-Matrix (1200 x 1200-Weltraum) des InteractiveViewer.
  final TransformationController transform;
  AtlasProjection _proj = AtlasProjection(Matrix4.identity());
  final bool includeNorthFog;
  final AtlasStyle style;

  AtlasPalette get _p => AtlasPalette.of(style);

  /// Optionale Neon-GPS-Route (Karten-Koordinaten 0..1000).
  final Offset? routeFrom;
  final Offset? routeTo;
  final List<Offset> routeStops;
  final Paint _routeGlowPaint = Paint()
    ..style = PaintingStyle.stroke
    ..strokeWidth = 14
    ..strokeCap = StrokeCap.round
    ..strokeJoin = StrokeJoin.round;
  final Paint _routeLinePaint = Paint()
    ..style = PaintingStyle.stroke
    ..strokeWidth = 3
    ..strokeCap = StrokeCap.round
    ..strokeJoin = StrokeJoin.round;


  Offset _screen(double x, double y) => _proj.project(x, y);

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
        ..color = _p.casing,
    );
    _line(
      canvas,
      points,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 8
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round
        ..color = _p.bridge,
    );
    _line(
      canvas,
      points,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.5
        ..strokeCap = StrokeCap.round
        ..color = _p.highway,
    );

    for (final point in points.skip(1).take(points.length - 2)) {
      final support = _screen(point.dx, point.dy);
      canvas.drawCircle(
        support,
        2.5,
        Paint()..color = _p.bridge.withValues(alpha: 0.75),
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
    var phase = 0.0;
    for (var i = 1; i < points.length; i++) {
      final a = _screen(points[i - 1].dx, points[i - 1].dy);
      final b = _screen(points[i].dx, points[i].dy);
      final length = (b - a).distance;
      if (length == 0) continue;
      var position = 0.0;
      while (position < length) {
        final drawing = phase < dash;
        final remaining = (drawing ? dash : dash + gap) - phase;
        final end = math.min(length, position + remaining);
        if (end <= position) {
          phase = drawing ? dash : 0;
          continue;
        }
        if (drawing) {
          canvas.drawLine(Offset.lerp(a, b, position / length)!,
              Offset.lerp(a, b, end / length)!, paint);
        }
        phase = (phase + end - position) % (dash + gap);
        position = end;
      }
    }
  }

  void _label(
    Canvas canvas,
    List<Rect> placed,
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
              ? _p.label
              : _p.labelMinor.withValues(alpha: 0.84),
          fontSize: size,
          fontWeight: major ? FontWeight.w800 : FontWeight.w600,
          letterSpacing: major ? 1.5 : 1.1,
          shadows: <Shadow>[
            Shadow(color: _p.labelShadow, offset: const Offset(-1.2, -1.2)),
            Shadow(color: _p.labelShadow, offset: const Offset(1.2, -1.2)),
            Shadow(color: _p.labelShadow, offset: const Offset(-1.2, 1.2)),
            Shadow(color: _p.labelShadow, offset: const Offset(1.2, 1.2)),
            Shadow(
                color: _p.labelShadow.withValues(alpha: 0.9), blurRadius: 5),
          ],
        ),
      ),
      textDirection: TextDirection.ltr,
      maxLines: 1,
    )..layout();
    final position = _screen(at.dx, at.dy);
    final box = Rect.fromCenter(
      center: position,
      width: painter.width + 6,
      height: painter.height + 4,
    );
    // Überlappende Beschriftungen entfallen (größere Namen werden zuerst gesetzt).
    if (placed.any(box.overlaps)) return;
    placed.add(box);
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
  static final List<List<Offset>> _swampsJ = [
    for (final swamp in LeonidaGeometry.swamps)
      _jag(swamp, seed: 61, amp: 6, step: 10),
  ];
  static final List<List<Offset>> _lands = [
    _mainlandJ, _barrierNJ, _barrierSJ, _starfishJ, ..._keysJ, ..._isletsJ,
  ];
  static final List<List<Offset>> _oceanContours = [
    for (var k = 0; k < 4; k++)
      [for (var y = -500.0; y <= 1100.0; y += 100)
        Offset(850 + k * 42 + math.sin(y / 140 + k) * 18, y)],
    for (var k = 0; k < 2; k++)
      [for (var x = -300.0; x <= 1300.0; x += 100)
        Offset(x, 1005 + k * 45 + math.sin(x / 120 + k) * 12)],
  ];
  static final List<Offset> _keysRoad = [
    const Offset(560, 842),
    for (final key in LeonidaGeometry.keys)
      Offset(
        key.map((p) => p.dx).reduce((a, b) => a + b) / key.length,
        key.map((p) => p.dy).reduce((a, b) => a + b) / key.length,
      ),
  ];

  Paint _stroke(double width, Color color, {StrokeCap cap = StrokeCap.round}) =>
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = width
        ..strokeCap = cap
        ..strokeJoin = StrokeJoin.round
        ..color = color;

  void _drawOceanDepth(Canvas canvas) {
    final contour = _stroke(1, _p.contour.withValues(alpha: 0.2));
    for (final points in _oceanContours) {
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
        canvas.drawLine(_screen(x, rect.top), _screen(x, rect.bottom), paint);
      }
    }
    if (horizontal) {
      for (var y = rect.top; y <= rect.bottom; y += step) {
        canvas.drawLine(_screen(rect.left, y), _screen(rect.right, y), paint);
      }
    }
  }

  void _drawMainlandDetails(Canvas canvas) {
    canvas.save();
    canvas.clipPath(_path(_mainlandJ, close: true));

    // Sumpf der Grassrivers
    final swampFill = Paint()..color = _p.swamp;
    final swampEdge = _stroke(1.2, _p.swampEdge.withValues(alpha: 0.5));
    for (final swamp in _swampsJ) {
      final path = _path(swamp, close: true);
      canvas.drawPath(path, swampFill);
      canvas.drawPath(path, swampEdge);
    }
    final reed = _stroke(1, _p.reed.withValues(alpha: 0.5));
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
    final park = Paint()..color = _p.park.withValues(alpha: 0.8);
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
    final urban = Paint()..color = _p.urban;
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
    final street = _stroke(1.6, _p.street.withValues(alpha: 0.75));
    _grid(canvas, const Rect.fromLTRB(380, 372, 560, 580), 18, street);
    _grid(canvas, const Rect.fromLTRB(470, 585, 600, 730), 24, street);
    _grid(
      canvas,
      const Rect.fromLTRB(250, 205, 470, 345),
      30,
      _stroke(1.2, _p.street.withValues(alpha: 0.45)),
    );

    // Flüsse und Kanäle
    for (final river in LeonidaGeometry.rivers) {
      _line(canvas, river,
          _stroke(8, _p.river.withValues(alpha: 0.45)));
      _line(canvas, river, _stroke(5, _p.riverCore));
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
      final street = _stroke(1.4, _p.barrierStreet.withValues(alpha: 0.6));
      _grid(canvas, rect, 14, street, vertical: false);
      _grid(canvas, rect, 26, street, horizontal: false);
      canvas.restore();
    }
  }

  void _drawPiers(Canvas canvas) {
    final casing = _stroke(7, _p.casing, cap: StrokeCap.butt);
    final plank = _stroke(4, _p.pier, cap: StrokeCap.butt);
    for (final pier in <List<Offset>>[
      ...LeonidaGeometry.piers,
      ...LeonidaGeometry.docks,
    ]) {
      _line(canvas, pier, casing);
      _line(canvas, pier, plank);
      final tip = _screen(pier.last.dx, pier.last.dy);
      canvas.drawRect(
        Rect.fromCenter(center: tip, width: 8, height: 8),
        Paint()..color = _p.pier,
      );
    }
  }

  void _drawKeysHighway(Canvas canvas) {
    _dashed(canvas, _keysRoad, _stroke(3, _p.highway.withValues(alpha: 0.9)),
        dash: 7, gap: 4);
  }

  @override
  void paint(Canvas canvas, Size size) {
    _proj = AtlasProjection(transform.value);
    canvas.drawRect(Offset.zero & size, Paint()..color = _p.water);
    _drawOceanDepth(canvas);

    final paths = <Path>[for (final land in _lands) _path(land, close: true)];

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
        _p.shallow.withValues(alpha: band.$2),
      );
      for (final path in paths) {
        canvas.drawPath(path, paint);
      }
    }
    // goldener Sandstrand
    final sand = _stroke(9, _p.sand.withValues(alpha: 0.95));
    for (final path in paths) {
      canvas.drawPath(path, sand);
    }

    for (var i = 0; i < paths.length; i++) {
      final fill = i == 0
          ? _p.mainland
          : i == 1 || i == 2
              ? _p.barrier
              : _p.keys;
      canvas.drawPath(paths[i], Paint()..color = fill);
    }
    // Schaumkante
    final foam = _stroke(1.6, _p.foam.withValues(alpha: 0.8));
    for (final path in paths) {
      canvas.drawPath(path, foam);
    }

    _drawMainlandDetails(canvas);
    _drawBarrierDetails(canvas);

    // Kanal um Starfish Island
    canvas.drawPath(
      _path(_starfishJ, close: true),
      _stroke(10, _p.water.withValues(alpha: 0.85)),
    );
    canvas.drawPath(paths[3], Paint()..color = _p.starfish);
    canvas.drawPath(paths[3], foam);

    // Straßennetz
    final casing = _stroke(7, _p.casing);
    final highway = _stroke(3.2, _p.highway.withValues(alpha: 0.92));
    final mainRoad = _stroke(2, _p.mainRoad.withValues(alpha: 0.8));
    for (final road in LeonidaGeometry.mainRoads) {
      _line(canvas, road, _stroke(5, _p.casing));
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

    final placed = <Rect>[];
    _label(canvas, placed, 'Vice Beach', const Offset(865, 205), size: 14, major: true);
    _label(canvas, placed, 'Ocean Drive', const Offset(852, 430), size: 11, major: true);
    _label(canvas, placed, 'Downtown Vice', const Offset(420, 440), size: 12, major: true);
    _label(canvas, placed, 'Port Vice', const Offset(700, 785), size: 12, major: true);
    _label(canvas, placed, 'Grassrivers', const Offset(300, 745), size: 12, major: true);
    _label(canvas, placed, 'Ambrosia', const Offset(270, 245), size: 12, major: true);
    _label(canvas, placed, 'Leonida Keys', const Offset(330, 1000), size: 11, major: true);
    _label(canvas, placed, 'STARFISH ISLAND', const Offset(627, 520), size: 8);
    _label(canvas, placed, 'BISCAYNE BAY', const Offset(655, 335), size: 8);
    _label(canvas, placed, 'ATLANTIK', const Offset(915, 330), size: 9);
    _label(canvas, placed, 'GOLF VON LEONIDA', const Offset(240, 915), size: 8);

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

    if (routeStops.isNotEmpty) {
      _drawMultiStopRoute(
        canvas,
        routeFrom ?? const Offset(500, 500),
        routeStops,
      );
    } else {
      final from = routeFrom;
      final to = routeTo;
      if (from != null && to != null) _drawRoute(canvas, from, to);
    }
  }

  void _drawMultiStopRoute(
    Canvas canvas,
    Offset from,
    List<Offset> stops,
  ) {
    final path = Path();
    final start = _screen(from.dx, from.dy);
    path.moveTo(start.dx, start.dy);
    for (final stop in stops) {
      final point = _screen(stop.dx, stop.dy);
      path.lineTo(point.dx, point.dy);
    }
    _routeGlowPaint.color = _p.routeLine.withValues(alpha: 0.3);
    canvas.drawPath(path, _routeGlowPaint);
    _routeLinePaint.color = _p.routeLine;
    canvas.drawPath(path, _routeLinePaint);
    canvas.drawCircle(start, 5, Paint()..color = Colors.white);
    final end = _screen(stops.last.dx, stops.last.dy);
    canvas.drawCircle(
      end,
      10,
      Paint()..color = _p.routeTarget.withValues(alpha: 0.34),
    );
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

    final neon = _p.routeLine;
    canvas.drawPath(path, _stroke(14, neon.withValues(alpha: 0.18)));
    canvas.drawPath(path, _stroke(7, neon.withValues(alpha: 0.28)));

    canvas.drawPath(path, _stroke(3.2, neon));

    canvas.drawCircle(a, 9, Paint()..color = neon.withValues(alpha: 0.25));
    canvas.drawCircle(a, 5, Paint()..color = Colors.white);
    canvas.drawCircle(b, 11, Paint()..color = _p.routeTarget.withValues(alpha: 0.3));
  }

  @override
  bool shouldRepaint(covariant LeonidaAtlasPainter oldDelegate) =>
      oldDelegate.transform != transform ||
      oldDelegate.includeNorthFog != includeNorthFog ||
      oldDelegate.style != style ||
      oldDelegate.routeFrom != routeFrom ||
      oldDelegate.routeTo != routeTo ||
      !listEquals(oldDelegate.routeStops, routeStops);
}

