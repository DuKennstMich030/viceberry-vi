import 'dart:math' as math;

import 'package:flutter/painting.dart';

import 'atlas_projection.dart';
import 'leonida_geometry.dart';

enum AtlasStyle { tacticalDark, nightSatellite, lightContrast }

class AtlasCachedPath {
  const AtlasCachedPath(this.path, this.bounds);

  final Path path;
  final Rect bounds;
}

class AtlasCachedLabel {
  const AtlasCachedLabel({
    required this.position,
    required this.outline,
    required this.fill,
    required this.minor,
  });

  final Offset position;
  final TextPainter outline;
  final TextPainter fill;
  final bool minor;
}

/// Shared, immutable world geometry and laid-out region labels for the atlas.
class AtlasGeometryCache {
  AtlasGeometryCache._({
    required this.worldScale,
    required this.landmasses,
    required this.shelves,
    required this.waterPockets,
    required this.urbanDistricts,
    required this.parcels,
    required this.urbanGrid,
    required this.roads,
    required this.highways,
    required this.bridges,
    required this.piers,
    required this.rivers,
    required this.swamps,
    required this.parks,
    required this.labels,
  });

  static final Map<(AtlasStyle, double, String), AtlasGeometryCache> _instances =
      <(AtlasStyle, double, String), AtlasGeometryCache>{};

  static AtlasGeometryCache forStyle(
    AtlasStyle style, {
    double logicalWorldSize = AtlasProjection.worldSize,
    List<Offset> underwaterPoints = const <Offset>[],
  }) {
    final points = List<Offset>.unmodifiable(underwaterPoints);
    final signature = points.map((point) => '${point.dx},${point.dy}').join(';');
    final key = (style, logicalWorldSize, signature);
    return _instances.putIfAbsent(
      key,
      () => _build(logicalWorldSize, points),
    );
  }

  final double worldScale;
  final List<AtlasCachedPath> landmasses;
  final List<AtlasCachedPath> shelves;
  final List<AtlasCachedPath> waterPockets;
  final List<AtlasCachedPath> urbanDistricts;
  final List<AtlasCachedPath> parcels;
  final List<AtlasCachedPath> urbanGrid;
  final List<AtlasCachedPath> roads;
  final List<AtlasCachedPath> highways;
  final List<AtlasCachedPath> bridges;
  final List<AtlasCachedPath> piers;
  final List<AtlasCachedPath> rivers;
  final List<AtlasCachedPath> swamps;
  final List<AtlasCachedPath> parks;
  final List<AtlasCachedLabel> labels;

