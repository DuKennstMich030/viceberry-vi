import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'atlas_projection.dart';
import 'leonida_geometry.dart';

class DistrictProgress {
  const DistrictProgress(this.district, this.completed, this.total);

  final LeonidaDistrict district;
  final int completed;
  final int total;
}

class DistrictHeatPainter extends CustomPainter {
  DistrictHeatPainter(this.transform, this.districts) : super(repaint: transform);

  final TransformationController transform;
  final List<DistrictProgress> districts;

  @override
  void paint(Canvas canvas, Size size) {
    final projection = AtlasProjection(transform.value);
    for (final item in districts) {
      if (item.total == 0) continue;
      final center = projection.project(item.district.center.dx, item.district.center.dy);
      final fraction = item.completed / item.total;
      final color = Color.lerp(const Color(0xFFFF805F), const Color(0xFF49D6A3), fraction)!;
      final radius = 120 * AtlasProjection.worldScale * projection.scale;
      canvas.drawCircle(center, radius, Paint()..color = color.withValues(alpha: 0.10));
      final ring = Rect.fromCircle(center: center, radius: 13);
      canvas.drawCircle(center, 15, Paint()..color = const Color(0xD90B0F19));
      canvas.drawArc(ring, 0, math.pi * 2, false,
          Paint()..color = Colors.white24..style = PaintingStyle.stroke..strokeWidth = 3);
      canvas.drawArc(ring, -math.pi / 2, math.pi * 2 * fraction, false,
          Paint()..color = color..style = PaintingStyle.stroke..strokeWidth = 3);
      final text = TextPainter(
        text: TextSpan(text: '${(fraction * 100).round()}%',
            style: const TextStyle(color: Colors.white, fontSize: 8, fontWeight: FontWeight.bold)),
        textDirection: TextDirection.ltr,
      )..layout();
      text.paint(canvas, center - Offset(text.width / 2, text.height / 2));
      text.dispose();
    }
  }

  @override
  bool shouldRepaint(covariant DistrictHeatPainter oldDelegate) =>
      oldDelegate.transform != transform || oldDelegate.districts != districts;
}

class TacticalRoutePainter extends CustomPainter {
  TacticalRoutePainter(this.transform, this.origin, this.stops)
      : super(repaint: transform);

  final TransformationController transform;
  final Offset origin;
  final List<Offset> stops;
  static final List<TextPainter> _numbers = List.generate(5, (index) {
    return TextPainter(
      text: TextSpan(text: '${index + 1}',
          style: const TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.bold)),
      textDirection: TextDirection.ltr,
    )..layout();
  });

  @override
  void paint(Canvas canvas, Size size) {
    if (stops.isEmpty) return;
    final projection = AtlasProjection(transform.value);
    final start = projection.project(origin.dx, origin.dy);
    final path = Path()..moveTo(start.dx, start.dy);
    for (final stop in stops) {
      final point = projection.project(stop.dx, stop.dy);
      path.lineTo(point.dx, point.dy);
    }
    canvas.drawPath(path, Paint()..color = const Color(0x990B0F19)
      ..style = PaintingStyle.stroke..strokeWidth = 7..strokeJoin = StrokeJoin.round);
    canvas.drawPath(path, Paint()..color = const Color(0xFF00F0FF)
      ..style = PaintingStyle.stroke..strokeWidth = 3..strokeJoin = StrokeJoin.round);
    for (var i = 0; i < stops.length && i < _numbers.length; i++) {
      final point = projection.project(stops[i].dx, stops[i].dy);
      canvas.drawCircle(point, 11, Paint()..color = const Color(0xFF0B0F19));
      canvas.drawCircle(point, 11, Paint()..color = const Color(0xFF00F0FF)
        ..style = PaintingStyle.stroke..strokeWidth = 2);
      final text = _numbers[i];
      text.paint(canvas, point - Offset(text.width / 2, text.height / 2));
    }
  }

  @override
  bool shouldRepaint(covariant TacticalRoutePainter oldDelegate) =>
      oldDelegate.transform != transform || oldDelegate.origin != origin ||
      oldDelegate.stops != stops;
}

class RadarPingPainter extends CustomPainter {
  RadarPingPainter(this.transform, this.animation, this.targets)
      : super(repaint: Listenable.merge([transform, animation]));

  final TransformationController transform;
  final AnimationController animation;
  final List<Offset> targets;

  @override
  void paint(Canvas canvas, Size size) {
    if (!animation.isAnimating) return;
    final projection = AtlasProjection(transform.value);
    final phase = (animation.value * 3) % 1;
    final paint = Paint()..style = PaintingStyle.stroke..strokeWidth = 2
      ..color = const Color(0xFF00F0FF).withValues(alpha: 1 - phase);
    for (final target in targets) {
      final point = projection.project(target.dx, target.dy);
      canvas.drawCircle(point, 14 + phase * 25, paint);
      canvas.drawCircle(point, 10 + phase * 12, paint);
    }
  }

  @override
  bool shouldRepaint(covariant RadarPingPainter oldDelegate) =>
      oldDelegate.transform != transform || oldDelegate.animation != animation ||
      oldDelegate.targets != targets;
}
