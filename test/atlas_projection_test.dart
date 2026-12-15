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
    expect(matrix.storage[12], closeTo(130, 0.001));
    expect(matrix.storage[13], closeTo(310, 0.001));
  });

  test('begrenzt Kamerasprünge an allen vier Kartenrändern', () {
    for (final point in const [
      Offset(0, 0),
      Offset(1000, 0),
      Offset(0, 1000),
      Offset(1000, 1000),
    ]) {
      final matrix = AtlasProjection.focusMatrix(viewport, point, 2);
      expect(matrix.storage[12], inInclusiveRange(-1640, 0));
      expect(matrix.storage[13], inInclusiveRange(-1280, 0));
    }
  });

  test('ungültige Matrizen fallen auf die Gesamtansicht zurück', () {
    final invalid = Matrix4.identity()..storage[12] = double.nan;
    final matrix = AtlasProjection.clampMatrix(viewport, invalid);
    expect(matrix.storage.every((value) => value.isFinite), isTrue);
    expect(matrix.storage[0], closeTo(AtlasProjection.fitScale(viewport), 0.0001));
  });

  test('Nullgröße und ungültiger Zoom erzeugen keine ungültige Matrix', () {
    expect(
      AtlasProjection.clampMatrix(Size.zero, Matrix4.zero())
          .storage.every((value) => value.isFinite),
      isTrue,
    );
    for (final scale in [0.0, -1.0, double.infinity, double.nan]) {
      final matrix = Matrix4.identity()..storage[0] = scale;
      final result = AtlasProjection.clampMatrix(viewport, matrix);
      expect(result.storage.every((value) => value.isFinite), isTrue);
      expect(result.storage[0], closeTo(AtlasProjection.fitScale(viewport), 0.0001));
    }
  });

  test('Zoom wird auch nach unten begrenzt', () {
    final matrix = Matrix4.identity()..storage[0] = 0.01;
    final result = AtlasProjection.clampMatrix(
      viewport, matrix, minScale: 0.2, maxScale: 6,
    );
    expect(result.storage[0], 0.2);
    expect(AtlasProjection(result).scale, 0.2);
  });
}
