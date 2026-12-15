import 'dart:math' as math;

import 'package:flutter/widgets.dart';

/// Einzige Koordinatenebene der Leonida-Karte.
///
/// Kartenraum `0..1000` entspricht dem festen 1000 x 1000-Weltraum.
/// Basiskarte, Route, Pins und Hit-Tests
/// projizieren ausschließlich über dieselbe [TransformationController]-Matrix.
class AtlasProjection {
  const AtlasProjection(this.matrix);

  static const double mapExtent = 1000;
  static const double worldScale = 1.0;
  static const double worldSize = mapExtent * worldScale;

  final Matrix4 matrix;

  double get scale => matrix.storage[0].abs();

  double mapRadiusForScreenRadius(double radiusPx) {
    final effectiveScale = scale * worldScale;
    if (!radiusPx.isFinite || radiusPx <= 0 ||
        !effectiveScale.isFinite || effectiveScale <= 0) {
      return 0;
    }
    return radiusPx / effectiveScale;
  }

  /// Kartenkoordinate (0..1000) -> Bildschirmposition im Viewport.
  Offset project(double x, double y) => MatrixUtils.transformPoint(
        matrix,
        Offset(x * worldScale, y * worldScale),
      );

  /// Bildschirmposition -> Kartenkoordinate (0..1000); `null` bei singulärer Matrix.
  Offset? unproject(Offset screen) {
    final inverse = Matrix4.tryInvert(matrix);
    if (inverse == null) return null;
    final world = MatrixUtils.transformPoint(inverse, screen);
    return Offset(world.dx / worldScale, world.dy / worldScale);
  }

  /// Returns the map-space rectangle currently visible in a viewport.
  static Rect? visibleMapRect(Matrix4 matrix, Size viewport) {
    if (viewport.isEmpty ||
        !viewport.width.isFinite ||
        !viewport.height.isFinite ||
        matrix.storage.any((value) => !value.isFinite)) {
      return null;
    }
    final inverse = Matrix4.tryInvert(matrix);
    if (inverse == null) return null;
    final corners = <Offset>[
      Offset.zero,
      Offset(viewport.width, 0),
      Offset(0, viewport.height),
      Offset(viewport.width, viewport.height),
    ].map((point) {
      final world = MatrixUtils.transformPoint(inverse, point);
      return Offset(world.dx / worldScale, world.dy / worldScale);
    }).toList(growable: false);
    if (corners.any((point) => !point.dx.isFinite || !point.dy.isFinite)) {
      return null;
    }
    return Rect.fromLTRB(
      corners.map((point) => point.dx).reduce((a, b) => a < b ? a : b),
      corners.map((point) => point.dy).reduce((a, b) => a < b ? a : b),
      corners.map((point) => point.dx).reduce((a, b) => a > b ? a : b),
      corners.map((point) => point.dy).reduce((a, b) => a > b ? a : b),
    );
  }

  static bool intersectsVisibleRect(Rect geometryBounds, Rect visibleRect) =>
      geometryBounds.overlaps(visibleRect);

  /// Keeps world-space strokes at a stable logical width on screen.
  static double inverseScaleStrokeWidth(double logicalWidth, double scale) {
    if (!logicalWidth.isFinite || logicalWidth <= 0) return 0;
    if (!scale.isFinite || scale <= 0) return logicalWidth;
    return logicalWidth / scale;
  }

  /// Mildly compensates cached labels without making them grow at deep zoom.
  static double dampedLabelScale(double scale) {
    if (!scale.isFinite || scale <= 0) return 1;
    return (1 / math.pow(scale, 0.18)).clamp(0.78, 1.08).toDouble();
  }

  /// Screen-space marker diameter at a given zoom.
  static double pinSizeForScale(double baseSize, double scale) {
    if (!scale.isFinite || scale <= 0) return baseSize;
    return baseSize * (0.75 + 0.25 * scale).clamp(0.82, 1.2).toDouble();
  }

