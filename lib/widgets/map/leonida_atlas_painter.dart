import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import 'atlas_geometry_cache.dart';
import 'atlas_projection.dart';
import 'tactical_map_painters.dart';

export 'atlas_geometry_cache.dart' show AtlasStyle;

class AtlasPalette {
  const AtlasPalette({
    required this.water,
    required this.contour,
    required this.mainland,
    required this.island,
    required this.urban,
    required this.coast,
    required this.roadCasing,
    required this.road,
    required this.highwayOuter,
    required this.highwayInner,
    required this.bridge,
    required this.pier,
    required this.river,
    required this.swamp,
    required this.park,
    required this.route,
    required this.routeTarget,
  });

  final Color water;
  final Color contour;
  final Color mainland;
  final Color island;
  final Color urban;
  final Color coast;
  final Color roadCasing;
  final Color road;
  final Color highwayOuter;
  final Color highwayInner;
  final Color bridge;
  final Color pier;
  final Color river;
  final Color swamp;
  final Color park;
  final Color route;
  final Color routeTarget;

  static const AtlasPalette gtaClassic = AtlasPalette(
    water: Color(0xFF07111E),
    contour: Color(0xFF0D1F35),
    mainland: Color(0xFF1B232E),
    island: Color(0xFF1B232E),
    urban: Color(0xFF242E3D),
    coast: Color(0xFF7A6B4F),
    roadCasing: Color(0xFF0B0F19),
    road: Color(0xFF64748B),
    highwayOuter: Color(0xFFD98A3C),
    highwayInner: Color(0xFFD98A3C),
    bridge: Color(0xFF94A3B8),
    pier: Color(0xFF5E5447),
    river: Color(0xFF102840),
    swamp: Color(0xFF1A2F27),
    park: Color(0xFF1A2F27),
    route: Color(0xFF00F0FF),
    routeTarget: Color(0xFFFF4FA3),
  );

  static const AtlasPalette nightSatellite = AtlasPalette(
    water: Color(0xFF050D18),
    contour: Color(0xFF1F3A44),
    mainland: Color(0xFF172420),
    island: Color(0xFF172420),
    urban: Color(0xFF3A2F18),
    coast: Color(0xFF8C7A56),
    roadCasing: Color(0xFF050A0A),
    road: Color(0xFFFFE9B0),
    highwayOuter: Color(0xFFFFC857),
    highwayInner: Color(0xFFFFF1C4),
    bridge: Color(0xFF8A8F96),
    pier: Color(0xFFB59A62),
    river: Color(0xFF1B5E6B),
    swamp: Color(0xFF0B1F18),
    park: Color(0xFF123320),
    route: Color(0xFF7CFFB2),
    routeTarget: Color(0xFFFF6B6B),
  );

  static const AtlasPalette lightContrast = AtlasPalette(
    water: Color(0xFFDCE4EE),
    contour: Color(0xFFCBD5E1),
    mainland: Color(0xFFF1F5F9),
    island: Color(0xFFF1F5F9),
    urban: Color(0xFFE2E8F0),
    coast: Color(0xFFB9A883),
    roadCasing: Color(0xFF94A3B8),
    road: Color(0xFFCBD5E1),
    highwayOuter: Color(0xFFD98A3C),
    highwayInner: Color(0xFFD98A3C),
    bridge: Color(0xFF94A3B8),
    pier: Color(0xFF8A7966),
    river: Color(0xFFB4C7D9),
    swamp: Color(0xFFB7CFBD),
    park: Color(0xFFCADBC7),
    route: Color(0xFFFFE66D),
    routeTarget: Color(0xFFFF8A9B),
  );

  static AtlasPalette of(AtlasStyle style) => switch (style) {
        AtlasStyle.tacticalDark => gtaClassic,
        AtlasStyle.nightSatellite => nightSatellite,
        AtlasStyle.lightContrast => lightContrast,
      };
}

