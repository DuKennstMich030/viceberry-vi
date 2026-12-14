/// Kompakte Fahrwerte der Autohaus-Fahrzeuge für Routenradar und Street Races.
class VehicleStat {
  const VehicleStat(
    this.name,
    this.topSpeedKmh,
    this.handling, {
    this.road = true,
  });

  final String name;
  final int topSpeedKmh;

  /// Handling-Balken 0–100.
  final int handling;

  /// `false` für Boote und Helikopter (keine Straßenrennen).
  final bool road;
}

const VehicleStat kRentalCar = VehicleStat('Mietwagen', 190, 52);

const List<VehicleStat> kVehicleStats = [
  VehicleStat('Vapid Nightfang GT', 330, 84),
  VehicleStat('Pegassi Solare RS', 345, 80),
  VehicleStat('Grotti Palmetto Turbo', 318, 88),
  VehicleStat('Declasse Gator Mk II', 255, 58),
  VehicleStat('Bravado Sunburst V8', 268, 62),
  VehicleStat('Imponte Hurricane 69', 247, 60),
  VehicleStat('Shitzu Neon Viper', 235, 86),
  VehicleStat('Pegassi Reef Rider', 218, 82),
  VehicleStat('Dinka Coastline 750', 205, 78),
  VehicleStat('Speedophile Marlin X', 138, 60, road: false),
  VehicleStat('Lampadati Sea Breeze', 112, 66, road: false),
  VehicleStat('Nagasaki Skimmer', 96, 72, road: false),
  VehicleStat('Maibatsu Pelican', 290, 70, road: false),
  VehicleStat('Buckingham Sunset Heli', 265, 66, road: false),
];

/// Gekaufte Straßenfahrzeuge (schnellstes zuerst).
List<VehicleStat> ownedRoadVehicles(Set<String> garage) {
  final owned = [
    for (final v in kVehicleStats)
      if (v.road && garage.contains(v.name)) v,
  ]..sort((a, b) => b.topSpeedKmh.compareTo(a.topSpeedKmh));
  return owned;
}
