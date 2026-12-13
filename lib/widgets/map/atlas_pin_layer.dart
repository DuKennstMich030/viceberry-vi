import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart' hide Path;

import '../../app.dart';
import '../../models/poi_model.dart';
import '../../providers/map_filter_provider.dart';

/// Hochperformanter Custom-Canvas-Pin-Layer für 500 bis 5.000+ Karten-Marker.
///
/// Nutzt bei geladenem 512×512-Sprite-Atlas einen einzigen GPU-Batch-Aufruf
/// (`Canvas.drawRawAtlas`) und fällt ohne Atlas-Datei auf den Vektor-Canvas zurück.
class AtlasPinLayer extends StatelessWidget {
  const AtlasPinLayer({
    required this.controller,
    super.key,
    this.spriteAtlas,
    this.atlasGridSize = 8,
    this.pinSize = 28.0,
    this.coordinateMapper,
  });

  /// Skaliert das normierte `0..1000`-Raster exakt in den gültigen `latlong2`-Bereich
  /// (`lat: -80..0`, `lng: 0..80`), damit `CrsSimple` nichts abschneidet.
  static const double crsScale = 0.08;

  final PinLayerController controller;
  final ui.Image? spriteAtlas;
  final int atlasGridSize;
  final double pinSize;
  final LatLng Function(PoiIndexEntry poi)? coordinateMapper;

  /// Konvertiert ein Karten-Koordinatenpaar (`0..1000`) in ein gültiges `LatLng`.
  static LatLng toLatLng(double x, double y) =>
      LatLng(-y * crsScale, x * crsScale);

  /// Standard-Projektion vom normierten `0..1000`-Raster auf `CrsSimple`.
  static LatLng defaultPoiToLatLng(PoiIndexEntry poi) => toLatLng(poi.x, poi.y);

  /// Ermittelt den nächstgelegenen sichtbaren Pin innerhalb von [hitRadiusPx].
  static PoiIndexEntry? hitTestPoi({
    required MapCamera camera,
    required Offset tapScreenOffset,
    required List<PoiIndexEntry> visiblePois,
    double hitRadiusPx = 28.0,
    LatLng Function(PoiIndexEntry poi)? coordinateMapper,
  }) {
    if (visiblePois.isEmpty) return null;

    final mapper = coordinateMapper ?? defaultPoiToLatLng;
    final maxDistSq = hitRadiusPx * hitRadiusPx;
    PoiIndexEntry? nearest;
    var bestDistSq = maxDistSq;

    for (final poi in visiblePois) {
      final screenPos = camera.latLngToScreenOffset(mapper(poi));
      final dx = screenPos.dx - tapScreenOffset.dx;
      final dy = screenPos.dy - tapScreenOffset.dy;
      final distSq = (dx * dx) + (dy * dy);
      if (distSq <= bestDistSq) {
        bestDistSq = distSq;
        nearest = poi;
      }
    }
    return nearest;
  }

  @override
  Widget build(BuildContext context) {
    final camera = MapCamera.of(context);

    return IgnorePointer(
      child: RepaintBoundary(
        child: CustomPaint(
          size: Size.infinite,
          painter: _AtlasPinPainter(
            camera: camera,
            controller: controller,
            spriteAtlas: spriteAtlas,
            atlasGridSize: atlasGridSize,
            pinSize: pinSize,
            coordinateMapper: coordinateMapper ?? defaultPoiToLatLng,
          ),
        ),
      ),
    );
  }
}

class _AtlasPinPainter extends CustomPainter {
  _AtlasPinPainter({
    required this.camera,
    required this.controller,
    required this.spriteAtlas,
    required this.atlasGridSize,
    required this.pinSize,
    required this.coordinateMapper,
  }) : super(repaint: controller);

  final MapCamera camera;
  final PinLayerController controller;
  final ui.Image? spriteAtlas;
  final int atlasGridSize;
  final double pinSize;
  final LatLng Function(PoiIndexEntry poi) coordinateMapper;

  static Float32List _rstBuffer = Float32List(0);
  static Float32List _rectBuffer = Float32List(0);
  static Int32List _colorBuffer = Int32List(0);
  static final Map<(IconData, double), TextPainter> _glyphPainters =
      <(IconData, double), TextPainter>{};

  static final Paint _atlasPaint = Paint()..filterQuality = FilterQuality.medium;

  static final Paint _fillPaint = Paint()..style = PaintingStyle.fill;

  static final Paint _borderPaint = Paint()
    ..style = PaintingStyle.stroke
    ..strokeWidth = 2.2
    ..color = PalmGridTheme.textPrimary;

  static final Paint _foundBadgePaint = Paint()
    ..style = PaintingStyle.fill
    ..color = const Color(0xFF32B879);

  static final Paint _foundCheckPaint = Paint()
    ..style = PaintingStyle.stroke
    ..strokeWidth = 1.8
    ..strokeCap = StrokeCap.round
    ..strokeJoin = StrokeJoin.round
    ..color = Colors.white;

