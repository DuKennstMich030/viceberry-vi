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
    _land(
      canvas,
      const <Offset>[
        Offset(715, 285), Offset(758, 265), Offset(783, 291),
        Offset(767, 324), Offset(726, 320),
      ],
      islandFill,
      coast,
    );
    _land(
      canvas,
      const <Offset>[
        Offset(815, 355), Offset(850, 343), Offset(867, 366),
        Offset(850, 391), Offset(822, 386),
      ],
      islandFill,
      coast,
    );
    _land(
      canvas,
      const <Offset>[
        Offset(815, 824), Offset(842, 810), Offset(864, 826),
        Offset(880, 850), Offset(910, 858), Offset(935, 884),
        Offset(920, 909), Offset(890, 896), Offset(868, 875),
        Offset(842, 866), Offset(822, 847),
      ],
      islandFill,
      coast,
    );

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
