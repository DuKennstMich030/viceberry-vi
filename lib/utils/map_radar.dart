import 'dart:typed_data';

import '../models/poi_model.dart';
import '../providers/map_filter_provider.dart';

List<PoiIndexEntry> reconcileRadarTargets(
  List<PoiIndexEntry> targets,
  List<PoiIndexEntry> visible,
  Uint8List completed,
  Set<String> found,
) {
  final visibleIds = visible.map((poi) => poi.id).toSet();
  return targets.where((poi) => visibleIds.contains(poi.id) &&
      !found.contains(poi.id) &&
      !isPoiCompletedInBitset(completed, poi.idx)).toList(growable: false);
}

int nextRadarIndex(int current, int count) =>
    count <= 0 ? 0 : (current + 1) % count;

String formatRadarDistance(double kilometers) => kilometers < 1
    ? '${(kilometers * 1000).round()} m'
    : '${kilometers.toStringAsFixed(1).replaceAll('.', ',')} km';
