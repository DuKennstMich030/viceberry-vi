import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:palmgrid_guide/models/poi_model.dart';
import 'package:palmgrid_guide/providers/map_filter_provider.dart';
import 'package:palmgrid_guide/utils/map_radar.dart';

void main() {
  const pins = <PoiIndexEntry>[
    PoiIndexEntry(id: 'a', idx: 0, x: 1, y: 1, category: PoiCategory.safe,
        regionId: 'test', spoilerTier: 0, storyChapter: 0, isMissable: false),
    PoiIndexEntry(id: 'b', idx: 1, x: 2, y: 2, category: PoiCategory.safe,
        regionId: 'test', spoilerTier: 0, storyChapter: 0, isMissable: false),
    PoiIndexEntry(id: 'c', idx: 2, x: 3, y: 3, category: PoiCategory.safe,
        regionId: 'test', spoilerTier: 0, storyChapter: 0, isMissable: false),
  ];

  test('radar removes hidden and completed targets', () {
    expect(reconcileRadarTargets(pins, pins.sublist(1), Uint8List(1), {}), [pins[1], pins[2]]);
    expect(reconcileRadarTargets(pins, pins, Uint8List.fromList([2]), {'c'}), [pins[0]]);
    expect(reconcileRadarTargets(pins, [], Uint8List(1), {}), isEmpty);
  });

  test('cycling is safe for zero through three targets', () {
    expect(nextRadarIndex(0, 0), 0);
    expect(nextRadarIndex(0, 1), 0);
    expect(nextRadarIndex(0, 2), 1);
    expect(nextRadarIndex(1, 2), 0);
    expect(nextRadarIndex(1, 3), 2);
    expect(nextRadarIndex(2, 3), 0);
  });

  test('formats radar distances in German', () {
    expect(formatRadarDistance(0.45), '450 m');
    expect(formatRadarDistance(1), '1,0 km');
    expect(formatRadarDistance(2.4), '2,4 km');
  });

  test('counts selected filter types, not catalog categories', () {
    final defaults = MapFilterState(activeCategoryMask: PoiCategory.allMask, hideCompleted: false);
    expect(defaults.activeFilterCount, 0);
    expect(defaults.copyWith(activeCategoryMask: PoiCategory.safe.bitMask).activeFilterCount, 1);
    expect(defaults.copyWith(activeCategoryMask: 0, hideCompleted: true, searchQuery: 'test').activeFilterCount, 3);
  });
}
