import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:palmgrid_guide/models/poi_model.dart';
import 'package:palmgrid_guide/models/simulation_catalog.dart';
import 'package:palmgrid_guide/utils/vehicle_search.dart';
import 'package:palmgrid_guide/widgets/map/atlas_geometry_cache.dart';
import 'package:palmgrid_guide/widgets/map/atlas_pin_layer.dart';
import 'package:palmgrid_guide/widgets/map/atlas_projection.dart';

void main() {
  test('visible map rect inverts camera translation and zoom', () {
    const viewport = Size(360, 720);
    final matrix = AtlasProjection.focusMatrix(
      viewport,
      const Offset(500, 500),
      2,
    );
    final visible = AtlasProjection.visibleMapRect(matrix, viewport);

    expect(visible, isNotNull);
    expect(visible!.center.dx, closeTo(500, 0.001));
    expect(visible.center.dy, closeTo(500, 0.001));
    expect(visible.width, closeTo(180, 0.001));
    expect(visible.height, closeTo(360, 0.001));
    expect(
      AtlasProjection.intersectsVisibleRect(
        const Rect.fromLTRB(490, 490, 510, 510),
        visible,
      ),
      isTrue,
    );
    expect(
      AtlasProjection.intersectsVisibleRect(
        const Rect.fromLTRB(900, 900, 920, 920),
        visible,
      ),
      isFalse,
    );
  });

  test('camera matrix enforces the six-times scale ceiling', () {
    const viewport = Size(360, 720);
    final requested = AtlasProjection.focusMatrix(
      viewport,
      const Offset(500, 500),
      8,
    );
    final capped = AtlasProjection.clampMatrix(
      viewport,
      requested,
      maxScale: 6,
    );

    expect(AtlasProjection(capped).scale, 6);
  });

  test('underwater geometry is cached at the source POI position', () {
    const point = Offset(735.5, 234);
    final geometry = AtlasGeometryCache.forStyle(
      AtlasStyle.tacticalDark,
      underwaterPoints: const <Offset>[point],
    );
    final worldPoint = point * AtlasProjection.worldScale;

    expect(geometry.waterPockets, hasLength(1));
    expect(geometry.waterPockets.single.bounds.contains(worldPoint), isTrue);
  });

  test('inverse-scale strokes keep their screen width through deep zoom', () {
    for (final scale in <double>[1, 1.35, 1.7, 3, 6]) {
      final worldWidth =
          AtlasProjection.inverseScaleStrokeWidth(1.5, scale);
      expect(worldWidth * scale, closeTo(1.5, 0.0001));
      expect(
        AtlasProjection.dampedLabelScale(scale),
        inInclusiveRange(0.78, 1.08),
      );
    }
  });

  test('pin hit testing keeps a 44px radius from 1x through 6x', () {
    const viewport = Size(360, 720);
    const poi = PoiIndexEntry(
      id: 'hit-target',
      idx: 0,
      x: 500,
      y: 500,
      category: PoiCategory.safe,
      regionId: 'test',
      spoilerTier: 0,
      storyChapter: 0,
      isMissable: false,
    );
    for (final scale in <double>[1, 2, 4, 6]) {
      final matrix = AtlasProjection.focusMatrix(
        viewport,
        const Offset(500, 500),
        scale,
      );
      final projection = AtlasProjection(matrix);
      final pin = projection.project(poi.x, poi.y);
      expect(
        AtlasPinLayer.hitTestPoi(
          projection: projection,
          tapScreenOffset: pin + const Offset(43, 0),
          visiblePois: const <PoiIndexEntry>[poi],
        ),
        same(poi),
      );
      expect(
        AtlasPinLayer.hitTestPoi(
          projection: projection,
          tapScreenOffset: pin + const Offset(45, 0),
          visiblePois: const <PoiIndexEntry>[poi],
        ),
        isNull,
      );
    }
  });

  test('pin hit testing selects the closest visible pin, not the first', () {
    const first = PoiIndexEntry(
      id: 'first',
      idx: 0,
      x: 500,
      y: 500,
      category: PoiCategory.safe,
      regionId: 'starfish',
      spoilerTier: 0,
      storyChapter: 0,
      isMissable: false,
    );
    const second = PoiIndexEntry(
      id: 'second',
      idx: 1,
      x: 510,
      y: 500,
      category: PoiCategory.safe,
      regionId: 'starfish',
      spoilerTier: 0,
      storyChapter: 0,
      isMissable: false,
    );
    for (final scale in <double>[0.7, 1, 4]) {
      final projection = AtlasProjection(
        AtlasProjection.focusMatrix(
          const Size(360, 720),
          const Offset(500, 500),
          scale,
        ),
      );
      for (final poi in <PoiIndexEntry>[first, second]) {
        expect(
          AtlasPinLayer.hitTestPoi(
            projection: projection,
            tapScreenOffset: projection.project(poi.x, poi.y),
            visiblePois: const <PoiIndexEntry>[first, second],
          ),
          same(poi),
        );
      }
    }
  });

  testWidgets('status bar inset preserves viewport-local pin hit testing', (tester) async {
    final key = GlobalKey();
    await tester.pumpWidget(
      MediaQuery(
        data: const MediaQueryData(size: Size(360, 720), padding: EdgeInsets.only(top: 24)),
        child: Directionality(
          textDirection: TextDirection.ltr,
          child: SafeArea(
            bottom: false,
            child: ClipRect(child: SizedBox(key: key, width: 360, height: 696)),
          ),
        ),
      ),
    );
    final box = key.currentContext!.findRenderObject()! as RenderBox;
    const point = Offset(500, 500);
    for (final scale in <double>[1, 2, 4, 6]) {
      final projection = AtlasProjection(
        AtlasProjection.focusMatrix(box.size, point, scale),
      );
      final screen = projection.project(point.dx, point.dy);
      final local = box.globalToLocal(box.localToGlobal(screen));
      final result = projection.unproject(local)!;
      expect(result.dx, closeTo(point.dx, 0.001));
      expect(result.dy, closeTo(point.dy, 0.001));
    }
  });

  test('vehicle search handles workshop synonyms and dynamic counts', () {
    final vehicles = <CatalogVehicle>[
      _vehicle('Vapid Nightfang GT', VehicleClass.supercar),
      _vehicle('Pegassi Reef Rider', VehicleClass.bike),
      _vehicle('Speedophile Marlin X', VehicleClass.boat),
    ];

    for (final synonym in VehicleSearch.workshopSynonyms) {
      expect(VehicleSearch.isWorkshopQuery(synonym), isTrue);
      expect(VehicleSearch.matchingVehicles(synonym, vehicles), hasLength(3));
    }
    expect(VehicleSearch.workshopLabel(vehicles.length),
        'Taktik-Werkstatt (3 Fahrzeuge)');
    expect(
      VehicleSearch.matchingVehicles('  PEGASSI ', vehicles).single.name,
      'Pegassi Reef Rider',
    );
    expect(
      VehicleSearch.normalize('  FÜHRUNG  '),
      'fuehrung',
    );
  });
}

CatalogVehicle _vehicle(String name, VehicleClass vehicleClass) =>
    CatalogVehicle(
      name: name,
      vehicleClass: vehicleClass,
      topSpeedKmh: 200,
      price: 100000,
      speed: 50,
      acceleration: 50,
      handling: 50,
      armor: 50,
    );