  /// Skalierung, bei der die ganze Welt (mit [padding] Rand) im Viewport liegt.
  static double fitScale(Size viewport, {double padding = 0.04}) {
    final shortest = math.min(viewport.width, viewport.height);
    if (!shortest.isFinite || shortest <= 0) return 1;
    return shortest * (1 - padding * 2) / worldSize;
  }

  /// Matrix: Skalierung [scale], Kartenpunkt [mapPoint] exakt in der Viewport-Mitte.
  static Matrix4 focusMatrix(Size viewport, Offset mapPoint, double scale) {
    final tx = viewport.width / 2 - mapPoint.dx * worldScale * scale;
    final ty = viewport.height / 2 - mapPoint.dy * worldScale * scale;
    return clampMatrix(viewport, Matrix4(
      scale, 0, 0, 0, //
      0, scale, 0, 0,
      0, 0, 1, 0,
      tx, ty, 0, 1,
    ));
  }

  /// Hält die Welt an jeder Achse im Sichtfenster; kleinere Welten sind zentriert.
  static Matrix4 clampMatrix(
    Size viewport,
    Matrix4 matrix, {
    double minScale = 0,
    double maxScale = double.infinity,
  }) {
    if (!viewport.width.isFinite || !viewport.height.isFinite ||
        viewport.width <= 0 || viewport.height <= 0) {
      return Matrix4.identity();
    }
    final rawScale = matrix.storage[0];
    if (!rawScale.isFinite || rawScale <= 0 ||
        !matrix.storage[12].isFinite || !matrix.storage[13].isFinite) {
      return fitMatrix(viewport, maxScale: maxScale);
    }
    final lower = minScale.isFinite && minScale > 0 ? minScale : 0.0;
    final upper = maxScale.isFinite && maxScale > 0
        ? math.max(lower, maxScale)
        : double.infinity;
    final scale = rawScale.clamp(lower, upper).toDouble();
    final extent = worldSize * scale;
    double axis(double offset, double size) => extent <= size
        ? (size - extent) / 2
        : offset.clamp(size - extent, 0.0).toDouble();
    return Matrix4(
      scale, 0, 0, 0,
      0, scale, 0, 0,
      0, 0, 1, 0,
      axis(matrix.storage[12], viewport.width),
      axis(matrix.storage[13], viewport.height), 0, 1,
    );
  }

  /// Mathematisch exakte Einpassung der gesamten Leonida-Insel.
  static Matrix4 fitMatrix(
    Size viewport, {
    double maxScale = double.infinity,
  }) {
    final fit = fitScale(viewport);
    final scale = maxScale.isFinite && maxScale > 0
        ? fit.clamp(0.0, maxScale).toDouble()
        : fit;
    if (!viewport.width.isFinite || !viewport.height.isFinite ||
        viewport.width <= 0 || viewport.height <= 0) {
      return Matrix4.identity();
    }
    final offsetX = (viewport.width - worldSize * scale) / 2;
    final offsetY = (viewport.height - worldSize * scale) / 2;
    return Matrix4(
      scale, 0, 0, 0,
      0, scale, 0, 0,
      0, 0, 1, 0,
      offsetX, offsetY, 0, 1,
    );
  }

  /// Lineare Interpolation zweier Skalierungs-/Translations-Matrizen.
  static Matrix4 lerp(Matrix4 a, Matrix4 b, double t) {
    final sa = a.storage[0];
    final sb = b.storage[0];
    final s = sa + (sb - sa) * t;
    final tx = a.storage[12] + (b.storage[12] - a.storage[12]) * t;
    final ty = a.storage[13] + (b.storage[13] - a.storage[13]) * t;
    return Matrix4(
      s, 0, 0, 0, //
      0, s, 0, 0,
      0, 0, 1, 0,
      tx, ty, 0, 1,
    );
  }
}
