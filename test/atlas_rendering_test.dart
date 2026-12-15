import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:palmgrid_guide/widgets/map/atlas_geometry_cache.dart';
import 'package:palmgrid_guide/widgets/map/atlas_projection.dart';
import 'package:palmgrid_guide/widgets/map/leonida_atlas_painter.dart';

void main() {
  test('marker size responds to zoom and remains bounded', () {
    final fit = AtlasProjection.pinSizeForScale(20, 0.3);
    final normal = AtlasProjection.pinSizeForScale(20, 1);
    final zoomed = AtlasProjection.pinSizeForScale(20, 4);
    expect(fit, lessThan(normal));
    expect(zoomed, greaterThan(normal));
    expect(AtlasProjection.pinSizeForScale(20, 100), 24);
    expect(AtlasProjection.pinSizeForScale(20, double.nan), 20);
  });

  test('labels move around obstacles and disappear if no space is free', () {
    const anchor = Offset(100, 100);
    const viewport = Rect.fromLTWH(0, 0, 200, 200);
    const size = Size(50, 10);
    final marker = Rect.fromCircle(center: anchor, radius: 10);
    final placed = AtlasLabelLayout.place(anchor, size, viewport, [marker])!;
    expect(placed.overlaps(marker), isFalse);
    expect(placed.center, isNot(anchor));
    expect(
      AtlasLabelLayout.place(anchor, size, viewport, [viewport]),
      isNull,
    );
    expect(
      AtlasLabelLayout.place(const Offset(500, 500), size, viewport, []),
      isNull,
    );
    expect(
      AtlasLabelLayout.place(anchor, size, viewport, [],
          occupiedLabels: [Rect.fromCenter(center: anchor, width: 10, height: 10)]),
      isNull,
    );
  });

  test('label scale and collision bounds track the map zoom', () {
    for (final (zoom, screen, local) in [
      (0.7, 0.7, 1.0),
      (1.0, 1.0, 1.0),
      (1.15, 1.0, 1 / 1.15),
      (2.0, 1.0, 0.5),
      (4.0, 1.0, 0.25),
    ]) {
      expect(AtlasLabelLayout.screenScale(zoom), closeTo(screen, 1e-10));
      expect(AtlasLabelLayout.canvasScale(zoom), closeTo(local, 1e-10));
      expect(zoom * AtlasLabelLayout.canvasScale(zoom), closeTo(screen, 1e-10));
      final rect = AtlasLabelLayout.place(
        const Offset(100, 100),
        Size(80 * screen, 10 * screen),
        const Rect.fromLTWH(0, 0, 200, 200),
        [],
      )!;
      expect(rect.width, closeTo(80 * screen + 6, 1e-10));
      expect(rect.height, closeTo(10 * screen + 6, 1e-10));
    }
  });

  testWidgets('cached labels use pin-free anchors at every zoom', (tester) async {
    final geometry = AtlasGeometryCache.forStyle(AtlasStyle.tacticalDark);
    final data = jsonDecode(File('assets/data/pois.json').readAsStringSync())
        as Map<String, dynamic>;
    final pois = (data['pois'] as List<dynamic>).cast<Map<String, dynamic>>();
    for (final label in geometry.labels) {
      final text = label.fill.text!.toPlainText();
      if (label.minor) {
        expect(AtlasLabelLayout.visibleAtScale(label, 1.149), isFalse, reason: text);
        expect(AtlasLabelLayout.visibleAtScale(label, 1.15), isTrue, reason: text);
      }
      for (var tenth = 7; tenth <= 40; tenth++) {
        final scale = tenth / 10;
        final screenScale = AtlasLabelLayout.screenScale(scale);
        final bounds = Rect.fromCenter(
          center: label.position * scale,
          width: label.fill.width * screenScale,
          height: label.fill.height * screenScale,
        ).inflate(3);
        final radius = AtlasProjection.pinSizeForScale(20, scale) * 0.52 + 2;
        for (final poi in pois) {
          final center = Offset(
            (poi['x'] as num).toDouble() * scale,
            (poi['y'] as num).toDouble() * scale,
          );
          expect(bounds.overlaps(Rect.fromCircle(center: center, radius: radius)),
              isFalse, reason: '$text at $scale overlaps ${poi['id']}');
        }
      }
    }
    final atlantic = geometry.labels.singleWhere(
      (label) => label.fill.text!.toPlainText() == 'ATLANTIC',
    );
    expect(atlantic.minor, isTrue);
  });

  testWidgets('curved coastline scales in the same map coordinate plane',
      (tester) async {
    final normal = AtlasGeometryCache.forStyle(AtlasStyle.tacticalDark);
    final doubled = AtlasGeometryCache.forStyle(
      AtlasStyle.tacticalDark,
      logicalWorldSize: 2000,
    );
    final first = normal.landmasses.first.path.computeMetrics().first;
    final second = doubled.landmasses.first.path.computeMetrics().first;
    expect(second.length, closeTo(first.length * 2, first.length * 0.002 + 1));
    for (final fraction in [0.1, 0.35, 0.7, 0.95]) {
      final a = first.getTangentForOffset(first.length * fraction)!.position;
      final b = second.getTangentForOffset(second.length * fraction)!.position;
      expect(b.dx, closeTo(a.dx * 2, 5));
      expect(b.dy, closeTo(a.dy * 2, 5));
    }
    for (final point in [const Offset(400, 400), const Offset(900, 400)]) {
      expect(
        doubled.landmasses.first.path.contains(point * 2),
        normal.landmasses.first.path.contains(point),
      );
    }
  });
}
