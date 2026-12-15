import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import '../../app.dart';
import '../../models/poi_model.dart';
import '../../providers/map_filter_provider.dart';
import 'atlas_projection.dart';

/// Hochperformanter Custom-Canvas-Pin-Layer für 500 bis 5.000+ Karten-Marker.
///
/// Nutzt bei geladenem 512×512-Sprite-Atlas einen einzigen GPU-Batch-Aufruf
/// (`Canvas.drawRawAtlas`) und fällt ohne Atlas-Datei auf den Vektor-Canvas zurück.
class AtlasPinLayer extends StatelessWidget {
  const AtlasPinLayer({
    required this.controller,
    required this.transform,
    required this.viewportSize,
    super.key,
    this.spriteAtlas,
    this.atlasGridSize = 8,
    this.pinSize = 20.0,
  });

  final PinLayerController controller;
  final TransformationController transform;
  final Size viewportSize;
  final ui.Image? spriteAtlas;
  final int atlasGridSize;
  final double pinSize;

  /// Ermittelt den nächstgelegenen sichtbaren Pin innerhalb von [hitRadiusPx].
  static PoiIndexEntry? hitTestPoi({
    required AtlasProjection projection,
    required Offset tapScreenOffset,
    required List<PoiIndexEntry> visiblePois,
    double hitRadiusPx = 44.0,
  }) {
    if (visiblePois.isEmpty) return null;
    final mapTap = projection.unproject(tapScreenOffset);
    if (mapTap == null) return null;
    final radius = projection.mapRadiusForScreenRadius(hitRadiusPx);
    var bestDistSq = radius * radius;
    PoiIndexEntry? nearest;

    for (final poi in visiblePois) {
      final dx = poi.x - mapTap.dx;
      final dy = poi.y - mapTap.dy;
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
    return IgnorePointer(
      child: RepaintBoundary(
        child: CustomPaint(
          size: viewportSize,
          painter: _AtlasPinPainter(
            transform: transform,
            controller: controller,
            spriteAtlas: spriteAtlas,
            atlasGridSize: atlasGridSize,
            pinSize: pinSize,
          ),
        ),
      ),
    );
  }
}

class _AtlasPinPainter extends CustomPainter {
  _AtlasPinPainter({
    required this.transform,
    required this.controller,
    required this.spriteAtlas,
    required this.atlasGridSize,
    required this.pinSize,
  }) : super(repaint: Listenable.merge(<Listenable>[controller, transform])) {
    final fontSize = pinSize * 0.42;
    for (final category in PoiCategory.values) {
      final icon = _categoryIcon(category);
      _glyphPainters.putIfAbsent((icon, fontSize), () => TextPainter(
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
      )..layout());
    }
  }

  final TransformationController transform;
  final PinLayerController controller;
  final ui.Image? spriteAtlas;
  final int atlasGridSize;
  final double pinSize;
  AtlasProjection _proj = AtlasProjection(Matrix4.identity());

  static Float32List _rstBuffer = Float32List(0);
  static Float32List _rectBuffer = Float32List(0);
  static Int32List _colorBuffer = Int32List(0);
  static final Map<(IconData, double), TextPainter> _glyphPainters =
      <(IconData, double), TextPainter>{};

  static final Paint _atlasPaint = Paint()..filterQuality = FilterQuality.medium;

  static final Paint _fillPaint = Paint()..style = PaintingStyle.fill;

  static final Paint _borderPaint = Paint()
    ..style = PaintingStyle.stroke
    ..strokeWidth = 1.5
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

  static final Paint _separatorRingPaint = Paint()
    ..style = PaintingStyle.stroke
    ..strokeWidth = 1.4
    ..color = const Color(0xFFEAF4FF);

  static final Paint _statusRingPaint = Paint()
    ..style = PaintingStyle.stroke
    ..strokeWidth = 1.5;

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
    _proj = AtlasProjection(transform.value);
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
      final pos = _proj.project(poi.x, poi.y);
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
      _colorBuffer[visibleCount] = isCompleted ? 0x61FFFFFF : 0xFFFFFFFF;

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
      final pos = _proj.project(poi.x, poi.y);
      if (pos.dx < minX || pos.dx > maxX || pos.dy < minY || pos.dy > maxY) {
        continue;
      }
      final completed = isPoiCompletedInBitset(bitset, poi.idx);
      if (completed) {
        canvas.saveLayer(
          Rect.fromCircle(center: pos, radius: pinSize),
          Paint()..color = Colors.white.withValues(alpha: 0.38),
        );
      }
      _drawMarkerOverlay(
        canvas,
        pos,
        poi,
        completed,
      );
      if (completed) canvas.restore();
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
    final radius = pinSize * 0.42;
    _fillPaint.color = const Color(0xFF0A1020);
    canvas.drawCircle(position, pinSize * 0.52, _fillPaint);
    canvas.drawCircle(position, pinSize * 0.5, _separatorRingPaint);
    _statusRingPaint.color = isCompleted
        ? const Color(0xFF46F2B1)
        : _categoryColor(poi.category);
    canvas.drawCircle(position, radius, _statusRingPaint);
    final fontSize = pinSize * 0.42;
    final painter = _glyphPainters[(icon, fontSize)]!;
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
      final pos = _proj.project(poi.x, poi.y);
      if (pos.dx < minX || pos.dx > maxX || pos.dy < minY || pos.dy > maxY) {
        continue;
      }

      final isCompleted = isPoiCompletedInBitset(bitset, poi.idx);
      final baseColor = _categoryColor(poi.category);
      if (isCompleted) {
        canvas.saveLayer(
          Rect.fromCircle(center: pos, radius: pinSize),
          Paint()..color = Colors.white.withValues(alpha: 0.38),
        );
      }
      _fillPaint.color = baseColor;

      canvas.drawCircle(pos, radius, _fillPaint);
      canvas.drawCircle(pos, radius, _borderPaint);
      _drawMarkerOverlay(canvas, pos, poi, isCompleted);
      if (isCompleted) canvas.restore();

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
        return const Color(0xFFFFC857);
      case PoiCategory.keypadDoor:
        return const Color(0xFF65D7FF);
      case PoiCategory.missable:
        return const Color(0xFFFF647C);
      case PoiCategory.underwater:
        return const Color(0xFF59D9FF);
      case PoiCategory.wainkScan:
        return const Color(0xFFCC9BFF);
      case PoiCategory.collectibleCard:
      case PoiCategory.cocaineFlamingo:
      case PoiCategory.publication:
      case PoiCategory.meditation:
        return const Color(0xFFFF86C8);
      default:
        return const Color(0xFF6FF0B1);
    }
  }

  @override
  bool shouldRepaint(covariant _AtlasPinPainter oldDelegate) {
    return oldDelegate.transform != transform ||
        oldDelegate.spriteAtlas != spriteAtlas ||
        oldDelegate.pinSize != pinSize;
  }
}