  void _ensureCapacity(int count) {
    final requiredFloats = count * 4;
    if (_rstBuffer.length < requiredFloats) {
      _rstBuffer = Float32List(requiredFloats);
      _rectBuffer = Float32List(requiredFloats);
    }
    if (_colorBuffer.length < count) {
      _colorBuffer = Int32List(count);
    }
  }

  @override
  void paint(Canvas canvas, Size size) {
    final pois = controller.visiblePois;
    if (pois.isEmpty) return;

    final bitset = controller.completedBitset;
    final selectedId = controller.selectedPoiId;
    final cullMargin = pinSize * 1.5;
    final minX = -cullMargin;
    final minY = -cullMargin;
    final maxX = size.width + cullMargin;
    final maxY = size.height + cullMargin;

    final atlas = spriteAtlas;
    if (atlas != null && atlasGridSize > 0) {
      _paintWithAtlas(
        canvas: canvas,
        size: size,
        atlas: atlas,
        pois: pois,
        bitset: bitset,
        selectedId: selectedId,
        selectionPulse: controller.selectionPulse,
        minX: minX,
        minY: minY,
        maxX: maxX,
        maxY: maxY,
      );
    } else {
      _paintVectorFallback(
        canvas: canvas,
        pois: pois,
        bitset: bitset,
        selectedId: selectedId,
        selectionPulse: controller.selectionPulse,
        minX: minX,
        minY: minY,
        maxX: maxX,
        maxY: maxY,
      );
    }
  }

  void _paintWithAtlas({
    required Canvas canvas,
    required Size size,
    required ui.Image atlas,
    required List<PoiIndexEntry> pois,
    required Uint8List bitset,
    required String? selectedId,
    required double selectionPulse,
    required double minX,
    required double minY,
    required double maxX,
    required double maxY,
  }) {
    _ensureCapacity(pois.length);

    final cellWidth = atlas.width / atlasGridSize;
    final cellHeight = atlas.height / atlasGridSize;
    final scale = pinSize / cellWidth;
    final halfPin = pinSize * 0.5;

    var visibleCount = 0;
    Offset? selectedOffset;

    for (final poi in pois) {
      final pos = camera.latLngToScreenOffset(coordinateMapper(poi));
      if (pos.dx < minX || pos.dx > maxX || pos.dy < minY || pos.dy > maxY) {
        continue;
      }

      final spriteIdx =
          poi.category.spriteIndex % (atlasGridSize * atlasGridSize);
      final col = spriteIdx % atlasGridSize;
      final row = spriteIdx ~/ atlasGridSize;
      final floatOffset = visibleCount * 4;

      _rstBuffer[floatOffset] = scale;
      _rstBuffer[floatOffset + 1] = 0.0;
      _rstBuffer[floatOffset + 2] = pos.dx - halfPin;
      _rstBuffer[floatOffset + 3] = pos.dy - halfPin;

      final left = col * cellWidth;
      final top = row * cellHeight;
      _rectBuffer[floatOffset] = left;
      _rectBuffer[floatOffset + 1] = top;
      _rectBuffer[floatOffset + 2] = left + cellWidth;
      _rectBuffer[floatOffset + 3] = top + cellHeight;

      final isCompleted = isPoiCompletedInBitset(bitset, poi.idx);
      _colorBuffer[visibleCount] = isCompleted ? 0x77FFFFFF : 0xFFFFFFFF;

      if (poi.id == selectedId) {
        selectedOffset = pos;
      }

      visibleCount++;
    }

    if (visibleCount == 0) return;

    canvas.drawRawAtlas(
      atlas,
      Float32List.sublistView(_rstBuffer, 0, visibleCount * 4),
      Float32List.sublistView(_rectBuffer, 0, visibleCount * 4),
      Int32List.sublistView(_colorBuffer, 0, visibleCount),
      BlendMode.modulate,
      Offset.zero & size,
      _atlasPaint,
    );

    for (final poi in pois) {
      final pos = camera.latLngToScreenOffset(coordinateMapper(poi));
      if (pos.dx < minX || pos.dx > maxX || pos.dy < minY || pos.dy > maxY) {
        continue;
      }
      _drawMarkerOverlay(
        canvas,
        pos,
        poi,
        isPoiCompletedInBitset(bitset, poi.idx),
      );
    }

    if (selectedOffset != null) {
      _drawSelectionPulse(
        canvas,
        selectedOffset,
        halfPin + 4.0,
        selectionPulse,
      );
    }
  }

  void _drawSelectionPulse(
    Canvas canvas,
    Offset center,
    double baseRadius,
    double pulse,
  ) {
    final radius = baseRadius + pulse * 10;
    final alpha = (1 - pulse * 0.65).clamp(0.25, 1.0).toDouble();
    final glow = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 7
      ..color = const Color(0xFF76F5D6).withValues(alpha: alpha * 0.22);
    final neon = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.5
      ..color = const Color(0xFF76F5D6).withValues(alpha: alpha);
    canvas.drawCircle(center, radius, glow);
    canvas.drawCircle(center, radius, neon);
  }

