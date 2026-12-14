import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart' hide Path;

import '../../app.dart';

/// Detailed, screen-space vector base map for the Leonida guide.
class LeonidaAtlasPainter extends CustomPainter {
  const LeonidaAtlasPainter({
    required this.camera,
    required this.includeNorthFog,
  });

  final MapCamera camera;
  final bool includeNorthFog;

  static const List<Offset> _mainland = <Offset>[
    Offset(105, 920),
    Offset(260, 900),
    Offset(390, 935),
    Offset(555, 890),
    Offset(690, 905),
    Offset(795, 840),
    Offset(855, 720),
    Offset(900, 590),
    Offset(920, 465),
    Offset(895, 340),
    Offset(830, 230),
    Offset(720, 155),
    Offset(590, 110),
    Offset(450, 125),
    Offset(330, 175),
    Offset(225, 260),
    Offset(155, 385),
    Offset(105, 545),
    Offset(85, 715),
  ];

  static const List<Offset> _starfishIsland = <Offset>[
    Offset(790, 345), Offset(840, 328), Offset(890, 350), Offset(892, 395),
    Offset(850, 412), Offset(800, 398),
  ];

  static const List<Offset> _keysIsland = <Offset>[
    Offset(805, 830), Offset(840, 812), Offset(880, 822), Offset(925, 850),
    Offset(945, 885), Offset(925, 912), Offset(880, 905), Offset(840, 890),
    Offset(812, 862),
  ];

  static const Color _waterDeep = Color(0xFF0B2433);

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

