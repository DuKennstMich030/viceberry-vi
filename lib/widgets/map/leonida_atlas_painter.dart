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
            Shadow(color: Color(0xCC06121C), blurRadius: 5),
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
    ];
    for (final road in mainRoads) {
      _line(canvas, road, roadCasing);
      _line(canvas, road, mainRoad);
    }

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
    _label(canvas, 'Downtown Vice', const Offset(735, 380), size: 12, major: true);
    _label(canvas, 'Port Vice', const Offset(815, 535), size: 12, major: true);
    _label(canvas, 'Grassrivers', const Offset(435, 675), size: 12, major: true);
    _label(canvas, 'Ambrosia', const Offset(315, 435), size: 12, major: true);
    _label(canvas, 'Leonida Keys', const Offset(875, 930), size: 11, major: true);
    _label(canvas, 'STARFISH ISLAND', const Offset(840, 365), size: 8);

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
      canvas.drawPath(
        fog,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.4
          ..color = PalmGridTheme.coralAccent.withValues(alpha: 0.52),
      );
    }
  }

  @override
  bool shouldRepaint(covariant LeonidaAtlasPainter oldDelegate) =>
      oldDelegate.camera != camera ||
      oldDelegate.includeNorthFog != includeNorthFog;
}
