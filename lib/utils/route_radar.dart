import 'dart:math' as math;
import 'dart:ui';

import '../models/simulation_catalog.dart';
import '../services/syndicate_engine.dart';
import 'vehicle_stats.dart';

/// Ausgangspunkt der GPS-Route (Karten-Koordinaten 0..1000).
class RouteHub {
  const RouteHub(this.name, this.point);

  final String name;
  final Offset point;
}

const List<RouteHub> kRouteHubs = [
  RouteHub('Vice Beach', Offset(735, 180)),
  RouteHub('Starfish Island', Offset(627, 472)),
];

/// 1000 Karteneinheiten entsprechen ca. 12 km Luftlinie.
const double kKmPerMapUnit = SyndicateEngine.kmPerMapUnit;
const double kDrivingSpeedFactor = 0.85;

class RouteInfo {
  const RouteInfo({
    required this.hub,
    required this.target,
    required this.km,
    required this.minutes,
    required this.vehicleName,
  });

  final RouteHub hub;
  final Offset target;
  final double km;
  final double minutes;
  final String vehicleName;

  String get distanceLabel => '${km.toStringAsFixed(1).replaceAll('.', ',')} km';

  String get timeLabel {
    final total = math.max(1, minutes.round());
    if (total < 60) return '$total Min.';
    return '${total ~/ 60} Std. ${(total % 60).toString().padLeft(2, '0')} Min.';
  }
}

/// Berechnet Route vom aktiven Safehouse ([origin]) bzw. nächstgelegenen Hub zum Ziel.
///
/// Ohne [vehicle] wird das schnellste gekaufte Straßenfahrzeug genutzt (sonst
/// Mietwagen). Gespeichertes [tuning] erhöht die Höchstgeschwindigkeit.
RouteInfo computeRoute({
  required Offset target,
  required Set<String> garage,
  required List<CatalogVehicle> vehicleCatalog,
  RouteHub? origin,
  VehicleStat? vehicle,
  Map<String, VehicleTuning> tuning = const <String, VehicleTuning>{},
}) {
  var hub = kRouteHubs.first;
  var best = double.infinity;
  for (final candidate in origin == null ? kRouteHubs : [origin]) {
    final d = (candidate.point - target).distance;
    if (d < best) {
      best = d;
      hub = candidate;
    }
  }
  final owned = ownedRoadVehicles(garage, vehicleCatalog);
  final base = vehicle ?? (owned.isEmpty ? kRentalCar : owned.first);
  final chosen = base.tuned(tuning[base.name] ?? VehicleTuning.stock);
  // Straßenumweg und Spieltempo bleiben für Einzel- und Mehrstopp-Routen gleich.
  final km = SyndicateEngine.routeDistanceKm([
    RoutePoint(hub.point.dx, hub.point.dy),
    RoutePoint(target.dx, target.dy),
  ]);
  final avgKmh = chosen.topSpeedKmh * kDrivingSpeedFactor;
  return RouteInfo(
    hub: hub,
    target: target,
    km: km,
    minutes: SyndicateEngine.travelMinutes(km, avgKmh),
    vehicleName: chosen.name,
  );
}
