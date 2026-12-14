import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:palmgrid_guide/widgets/map/atlas_projection.dart';

void main() {
  const viewport = Size(360, 720);

  test('zentriert eine kleinere Karte trotz extremer Verschiebung', () {
    final matrix = AtlasProjection.clampMatrix(
      viewport,
      AtlasProjection.focusMatrix(viewport, const Offset(0, 0), 0.1),
    );
    expect(matrix.storage[12], closeTo(120, 0.001));
    expect(matrix.storage[13], closeTo(300, 0.001));
  });

  test('begrenzt Kamerasprünge an allen vier Kartenrändern', () {
    for (final point in const [
      Offset(0, 0),
      Offset(1000, 0),
      Offset(0, 1000),
      Offset(1000, 1000),
    ]) {
      final matrix = AtlasProjection.focusMatrix(viewport, point, 2);
      expect(matrix.storage[12], inInclusiveRange(-2040, 0));
      expect(matrix.storage[13], inInclusiveRange(-1680, 0));
    }
  });

  test('ungültige Matrizen fallen auf die Gesamtansicht zurück', () {
    final invalid = Matrix4.identity()..storage[12] = double.nan;
    final matrix = AtlasProjection.clampMatrix(viewport, invalid);
    expect(matrix.storage.every((value) => value.isFinite), isTrue);
    expect(matrix.storage[0], closeTo(AtlasProjection.fitScale(viewport), 0.0001));
  });
}