class LeonidaAtlasPainter extends CustomPainter {
  LeonidaAtlasPainter({
    required this.transform,
    required this.geometry,
    required this.includeNorthFog,
    this.style = AtlasStyle.tacticalDark,
    this.routeFrom,
    this.routeTo,
    this.routeStops = const <Offset>[],
    this.districts = const <DistrictProgress>[],
    this.labelObstacles = const <Offset>[],
    this.pinSize = 20,
  }) : super(repaint: transform) {
    for (final item in districts) {
      final center = item.district.center * geometry.worldScale;
      if (item.total <= 0 ||
          !geometry.landmasses.any((land) => land.path.contains(center))) {
        continue;
      }
      _validDistricts.add(item);
      final percent = (100 * item.completed / item.total).round().clamp(0, 100);
      _percentLabels.putIfAbsent((percent, style), () => TextPainter(
        text: TextSpan(
          text: '$percent%',
          style: TextStyle(
            color: style == AtlasStyle.lightContrast ? Colors.black : Colors.white,
            fontSize: 8,
            fontWeight: FontWeight.bold,
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout());
    }
  }

  static final Map<(int, AtlasStyle), TextPainter> _percentLabels = {};

  final TransformationController transform;
  final AtlasGeometryCache geometry;
  final bool includeNorthFog;
  final AtlasStyle style;
  final Offset? routeFrom;
  final Offset? routeTo;
  final List<Offset> routeStops;
  final List<DistrictProgress> districts;
  /// Map-space positions of currently visible pins, supplied by the pin layer.
  final List<Offset> labelObstacles;
  final double pinSize;
  final List<DistrictProgress> _validDistricts = [];

  AtlasPalette get _palette => AtlasPalette.of(style);

  void _drawCachedPaths(
    Canvas canvas,
    List<AtlasCachedPath> paths,
    Paint paint, {
    Rect? visible,
  }) {
    for (final item in paths) {
      if (visible != null &&
          !AtlasProjection.intersectsVisibleRect(item.bounds, visible)) {
        continue;
      }
      canvas.drawPath(item.path, paint);
    }
  }

  @override
  void paint(Canvas canvas, Size size) {
    final palette = _palette;
    final matrix = transform.value;
    final projection = AtlasProjection(matrix);
    final visibleMap = AtlasProjection.visibleMapRect(matrix, size);
    canvas.drawRect(Offset.zero & size, Paint()..color = palette.water);
    if (visibleMap == null) return;

    final visibleWorld = Rect.fromLTRB(
      visibleMap.left * geometry.worldScale,
      visibleMap.top * geometry.worldScale,
      visibleMap.right * geometry.worldScale,
      visibleMap.bottom * geometry.worldScale,
    );
    final scale = projection.scale;
    final stroke = AtlasProjection.inverseScaleStrokeWidth;
    final pathPaint = Paint()..style = PaintingStyle.stroke;

    canvas.save();
    canvas.clipRect(Offset.zero & size);
    canvas.transform(matrix.storage);

    _drawCachedPaths(
      canvas,
      geometry.shelves,
      pathPaint
        ..strokeWidth = stroke(0.9, scale)
        ..color = palette.contour,
      visible: visibleWorld,
    );
    for (var index = 0; index < geometry.landmasses.length; index++) {
      final land = geometry.landmasses[index];
      final fill = index == 0 ? palette.mainland : palette.island;
      canvas.drawPath(
        land.path,
        pathPaint
          ..strokeWidth = stroke(5, scale)
          ..color = style == AtlasStyle.lightContrast
              ? palette.contour
              : const Color(0xFF102840),
      );
      canvas.drawPath(land.path, Paint()..color = fill);
      canvas.drawPath(
        land.path,
        pathPaint
          ..strokeWidth = stroke(1.5, scale)
          ..color = palette.coast,
      );
    }
    _drawCachedPaths(
      canvas,
      geometry.waterPockets,
      Paint()..color = palette.water,
      visible: visibleWorld,
    );
    _drawCachedPaths(
      canvas,
      geometry.waterPockets,
      pathPaint
        ..strokeWidth = stroke(1.5, scale)
        ..color = palette.coast,
      visible: visibleWorld,
    );

    _drawCachedPaths(
      canvas,
      geometry.swamps,
      Paint()..color = palette.swamp.withValues(alpha: 0.82),
      visible: visibleWorld,
    );
    _drawCachedPaths(
      canvas,
      geometry.parks,
      Paint()..color = palette.park.withValues(alpha: 0.82),
      visible: visibleWorld,
    );
    _drawCachedPaths(
      canvas,
      geometry.urbanDistricts,
      Paint()..color = palette.urban.withValues(alpha: 0.82),
      visible: visibleWorld,
    );
    _drawCachedPaths(
      canvas,
      geometry.rivers,
      pathPaint
        ..strokeWidth = stroke(7, scale)
        ..strokeCap = StrokeCap.round
        ..color = palette.river.withValues(alpha: 0.55),
      visible: visibleWorld,
    );
    _drawCachedPaths(
      canvas,
      geometry.rivers,
      pathPaint
        ..strokeWidth = stroke(3, scale)
        ..color = palette.water.withValues(alpha: 0.86),
      visible: visibleWorld,
    );
    for (final item in _validDistricts) {
      final center = item.district.center * geometry.worldScale;
      final fraction = (item.completed / item.total).clamp(0.0, 1.0);
      final color = Color.lerp(const Color(0xFFFF805F), const Color(0xFF49D6A3), fraction)!;
      canvas.drawCircle(center, 120 * geometry.worldScale,
          Paint()..color = color.withValues(alpha: 0.10));
    }
    _drawCachedPaths(
      canvas,
      geometry.roads,
      pathPaint
        ..strokeWidth = stroke(5, scale)
        ..strokeCap = StrokeCap.round
        ..color = style == AtlasStyle.nightSatellite
            ? palette.highwayOuter.withValues(alpha: 0.15)
            : palette.roadCasing,
      visible: visibleWorld,
    );
    _drawCachedPaths(
      canvas,
      geometry.roads,
      pathPaint
        ..strokeWidth = stroke(1.8, scale)
        ..color = palette.road,
      visible: visibleWorld,
    );
    final lodAlpha = ((scale - 1.8) / 0.35)
        .clamp(0.0, 1.0)
        .toDouble();
    if (lodAlpha > 0) {
      final alpha = lodAlpha;
      _drawCachedPaths(
        canvas,
        geometry.urbanGrid,
        pathPaint
          ..strokeWidth = stroke(0.9, scale)
          ..color = palette.coast.withValues(alpha: 0.28 * alpha),
        visible: visibleWorld,
      );
      final parcelFill = Paint()
        ..color = palette.urban.withValues(alpha: 0.92 * alpha);
      final parcelEdge = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = stroke(0.8, scale)
        ..color = palette.coast.withValues(alpha: 0.62 * alpha);
      for (final parcel in geometry.parcels) {
        if (!AtlasProjection.intersectsVisibleRect(
          parcel.bounds,
          visibleWorld,
        )) {
          continue;
        }
        canvas.drawPath(parcel.path, parcelFill);
        canvas.drawPath(parcel.path, parcelEdge);
      }
      _drawCachedPaths(
        canvas,
        geometry.piers,
        pathPaint
          ..strokeWidth = stroke(3, scale)
          ..strokeCap = StrokeCap.butt
          ..color = palette.pier.withValues(alpha: alpha),
        visible: visibleWorld,
      );
    }

    for (final line in <(List<AtlasCachedPath>, double, Color)>[
      (geometry.highways, 7, palette.roadCasing),
      (geometry.highways, 4.4, palette.highwayOuter),
      (geometry.highways, 1.5, palette.highwayInner),
      (geometry.bridges, 9, palette.roadCasing),
      (geometry.bridges, 5, palette.bridge),
      (geometry.bridges, 1.4, palette.highwayInner),
    ]) {
      _drawCachedPaths(canvas, line.$1, pathPaint
        ..strokeWidth = stroke(line.$2, scale)
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round
        ..color = line.$3, visible: visibleWorld);
    }

    if (includeNorthFog) {
      final fog = Rect.fromLTRB(visibleWorld.left, -700 * geometry.worldScale, visibleWorld.right,
          420 * geometry.worldScale);
      canvas.drawRect(visibleWorld, Paint()..shader = LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [palette.water.withValues(alpha: 0.5), Colors.transparent],
      ).createShader(fog));
    }
    canvas.restore();

    final obstacles = <Rect>[];
    if (scale >= 1.2) {
      for (final item in _validDistricts) {
        final fraction = (item.completed / item.total).clamp(0.0, 1.0);
        final percent = (fraction * 100).round();
        final center = projection.project(item.district.center.dx, item.district.center.dy);
        obstacles.add(Rect.fromCircle(center: center, radius: 18));
        final color = Color.lerp(const Color(0xFFFF805F), const Color(0xFF49D6A3), fraction)!;
        canvas.drawCircle(center, 15, Paint()..color = palette.water);
        canvas.drawCircle(center, 13, Paint()
          ..color = Colors.white24
          ..style = PaintingStyle.stroke
          ..strokeWidth = 3);
        canvas.drawArc(Rect.fromCircle(center: center, radius: 13), -math.pi / 2,
            math.pi * 2 * fraction, false, Paint()
              ..color = color
              ..style = PaintingStyle.stroke
              ..strokeWidth = 3);
        final text = _percentLabels[(percent, style)]!;
        text.paint(canvas, center - Offset(text.width / 2, text.height / 2));
      }
    }

    final viewport = Offset.zero & size;
    final markerRadius = AtlasProjection.pinSizeForScale(pinSize, scale) * 0.52 + 2;
    final markerViewport = viewport.inflate(markerRadius);
    for (final point in labelObstacles) {
      final center = projection.project(point.dx, point.dy);
      if (!markerViewport.contains(center)) continue;
      obstacles.add(Rect.fromCircle(center: center, radius: markerRadius));
    }
    final occupiedLabels = <Rect>[];
    final labelScale = AtlasLabelLayout.screenScale(scale);
    final canvasScale = AtlasLabelLayout.canvasScale(scale);
    final inverse = Matrix4.tryInvert(matrix)!;
    for (final label in geometry.labels) {
      if (!AtlasLabelLayout.visibleAtScale(label, scale)) continue;
      final center = projection.project(label.position.dx, label.position.dy);
      final bounds = AtlasLabelLayout.place(
        center,
        Size(label.fill.width * labelScale, label.fill.height * labelScale),
        viewport,
        obstacles,
        occupiedLabels: occupiedLabels,
      );
      if (bounds == null) continue;
      final worldCenter = MatrixUtils.transformPoint(inverse, bounds.center);
      occupiedLabels.add(bounds);
      canvas.save();
      canvas.transform(matrix.storage);
      canvas.translate(worldCenter.dx, worldCenter.dy);
      canvas.scale(canvasScale);
      final outline = label.outline;
      final fill = label.fill;
      outline.paint(canvas, Offset(-outline.width / 2, -outline.height / 2));
      fill.paint(canvas, Offset(-fill.width / 2, -fill.height / 2));
      canvas.restore();
    }
    canvas.save();
    canvas.transform(matrix.storage);
    _drawRoute(canvas, palette, scale);
    canvas.restore();
  }

  void _drawRoute(
    Canvas canvas,
    AtlasPalette palette,
    double scale,
  ) {
    final from = routeFrom;
    final to = routeTo;
    final stops = routeStops.isNotEmpty
        ? <Offset>[from ?? const Offset(500, 500), ...routeStops]
        : from != null && to != null
            ? <Offset>[from, to]
            : const <Offset>[];
    if (stops.length < 2) return;

    final path = Path()
      ..moveTo(
        stops.first.dx * geometry.worldScale,
        stops.first.dy * geometry.worldScale,
      );
    for (final stop in stops.skip(1)) {
      path.lineTo(
        stop.dx * geometry.worldScale,
        stop.dy * geometry.worldScale,
      );
    }
    canvas.drawPath(
      path,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = AtlasProjection.inverseScaleStrokeWidth(8, scale)
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round
        ..color = palette.route.withValues(alpha: 0.3),
    );
    canvas.drawPath(
      path,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = AtlasProjection.inverseScaleStrokeWidth(2.8, scale)
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round
        ..color = palette.route,
    );
    final start = Offset(
      stops.first.dx * geometry.worldScale,
      stops.first.dy * geometry.worldScale,
    );
    final end = Offset(
      stops.last.dx * geometry.worldScale,
      stops.last.dy * geometry.worldScale,
    );
    canvas.drawCircle(
      start,
      AtlasProjection.inverseScaleStrokeWidth(4, scale),
      Paint()..color = Colors.white,
    );
    canvas.drawCircle(
      end,
      AtlasProjection.inverseScaleStrokeWidth(8, scale),
      Paint()..color = palette.routeTarget.withValues(alpha: 0.45),
    );
  }

  @override
  bool shouldRepaint(covariant LeonidaAtlasPainter oldDelegate) =>
      oldDelegate.transform != transform ||
      oldDelegate.geometry != geometry ||
      oldDelegate.includeNorthFog != includeNorthFog ||
      oldDelegate.style != style ||
      oldDelegate.routeFrom != routeFrom ||
      oldDelegate.routeTo != routeTo ||
      oldDelegate.pinSize != pinSize ||
      !listEquals(oldDelegate.labelObstacles, labelObstacles) ||
      !listEquals(oldDelegate.districts, districts) ||
      !listEquals(oldDelegate.routeStops, routeStops);
}

/// Finds a nearby screen-space label position without covering other features.
class AtlasLabelLayout {
  static bool visibleAtScale(AtlasCachedLabel label, double scale) =>
      !label.minor || scale >= 1.15;

  /// Relative to an untransformed cached label.
  static double screenScale(double scale) {
    if (!scale.isFinite || scale <= 0) return 1;
    return scale < 1 ? scale : 1.0;
  }

  /// Applied inside the map transform; keeps the resulting screen scale bounded.
  static double canvasScale(double scale) {
    if (!scale.isFinite || scale <= 0) return 1;
    final local = screenScale(scale) / scale;
    return local < 1.15 ? local : 1.15;
  }

  static Rect? place(
    Offset anchor,
    Size size,
    Rect viewport,
    List<Rect> obstacles, {
    List<Rect> occupiedLabels = const <Rect>[],
  }) {
    final distance = size.height + 6;
    for (var index = 0; index < 5; index++) {
      final step = index == 0 ? 0 : (index.isOdd ? -1 : 1) * ((index + 1) ~/ 2);
      final bounds = Rect.fromCenter(
        center: anchor + Offset(0, distance * step),
        width: size.width,
        height: size.height,
      ).inflate(3);
      if (!viewport.contains(bounds.topLeft) ||
          !viewport.contains(bounds.bottomRight) ||
          obstacles.any((other) => other.overlaps(bounds))) {
        continue;
      }
      if (occupiedLabels.any((other) => other.overlaps(bounds))) return null;
      return bounds;
    }
    return null;
  }
}
