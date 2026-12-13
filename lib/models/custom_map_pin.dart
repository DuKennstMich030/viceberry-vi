import 'package:flutter/foundation.dart';

@immutable
class CustomMapPin {
  const CustomMapPin({
    required this.id,
    required this.name,
    required this.x,
    required this.y,
  });

  factory CustomMapPin.fromJson(Map<String, dynamic> json) {
    return CustomMapPin(
      id: json['id'] as String,
      name: json['name'] as String,
      x: (json['x'] as num).toDouble().clamp(0, 1000).toDouble(),
      y: (json['y'] as num).toDouble().clamp(0, 1000).toDouble(),
    );
  }

  final String id;
  final String name;
  final double x;
  final double y;

  Map<String, Object> toJson() => <String, Object>{
        'id': id,
        'name': name,
        'x': x,
        'y': y,
      };
}