  void _drawMarkerOverlay(
    Canvas canvas,
    Offset position,
    PoiIndexEntry poi,
    bool isCompleted,
  ) {
    final icon = _categoryIcon(poi.category);
    final fontSize = pinSize * 0.42;
    final painter = _glyphPainters.putIfAbsent((icon, fontSize), () {
      return TextPainter(
        text: TextSpan(
          text: String.fromCharCode(icon.codePoint),
          style: TextStyle(
            color: Colors.white,
            fontFamily: icon.fontFamily,
            package: icon.fontPackage,
            fontSize: fontSize,
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
    });
    painter.paint(
      canvas,
      Offset(
        position.dx - painter.width / 2,
        position.dy - painter.height / 2,
      ),
    );

    if (isCompleted) {
      final badgeCenter = Offset(
        position.dx + pinSize * 0.32,
        position.dy + pinSize * 0.3,
      );
      final badgeRadius = pinSize * 0.19;
      canvas.drawCircle(badgeCenter, badgeRadius, _foundBadgePaint);
      final check = Path()
        ..moveTo(
          badgeCenter.dx - badgeRadius * 0.45,
          badgeCenter.dy + badgeRadius * 0.02,
        )
        ..lineTo(
          badgeCenter.dx - badgeRadius * 0.1,
          badgeCenter.dy + badgeRadius * 0.38,
        )
        ..lineTo(
          badgeCenter.dx + badgeRadius * 0.48,
          badgeCenter.dy - badgeRadius * 0.38,
        );
      canvas.drawPath(check, _foundCheckPaint);
    }
  }

  IconData _categoryIcon(PoiCategory category) {
    switch (category) {
      case PoiCategory.safe:
        return Icons.lock_outline;
      case PoiCategory.keypadDoor:
      case PoiCategory.weapon:
      case PoiCategory.shootingRange:
      case PoiCategory.shop:
        return Icons.build_outlined;
      case PoiCategory.collectibleCard:
      case PoiCategory.cocaineFlamingo:
      case PoiCategory.publication:
      case PoiCategory.meditation:
        return Icons.star_outline;
      case PoiCategory.missable:
      case PoiCategory.wainkScan:
        return Icons.help_outline;
      case PoiCategory.underwater:
        return Icons.water_drop_outlined;
      default:
        return Icons.place_outlined;
    }
  }

  void _paintVectorFallback({
    required Canvas canvas,
    required List<PoiIndexEntry> pois,
    required Uint8List bitset,
    required String? selectedId,
    required double selectionPulse,
    required double minX,
    required double minY,
    required double maxX,
    required double maxY,
  }) {
    final radius = pinSize * 0.42;
    Offset? selectedOffset;

    for (final poi in pois) {
      final pos = camera.latLngToScreenOffset(coordinateMapper(poi));
      if (pos.dx < minX || pos.dx > maxX || pos.dy < minY || pos.dy > maxY) {
        continue;
      }

      final isCompleted = isPoiCompletedInBitset(bitset, poi.idx);
      final baseColor = _categoryColor(poi.category);
      _fillPaint.color =
          isCompleted ? baseColor.withValues(alpha: 0.45) : baseColor;

      canvas.drawCircle(pos, radius, _fillPaint);
      canvas.drawCircle(pos, radius, _borderPaint);
      _drawMarkerOverlay(canvas, pos, poi, isCompleted);

      if (poi.id == selectedId) {
        selectedOffset = pos;
      }
    }

    if (selectedOffset != null) {
      _drawSelectionPulse(
        canvas,
        selectedOffset,
        radius + 4.5,
        selectionPulse,
      );
    }
  }

  Color _categoryColor(PoiCategory category) {
    switch (category) {
      case PoiCategory.safe:
        return const Color(0xFFFFD54F);
      case PoiCategory.keypadDoor:
        return PalmGridTheme.oceanAccent;
      case PoiCategory.missable:
        return const Color(0xFFFF5252);
      case PoiCategory.underwater:
        return const Color(0xFF4FC3F7);
      case PoiCategory.wainkScan:
        return const Color(0xFFBA68C8);
      case PoiCategory.collectibleCard:
      case PoiCategory.cocaineFlamingo:
      case PoiCategory.publication:
      case PoiCategory.meditation:
        return PalmGridTheme.coralAccent;
      default:
        return const Color(0xFF81C784);
    }
  }

  @override
  bool shouldRepaint(covariant _AtlasPinPainter oldDelegate) {
    return oldDelegate.camera != camera ||
        oldDelegate.spriteAtlas != spriteAtlas ||
        oldDelegate.pinSize != pinSize;
  }
}