  static AtlasGeometryCache _build(
    double logicalWorldSize,
    List<Offset> underwaterPoints,
  ) {
    final scale = logicalWorldSize / AtlasProjection.mapExtent;
    List<AtlasCachedPath> paths(
      Iterable<List<Offset>> source, {
      bool close = false,
      bool jagged = false,
      int seed = 0,
      double amplitude = 0,
      double step = 14,
    }) {
      return List<AtlasCachedPath>.unmodifiable(<AtlasCachedPath>[
        for (var index = 0; index < source.length; index++)
          _path(
            jagged
                ? _jag(
                    source.elementAt(index),
                    seed: seed + index,
                    amplitude: amplitude,
                    step: step,
                  )
                : source.elementAt(index),
            scale,
            close: close,
          ),
      ]);
    }

    final landShapes = <List<Offset>>[
      LeonidaGeometry.mainland,
      LeonidaGeometry.barrierNorth,
      LeonidaGeometry.barrierSouth,
      LeonidaGeometry.starfish,
      ...LeonidaGeometry.keys,
      ...LeonidaGeometry.islets,
    ];
    final jaggedLand = <List<Offset>>[
      for (var index = 0; index < landShapes.length; index++)
        _jag(
          landShapes[index],
          seed: 3 + index * 7,
          amplitude: index == 0 ? 5 : 2,
          step: index == 0 ? 14 : 9,
        ),
    ];
    final shelves = <AtlasCachedPath>[];
    for (final land in jaggedLand) {
      final center = _centroid(land);
      for (final factor in const <double>[1.035, 1.07, 1.11]) {
        shelves.add(
          _path(
            <Offset>[
              for (final point in land) center + (point - center) * factor,
            ],
            scale,
            close: true,
            curved: true,
          ),
        );
      }
    }

    const districts = <Rect>[
      Rect.fromLTRB(380, 372, 560, 580),
      Rect.fromLTRB(470, 585, 600, 730),
      Rect.fromLTRB(250, 205, 470, 345),
    ];
    final urbanDistricts = paths(<List<Offset>>[
      const [Offset(380, 410), Offset(430, 375), Offset(520, 390), Offset(560, 450), Offset(545, 550), Offset(475, 580), Offset(395, 555)],
      const [Offset(470, 610), Offset(515, 585), Offset(590, 615), Offset(600, 680), Offset(555, 730), Offset(480, 710)],
      const [Offset(250, 240), Offset(300, 210), Offset(420, 205), Offset(470, 260), Offset(445, 330), Offset(330, 345), Offset(260, 310)],
    ], close: true);
    final parcels = <AtlasCachedPath>[];
    final grid = <AtlasCachedPath>[];
    final random = math.Random(19);
    for (final rect in districts) {
      for (var y = rect.top; y < rect.bottom; y += 14 + random.nextDouble() * 12) {
        for (var x = rect.left; x < rect.right; x += 13 + random.nextDouble() * 15) {
          final width = 5 + random.nextDouble() * 10;
          final height = 5 + random.nextDouble() * 9;
          final block = Rect.fromLTRB(
            x,
            y,
            math.min(x + width, rect.right).toDouble(),
            math.min(y + height, rect.bottom).toDouble(),
          );
          parcels.add(_rectPath(block, scale));
        }
      }
      for (var x = rect.left + 12; x < rect.right; x += 28 + random.nextDouble() * 22) {
        grid.add(_path(<Offset>[Offset(x, rect.top), Offset(x + 8, rect.bottom)], scale));
      }
      for (var y = rect.top + 10; y < rect.bottom; y += 22 + random.nextDouble() * 20) {
        grid.add(_path(<Offset>[Offset(rect.left, y), Offset(rect.right, y + 6)], scale));
      }
    }

    final labels = <AtlasCachedLabel>[
      _label('VICE BEACH', const Offset(645, 165)),
      _label('DOWNTOWN VICE', const Offset(505, 395)),
      _label('VICE PORT', const Offset(580, 590)),
      _label('GRASSRIVERS', const Offset(300, 660)),
      _label('AMBROSIA', const Offset(285, 215)),
      _label('LEONIDA KEYS', const Offset(340, 920)),
      _label('ATLANTIC', const Offset(845, 330), minor: true),
      _label('GULF OF LEONIDA', const Offset(240, 915), minor: true),
      _label('OCEAN DRIVE', const Offset(813, 430), minor: true),
      _label('STARFISH ISLAND', const Offset(637, 532), minor: true),
      _label('BISCAYNE BAY', const Offset(645, 320), minor: true),
    ];

    return AtlasGeometryCache._(
      worldScale: scale,
      landmasses: List<AtlasCachedPath>.unmodifiable(<AtlasCachedPath>[
        for (final land in jaggedLand)
          _path(land, scale, close: true, curved: true),
      ]),
      shelves: List<AtlasCachedPath>.unmodifiable(shelves),
      waterPockets: List<AtlasCachedPath>.unmodifiable(<AtlasCachedPath>[
        for (final point in underwaterPoints)
          _waterPocket(point, scale),
      ]),
      urbanDistricts: List<AtlasCachedPath>.unmodifiable(urbanDistricts),
      parcels: List<AtlasCachedPath>.unmodifiable(parcels),
      urbanGrid: List<AtlasCachedPath>.unmodifiable(grid),
      roads: paths(LeonidaGeometry.mainRoads),
      highways: paths(LeonidaGeometry.highways),
      bridges: paths(LeonidaGeometry.bridges),
      piers: paths(<List<Offset>>[
        ...LeonidaGeometry.piers,
        ...LeonidaGeometry.docks,
      ]),
      rivers: paths(LeonidaGeometry.rivers),
      swamps: paths(LeonidaGeometry.swamps, close: true, jagged: true, seed: 61,
          amplitude: 6, step: 10),
      parks: List<AtlasCachedPath>.unmodifiable(<AtlasCachedPath>[
        _rectPath(const Rect.fromLTRB(190, 110, 270, 150), scale),
        _rectPath(const Rect.fromLTRB(330, 250, 392, 292), scale),
        _rectPath(const Rect.fromLTRB(135, 395, 195, 440), scale),
      ]),
      labels: List<AtlasCachedLabel>.unmodifiable(labels),
    );
  }