  void _land(Canvas canvas, List<Offset> points, Paint fill, Paint coast) {
    final landPath = _path(points, close: true);
    canvas.drawPath(landPath, fill);
    canvas.drawPath(landPath, coast);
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
  void _blocks(
    Canvas canvas,
    Rect area,
    int cols,
    int rows,
    Path clip, {
    int seed = 1,
    double gap = 0.22,
    List<Color> palette = const <Color>[
      Color(0xFF334F4B),
      Color(0xFF2E4B49),
      Color(0xFF3A5652),
    ],
    double parkChance = 0.1,
    double emptyChance = 0,
  }) {
    final topLeft = _screen(area.left, area.top);
    final bottomRight = _screen(area.right, area.bottom);
    final cellW = (bottomRight.dx - topLeft.dx).abs() / cols;
    final cellH = (bottomRight.dy - topLeft.dy).abs() / rows;
    if (cellW < 1.5 || cellH < 1.5) return;
    final detailed = cellW > 4 && cellH > 4;
    final paths = <Color, Path>{};
    const parkColor = Color(0xFF2F5C41);
    for (var r = 0; r < rows; r++) {
      for (var c = 0; c < cols; c++) {
        final hash = ((c * 73856093) ^ (r * 19349663) ^ (seed * 83492791)) &
            0x7fffffff;
        final roll = (hash % 1000) / 1000;
        if (roll < emptyChance) continue;
        final color = roll < emptyChance + parkChance
            ? parkColor
            : palette[hash % palette.length];
        final rect = detailed
            ? Rect.fromLTWH(
                topLeft.dx + c * cellW + cellW * gap / 2,
                topLeft.dy + r * cellH + cellH * gap / 2,
                cellW * (1 - gap),
                cellH * (1 - gap),
              )
            : Rect.fromLTWH(
                topLeft.dx + c * cellW,
                topLeft.dy + r * cellH,
                cellW,
                cellH,
              );
        paths.putIfAbsent(color, Path.new).addRRect(
              RRect.fromRectAndRadius(
                rect,
                Radius.circular(detailed ? 1.5 : 0),
              ),
            );
      }
    }
    canvas.save();
    canvas.clipPath(clip);
    paths.forEach((color, path) => canvas.drawPath(path, Paint()..color = color));
    canvas.restore();
  }

  void _drawIslets(Canvas canvas, Paint fill, Paint coast) {
    const islets = <List<Offset>>[
      <Offset>[Offset(40, 200), Offset(72, 184), Offset(98, 212), Offset(76, 242)],
      <Offset>[Offset(945, 110), Offset(975, 98), Offset(992, 128), Offset(962, 142)],
      <Offset>[Offset(30, 870), Offset(62, 855), Offset(82, 884), Offset(50, 905)],
      <Offset>[Offset(488, 962), Offset(528, 950), Offset(556, 975), Offset(512, 990)],
      <Offset>[Offset(955, 690), Offset(982, 676), Offset(995, 706), Offset(968, 722)],
    ];
    for (final islet in islets) {
      _land(canvas, islet, fill, coast);
    }
  }

  void _drawDepthLines(Canvas canvas) {
    const center = Offset(500, 520);
    final linePaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1
      ..color = const Color(0xFF6FB6C4).withValues(alpha: 0.2);
    const depths = <(double, String)>[(1.06, '-10 m'), (1.13, '-40 m'), (1.22, '-120 m')];
    for (final (scale, label) in depths) {
      final ring = <Offset>[
        for (final point in _mainland)
          Offset(
            center.dx + (point.dx - center.dx) * scale,
            center.dy + (point.dy - center.dy) * scale,
          ),
        Offset(
          center.dx + (_mainland.first.dx - center.dx) * scale,
          center.dy + (_mainland.first.dy - center.dy) * scale,
        ),
      ];
      _dashed(canvas, ring, linePaint, dash: 12, gap: 8);
      _label(
        canvas,
        label,
        Offset(center.dx + (150 - center.dx) * scale, center.dy + (700 - center.dy) * scale),
        size: 7,
      );
    }
  }

  void _drawCityNetwork(Canvas canvas) {
    final mainlandClip = _path(_mainland, close: true);
    final starfishClip = _path(_starfishIsland, close: true);
    final keysClip = _path(_keysIsland, close: true);

    // Downtown Vice: dichte Wolkenkratzer-Blöcke mit Diagonal-Avenue.
    _blocks(canvas, const Rect.fromLTRB(615, 350, 800, 475), 10, 7, mainlandClip,
        seed: 3, parkChance: 0.05,
        palette: const <Color>[Color(0xFF3B5C58), Color(0xFF35524F), Color(0xFF446663)]);
    // Vice Beach + Ocean Drive
    _blocks(canvas, const Rect.fromLTRB(560, 165, 780, 255), 11, 5, mainlandClip, seed: 5);
    _blocks(canvas, const Rect.fromLTRB(720, 245, 870, 335), 8, 5, mainlandClip,
        seed: 7, parkChance: 0.04);
    // Port Vice: Containerhof
    _blocks(canvas, const Rect.fromLTRB(765, 485, 885, 645), 8, 9, mainlandClip,
        seed: 11, gap: 0.3, parkChance: 0,
        palette: const <Color>[Color(0xFF5A4A3A), Color(0xFF4E5A55), Color(0xFF6A5642)]);
    // Ambrosia & Grassrivers: lockere Vorstadt / Sumpf
    _blocks(canvas, const Rect.fromLTRB(230, 325, 430, 525), 10, 10, mainlandClip,
        seed: 13, gap: 0.4, parkChance: 0.18, emptyChance: 0.12);
    _blocks(canvas, const Rect.fromLTRB(270, 595, 530, 805), 11, 10, mainlandClip,
        seed: 17, gap: 0.45, parkChance: 0.3, emptyChance: 0.2);
    // Inseln
    _blocks(canvas, const Rect.fromLTRB(790, 330, 892, 412), 6, 4, starfishClip,
        seed: 19, gap: 0.35, parkChance: 0.2,
        palette: const <Color>[Color(0xFF4C5E57), Color(0xFF3F5750)]);
    _blocks(canvas, const Rect.fromLTRB(805, 812, 945, 912), 7, 4, keysClip,
        seed: 23, gap: 0.4, parkChance: 0.15);

    // Diagonale Avenue durch Downtown
    final avenue = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.4
      ..color = const Color(0xFFB9C5B2).withValues(alpha: 0.7);
    _line(canvas, const <Offset>[Offset(615, 470), Offset(700, 410), Offset(800, 355)], avenue);

    // Flüsse im Sumpfland
    final river = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3.2
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..color = const Color(0xFF1B5568).withValues(alpha: 0.9);
    _line(canvas, const <Offset>[
      Offset(290, 640), Offset(340, 668), Offset(395, 660), Offset(440, 700),
      Offset(490, 735), Offset(520, 790),
    ], river);
    _line(canvas, const <Offset>[
      Offset(300, 760), Offset(350, 735), Offset(405, 748), Offset(450, 790),
    ], river);
  }

  void _drawPromenade(Canvas canvas) {
    final promenade = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.6
      ..strokeCap = StrokeCap.round
      ..color = const Color(0xFFFF8AD6).withValues(alpha: 0.8);
    final palms = Paint()..color = const Color(0xFF6BFF9E).withValues(alpha: 0.75);
    const east = <Offset>[
      Offset(845, 720), Offset(888, 590), Offset(908, 465), Offset(884, 345),
      Offset(822, 238), Offset(722, 178),
    ];
    const north = <Offset>[
      Offset(722, 178), Offset(592, 133), Offset(452, 148), Offset(335, 198),
    ];
    _dashed(canvas, east, promenade, dash: 10, gap: 5);
    _dashed(canvas, north, promenade, dash: 10, gap: 5);
    for (final point in <Offset>[
      const Offset(900, 530), const Offset(905, 410), const Offset(868, 300),
      const Offset(790, 205), const Offset(660, 150), const Offset(520, 140),
      const Offset(400, 165),
    ]) {
      canvas.drawCircle(_screen(point.dx, point.dy), 3, palms);
    }
  }

  void _drawExtraHighways(Canvas canvas, Paint casing, Paint highway) {
    const coastal = <List<Offset>>[
      <Offset>[
        Offset(150, 870), Offset(330, 880), Offset(480, 858), Offset(620, 848),
        Offset(760, 800), Offset(830, 705), Offset(868, 590),
      ],
      <Offset>[
        Offset(135, 700), Offset(160, 560), Offset(205, 430), Offset(270, 310),
        Offset(380, 225), Offset(520, 190), Offset(660, 205),
      ],
    ];
    for (final road in coastal) {
      _line(canvas, road, casing);
      _line(canvas, road, highway);
    }
    _label(canvas, 'I-95', const Offset(470, 598), size: 7);
    _label(canvas, 'US-1', const Offset(480, 866), size: 7);
    _label(canvas, 'SR-9', const Offset(270, 305), size: 7);
  }

  void _drawExtraDocks(Canvas canvas) {
    final dock = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 4
      ..strokeCap = StrokeCap.square
      ..color = const Color(0xFF9B9278);
    final dockEdge = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1
      ..color = const Color(0xFFDFD0A7).withValues(alpha: 0.7);
    for (final y in <double>[595, 625, 655]) {
      final pier = <Offset>[Offset(880, y), Offset(950 + (y - 595) * 0.1, y)];
      _line(canvas, pier, dock);
      _line(canvas, pier, dockEdge);
    }
    final crane = Paint()..color = const Color(0xFFE0B77A);
    for (final point in <Offset>[
      const Offset(800, 500), const Offset(820, 500), const Offset(840, 500),
      const Offset(800, 640), const Offset(830, 640),
    ]) {
      final at = _screen(point.dx, point.dy);
      canvas.drawRect(Rect.fromCenter(center: at, width: 4, height: 4), crane);
    }
    _label(canvas, 'Hafen-Docks', const Offset(940, 575), size: 8);
  }

  void _drawHarborPiers(Canvas canvas) {
    final pierPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 5
      ..strokeCap = StrokeCap.square
      ..color = const Color(0xFF9B9278);
    final pierDetailPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.2
      ..color = const Color(0xFFDFD0A7).withValues(alpha: 0.75);
    final piers = <List<Offset>>[
      <Offset>[
        const Offset(835, 490),
        const Offset(945, 490),
      ],
      <Offset>[
        const Offset(845, 520),
        const Offset(965, 520),
      ],
      <Offset>[
        const Offset(840, 550),
        const Offset(940, 550),
      ],
      <Offset>[
        const Offset(850, 480),
        const Offset(850, 560),
      ],
    ];
    for (final pier in piers) {
      _line(canvas, pier, pierPaint);
      _line(canvas, pier, pierDetailPaint);
    }
    for (final x in <double>[875, 905, 935]) {
      final point = _screen(x, 520);
      canvas.drawCircle(
        point,
        3,
        Paint()..color = const Color(0xFFE9D9B6),
      );
    }
  }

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

  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawRect(
      Offset.zero & size,
      Paint()..color = const Color(0xFF071724),
    );

    final seaBands = <List<Offset>>[
      <Offset>[
        const Offset(25, 965), const Offset(30, 760), const Offset(65, 570),
        const Offset(115, 370), const Offset(190, 210), const Offset(330, 70),
        const Offset(545, 35), const Offset(770, 80), const Offset(950, 210),
        const Offset(980, 500), const Offset(955, 760), const Offset(850, 970),
      ],
      <Offset>[
        const Offset(55, 960), const Offset(65, 755), const Offset(110, 560),
        const Offset(170, 375), const Offset(250, 225), const Offset(375, 115),
        const Offset(565, 80), const Offset(760, 125), const Offset(900, 245),
        const Offset(945, 490), const Offset(920, 735), const Offset(820, 940),
      ],
    ];
    for (var i = 0; i < seaBands.length; i++) {
      canvas.drawPath(
        _path(seaBands[i], close: true),
        Paint()
          ..color = i == 0
              ? const Color(0xFF0B2433).withValues(alpha: 0.72)
              : const Color(0xFF103044).withValues(alpha: 0.58),
      );
      canvas.drawPath(
        _path(seaBands[i], close: true),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1
          ..color = const Color(0xFF4E8792).withValues(alpha: 0.22),
      );
    }

    _drawDepthLines(canvas);

    final beachSand = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 11
      ..strokeCap = StrokeCap.round
      ..color = const Color(0xFFC9B684).withValues(alpha: 0.42);
    final beachEdge = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2
      ..strokeCap = StrokeCap.round
      ..color = const Color(0xFFE8D7AA).withValues(alpha: 0.72);
    final sandStrands = <List<Offset>>[
      <Offset>[
        const Offset(93, 720), const Offset(112, 565), const Offset(162, 410),
        const Offset(232, 280),
      ],
      <Offset>[
        const Offset(112, 932), const Offset(265, 914), const Offset(405, 946),
        const Offset(560, 902),
      ],
      <Offset>[
        const Offset(865, 720), const Offset(910, 590), const Offset(930, 465),
        const Offset(905, 340),
      ],
      <Offset>[
        const Offset(720, 167), const Offset(590, 122), const Offset(450, 137),
        const Offset(330, 187),
      ],
    ];
    for (final strand in sandStrands) {
      _line(canvas, strand, beachSand);
      _line(canvas, strand, beachEdge);
    }

    final coast = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.2
      ..strokeJoin = StrokeJoin.round
      ..color = const Color(0xFF68B2AE).withValues(alpha: 0.82);
    final land = Paint()..color = const Color(0xFF263B38);
    _land(canvas, _mainland, land, coast);

    final islandFill = Paint()..color = const Color(0xFF344A42);
    _drawIslets(canvas, islandFill, coast);
    _land(
      canvas,
      const <Offset>[
        Offset(715, 285), Offset(758, 265), Offset(783, 291),
        Offset(767, 324), Offset(726, 320),
      ],
      islandFill,
      coast,
    );
    // Kanal um Starfish Island
    canvas.drawPath(
      _path(_starfishIsland, close: true),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 15
        ..strokeJoin = StrokeJoin.round
        ..color = _waterDeep,
    );
    _land(canvas, _starfishIsland, islandFill, coast);
    _land(canvas, _keysIsland, islandFill, coast);

    _drawCityNetwork(canvas);
    _drawPromenade(canvas);

    _bridge(
      canvas,
      const <Offset>[
        Offset(778, 306),
        Offset(799, 322),
        Offset(816, 342),
        Offset(835, 359),
      ],
    );
    _bridge(
      canvas,
      const <Offset>[
        Offset(775, 297),
        Offset(805, 281),
        Offset(833, 278),
        Offset(858, 290),
      ],
    );
    _bridge(
      canvas,
      const <Offset>[
        Offset(860, 375),
        Offset(878, 389),
        Offset(900, 406),
      ],
    );
    for (final bridge in const <List<Offset>>[
      <Offset>[Offset(768, 372), Offset(790, 372)],
      <Offset>[Offset(840, 300), Offset(840, 330)],
      <Offset>[Offset(850, 410), Offset(852, 440)],
      <Offset>[Offset(788, 836), Offset(808, 840)],
    ]) {
      _bridge(canvas, bridge);
    }

    final contourPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1
      ..color = const Color(0xFFB9C39C).withValues(alpha: 0.24);
    for (var ring = 0; ring < 4; ring++) {
      final x = 340.0 + ring * 24;
      final y = 588.0 + ring * 17;
      final points = <Offset>[
        Offset(x - 100, y + 18),
        Offset(x - 77, y - 28),
        Offset(x - 26, y - 53),
        Offset(x + 33, y - 44),
        Offset(x + 77, y - 7),
        Offset(x + 62, y + 37),
        Offset(x + 8, y + 58),
        Offset(x - 54, y + 48),
        Offset(x - 100, y + 18),
      ];
      _line(canvas, points, contourPaint);
    }
    for (var ring = 0; ring < 3; ring++) {
      final offset = ring * 26.0;
      _line(
        canvas,
        <Offset>[
          Offset(245 + offset, 310 + offset * 0.35),
          Offset(305 + offset, 275 + offset * 0.35),
          Offset(375 + offset, 291 + offset * 0.35),
          Offset(419 + offset, 340 + offset * 0.35),
        ],
        contourPaint,
      );
    }
    for (var ring = 0; ring < 4; ring++) {
      final inset = ring * 18.0;
      _line(
        canvas,
        <Offset>[
          Offset(640 + inset, 326 + inset * 0.35),
          Offset(677 + inset, 301 + inset * 0.35),
          Offset(726 + inset, 309 + inset * 0.35),
          Offset(751 + inset, 344 + inset * 0.35),
          Offset(724 + inset, 377 + inset * 0.35),
          Offset(675 + inset, 372 + inset * 0.35),
          Offset(640 + inset, 326 + inset * 0.35),
        ],
        contourPaint,
      );
    }
    for (var ring = 0; ring < 3; ring++) {
      final inset = ring * 20.0;
      _line(
        canvas,
        <Offset>[
          Offset(540 + inset, 765 + inset * 0.4),
          Offset(585 + inset, 734 + inset * 0.4),
          Offset(636 + inset, 747 + inset * 0.4),
          Offset(660 + inset, 787 + inset * 0.4),
          Offset(632 + inset, 825 + inset * 0.4),
          Offset(580 + inset, 818 + inset * 0.4),
          Offset(540 + inset, 765 + inset * 0.4),
        ],
        contourPaint,
      );
    }

    final roadCasing = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 7
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..color = const Color(0xFF182A2B);
    final highway = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3.2
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..color = const Color(0xFFE0B77A).withValues(alpha: 0.92);
    final mainRoad = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..color = const Color(0xFFB9C5B2).withValues(alpha: 0.8);
    final highways = <List<Offset>>[
      <Offset>[
        const Offset(175, 835), const Offset(280, 745), const Offset(390, 675),
        const Offset(470, 560), const Offset(555, 453), const Offset(638, 370),
        const Offset(735, 325), const Offset(830, 280),
      ],
      <Offset>[
        const Offset(286, 884), const Offset(390, 785), const Offset(495, 688),
        const Offset(558, 575), const Offset(622, 480), const Offset(727, 423),
        const Offset(850, 408),
      ],
    ];
    for (final road in highways) {
      _line(canvas, road, roadCasing);
      _line(canvas, road, highway);
    }
    _drawExtraHighways(canvas, roadCasing, highway);
    final mainRoads = <List<Offset>>[
      <Offset>[
        const Offset(220, 670), const Offset(350, 620), const Offset(470, 590),
        const Offset(600, 580), const Offset(735, 590), const Offset(860, 550),
      ],
      <Offset>[
        const Offset(320, 400), const Offset(425, 440), const Offset(525, 465),
        const Offset(650, 485), const Offset(760, 520),
      ],
      <Offset>[
        const Offset(455, 810), const Offset(495, 730), const Offset(510, 650),
        const Offset(490, 560), const Offset(460, 475),
      ],
      <Offset>[
        const Offset(600, 580), const Offset(650, 540), const Offset(710, 530),
        const Offset(770, 545), const Offset(830, 520),
      ],
      <Offset>[
        const Offset(650, 485), const Offset(670, 525), const Offset(710, 565),
        const Offset(735, 590),
      ],
      <Offset>[
        const Offset(375, 291), const Offset(420, 350), const Offset(470, 395),
        const Offset(525, 465),
      ],
    ];
    for (final road in mainRoads) {
      _line(canvas, road, roadCasing);
      _line(canvas, road, mainRoad);
    }

    _drawHarborPiers(canvas);
    _drawExtraDocks(canvas);
    _drawCompassRose(canvas, const Offset(135, 805));

    final lake = Path()
      ..addOval(Rect.fromCenter(
        center: _screen(440, 505),
        width: _screen(530, 505).dx - _screen(350, 505).dx,
        height: _screen(440, 580).dy - _screen(440, 430).dy,
      ));
    canvas.drawPath(lake, Paint()..color = const Color(0xFF102E39));
    canvas.drawPath(
      lake,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.4
        ..color = const Color(0xFF68B2AE).withValues(alpha: 0.6),
    );

    _label(canvas, 'Vice Beach', const Offset(720, 225), size: 15, major: true);
    _label(canvas, 'Ocean Drive', const Offset(720, 285), size: 10);
    _label(canvas, 'Downtown Vice', const Offset(690, 435), size: 12, major: true);
    _label(canvas, 'Port Vice', const Offset(815, 535), size: 12, major: true);
    _label(canvas, 'Grassrivers', const Offset(435, 675), size: 12, major: true);
    _label(canvas, 'Ambrosia', const Offset(255, 435), size: 12, major: true);
    _label(canvas, 'Leonida Keys', const Offset(715, 880), size: 11, major: true);
    _label(canvas, 'STARFISH ISLAND', const Offset(842, 412), size: 8);

    final waterLabel = Paint()
      ..color = const Color(0xFF8EB6B8).withValues(alpha: 0.45);
    _line(
      canvas,
      const <Offset>[
        Offset(110, 485), Offset(150, 490), Offset(195, 484),
      ],
      waterLabel,
    );
    _label(canvas, 'GULF OF MEXICO', const Offset(102, 465), size: 8);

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
  }

  @override
  bool shouldRepaint(covariant LeonidaAtlasPainter oldDelegate) =>
      oldDelegate.camera != camera ||
      oldDelegate.includeNorthFog != includeNorthFog;
}
