import 'package:flutter/material.dart';

abstract final class TacticalTheme {
  static const Color slate = Color(0xF00B0F19);
  static const Color slateRaised = Color(0xFF121826);
  static const Color oceanBlue = Color(0xFF49B6D8);
  static const Color warmCoral = Color(0xFFFF805F);
  static const Color borderOuter = Color(0x663DA1BE);
  static const Color borderInner = Color(0x33FFFFFF);
  static const Color textPrimary = Color(0xFFF2F5F8);
  static const Color textSecondary = Color(0xFF9FB0C2);
  static const double cardRadius = 12;

  static BoxDecoration cardDecoration({
    Color accent = oceanBlue,
    double radius = cardRadius,
  }) =>
      BoxDecoration(
        color: slate,
        borderRadius: BorderRadius.circular(radius),
        border: Border.all(color: accent.withValues(alpha: 0.55), width: 1.5),
        boxShadow: const <BoxShadow>[
          BoxShadow(
            color: borderInner,
            blurRadius: 0,
            spreadRadius: 0,
            offset: Offset(0, 1),
          ),
        ],
      );
}