  static AtlasCachedLabel _label(
    String text,
    Offset mapPosition, {
    bool minor = false,
  }) {
    final weight = minor ? FontWeight.w600 : FontWeight.w800;
    final letterSpacing = minor ? 1.0 : 1.4;
    final size = minor ? 9.0 : 13.0;
    TextPainter createPainter(TextStyle style) => TextPainter(
          text: TextSpan(
            text: text,
            style: style.copyWith(
              fontSize: size,
              fontWeight: weight,
              letterSpacing: letterSpacing,
            ),
          ),
          textDirection: TextDirection.ltr,
          maxLines: 1,
        )..layout();

    return AtlasCachedLabel(
      position: mapPosition,
      minor: minor,
      outline: createPainter(
        TextStyle(
          foreground: Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 3
            ..color = const Color(0xFF071633),
        ),
      ),
      fill: createPainter(const TextStyle(color: Color(0xFFFFFFFF))),
    );
  }

  static AtlasCachedPath _rectPath(Rect rect, double scale) => _path(
        <Offset>[
          rect.topLeft,
          rect.topRight,
          rect.bottomRight,
          rect.bottomLeft,
        ],
        scale,
        close: true,
      );

  static AtlasCachedPath _waterPocket(Offset point, double scale) {
    const radius = 8.0;
    final path = Path()
      ..addOval(
        Rect.fromCircle(
          center: point * scale,
          radius: radius * scale,
        ),
      );
    return AtlasCachedPath(
      path,
      Rect.fromCircle(
        center: point * scale,
        radius: (radius + 12) * scale,
      ),
    );
  }

  static AtlasCachedPath _path(
    List<Offset> points,
    double scale, {
    bool close = false,
    bool curved = false,
  }) {
    final path = Path();
    if (points.isNotEmpty) {
      path.moveTo(points.first.dx * scale, points.first.dy * scale);
      if (curved && close && points.length >= 3) {
        for (var i = 0; i < points.length; i++) {
          final previous = points[(i - 1 + points.length) % points.length];
          final start = points[i];
          final end = points[(i + 1) % points.length];
          final next = points[(i + 2) % points.length];
          final control1 = start + (end - previous) / 12;
          final control2 = end - (next - start) / 12;
          path.cubicTo(
            control1.dx * scale, control1.dy * scale,
            control2.dx * scale, control2.dy * scale,
            end.dx * scale, end.dy * scale,
          );
        }
      } else {
        for (final point in points.skip(1)) {
          path.lineTo(point.dx * scale, point.dy * scale);
        }
      }
      if (close) path.close();
    }
    return AtlasCachedPath(path, path.getBounds().inflate(12 * scale));
  }

  static List<Offset> _jag(
    List<Offset> points, {
    required int seed,
    required double amplitude,
    required double step,
  }) {
    final random = math.Random(seed);
    final output = <Offset>[];
    for (var index = 0; index < points.length; index++) {
      final start = points[index];
      final end = points[(index + 1) % points.length];
      output.add(start);
      final delta = end - start;
      final length = delta.distance;
      final sections = math.max(1, (length / step).round());
      if (length == 0) continue;
      final normal = Offset(-delta.dy / length, delta.dx / length);
      for (var section = 1; section < sections; section++) {
        final fraction = section / sections;
        final offset = (random.nextDouble() - 0.5) * 2 * amplitude;
        output.add(start + delta * fraction + normal * offset);
      }
    }
    return output;
  }

  static Offset _centroid(List<Offset> points) {
    final sum = points.fold<Offset>(Offset.zero, (total, point) => total + point);
    return sum / points.length.toDouble();
  }
}
