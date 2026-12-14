import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../../app.dart';
import 'atlas_geometry_cache.dart';
import 'atlas_projection.dart';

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
    water: Color(0xFF082233),
    contour: Color(0xFF4E8792),
    mainland: Color(0xFF27403A),
    island: Color(0xFF304A41),
    urban: Color(0xFF2A3A3C),
    coast: Color(0xFFBFE7E2),
    roadCasing: Color(0xFF182A2B),
    road: Color(0xFFB9C5B2),
    highwayOuter: Color(0xFFE0B77A),
    highwayInner: Color(0xFFFFF1D2),
    bridge: Color(0xFF89968B),
    pier: Color(0xFF9A8763),
    river: Color(0xFF3A93A0),
    swamp: Color(0xFF1E4A3C),
    park: Color(0xFF2F6B45),
    route: Color(0xFF00F0FF),
    routeTarget: Color(0xFFFF4FA3),
  );

  static const AtlasPalette neonBlueprint = AtlasPalette(
    water: Color(0xFF06122E),
    contour: Color(0xFF3D6DFF),
    mainland: Color(0xFF0B1F4D),
    island: Color(0xFF0E2A63),
    urban: Color(0xFF123578),
    coast: Color(0xFF7FDBFF),
    roadCasing: Color(0xFF041032),
    road: Color(0xFF00E5FF),
    highwayOuter: Color(0xFF00B8FF),
    highwayInner: Color(0xFFFFFFFF),
    bridge: Color(0xFF8FB8FF),
    pier: Color(0xFFFFD84D),
    river: Color(0xFF00B8FF),
    swamp: Color(0xFF14397A),
    park: Color(0xFF0F3C8A),
    route: Color(0xFFFFE600),
    routeTarget: Color(0xFFFF2BD6),
  );

  static const AtlasPalette nightSatellite = AtlasPalette(
    water: Color(0xFF02070D),
    contour: Color(0xFF1F3A44),
    mainland: Color(0xFF111A14),
    island: Color(0xFF151F18),
    urban: Color(0xFF3A2F18),
    coast: Color(0xFF5C7C80),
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

  static const AtlasPalette cobaltTacticalAtlas = AtlasPalette(
    water: Color(0xFF0B2354),
    contour: Color(0xFF11367A),
    mainland: Color(0xFF1854B0),
    island: Color(0xFF1C62C5),
    urban: Color(0xFF2472DB),
    coast: Color(0xFFDCEEFF),
    roadCasing: Color(0xFF071633),
    road: Color(0xFFB8DCFF),
    highwayOuter: Color(0xFFA8D4FF),
    highwayInner: Color(0xFFFFFFFF),
    bridge: Color(0xFFC7E4FF),
    pier: Color(0xFFB9DAFF),
    river: Color(0xFF3D8CE8),
    swamp: Color(0xFF12418C),
    park: Color(0xFF2063B8),
    route: Color(0xFFFFE66D),
    routeTarget: Color(0xFFFF8A9B),
  );

  static AtlasPalette of(AtlasStyle style) => switch (style) {
        AtlasStyle.gtaClassic => gtaClassic,
        AtlasStyle.neonBlueprint => neonBlueprint,
        AtlasStyle.nightSatellite => nightSatellite,
        AtlasStyle.cobaltTacticalAtlas => cobaltTacticalAtlas,
      };
}

class LeonidaAtlasPainter extends CustomPainter {
  LeonidaAtlasPainter({
    required this.transform,
    required this.geometry,
    required this.includeNorthFog,
    this.style = AtlasStyle.cobaltTacticalAtlas,
    this.routeFrom,
    this.routeTo,
    this.routeStops = const <Offset>[],
  }) : super(repaint: transform);

  final TransformationController transform;
  final AtlasGeometryCache geometry;
  final bool includeNorthFog;
  final AtlasStyle style;
  final Offset? routeFrom;
  final Offset? routeTo;
  final List<Offset> routeStops;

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
        ..color = palette.contour.withValues(alpha: 0.22),
      visible: visibleWorld,
    );
    for (var index = 0; index < geometry.landmasses.length; index++) {
      final land = geometry.landmasses[index];
      final fill = index == 0 ? palette.mainland : palette.island;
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
    _drawCachedPaths(
      canvas,
      geometry.roads,
      pathPaint
        ..strokeWidth = stroke(5, scale)
        ..strokeCap = StrokeCap.round
        ..color = palette.roadCasing,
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
    _drawCachedPaths(
      canvas,
      geometry.highways,
      pathPaint
        ..strokeWidth = stroke(7, scale)
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round
        ..color = palette.roadCasing,
      visible: visibleWorld,
    );
    _drawCachedPaths(
      canvas,
      geometry.highways,
      pathPaint
        ..strokeWidth = stroke(4.4, scale)
        ..color = palette.highwayOuter,
      visible: visibleWorld,
    );
    _drawCachedPaths(
      canvas,
      geometry.highways,
      pathPaint
        ..strokeWidth = stroke(1.5, scale)
        ..color = palette.highwayInner,
      visible: visibleWorld,
    );
    _drawCachedPaths(
      canvas,
      geometry.bridges,
      pathPaint
        ..strokeWidth = stroke(9, scale)
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round
        ..color = palette.roadCasing,
      visible: visibleWorld,
    );
    _drawCachedPaths(
      canvas,
      geometry.bridges,
      pathPaint
        ..strokeWidth = stroke(5, scale)
        ..color = palette.bridge,
      visible: visibleWorld,
    );
    _drawCachedPaths(
      canvas,
      geometry.bridges,
      pathPaint
        ..strokeWidth = stroke(1.4, scale)
        ..color = palette.highwayInner,
      visible: visibleWorld,
    );

    final lodAlpha = ((scale - 1.35) / (1.70 - 1.35))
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

    if (includeNorthFog) {
      canvas.drawRect(
        Rect.fromLTRB(
          25 * geometry.worldScale,
          25 * geometry.worldScale,
          975 * geometry.worldScale,
          420 * geometry.worldScale,
        ),
        Paint()..color = PalmGridTheme.scaffoldBg.withValues(alpha: 0.5),
      );
    }
    _drawRoute(canvas, palette, scale);
    canvas.restore();

    final labelScale = AtlasProjection.dampedLabelScale(scale);
    for (final label in geometry.labels) {
      if (!visibleMap.contains(label.position)) continue;
      final center = projection.project(label.position.dx, label.position.dy);
      canvas.save();
      canvas.translate(center.dx, center.dy);
      canvas.scale(labelScale);
      final outline = label.outline;
      final fill = label.fill;
      outline.paint(canvas, Offset(-outline.width / 2, -outline.height / 2));
      fill.paint(canvas, Offset(-fill.width / 2, -fill.height / 2));
      canvas.restore();
    }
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
      !listEquals(oldDelegate.routeStops, routeStops);
}
