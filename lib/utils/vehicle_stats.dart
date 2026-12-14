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

/// Maximales Level pro Tuning-Teil (Kennzeichen-Paket: 0/1).
const int kMaxTuneLevel = 3;

enum TuningPart {
  engine('Motor', 45000, kMaxTuneLevel),
  turbo('Turbo', 60000, kMaxTuneLevel),
  handling('Handling', 38000, kMaxTuneLevel),
  armor('Panzerung', 52000, kMaxTuneLevel),
  plate('Kennzeichen', 12000, 1);

  const TuningPart(this.label, this.baseCost, this.maxLevel);

  final String label;
  final int baseCost;
  final int maxLevel;

  /// Preis für das nächste Level (steigt linear).
  int costForNext(int currentLevel) => baseCost * (currentLevel + 1);
}

/// Gespeicherte Vice-Customs-Upgrades eines einzelnen Fahrzeugs.
class VehicleTuning {
  const VehicleTuning({
    this.engine = 0,
    this.turbo = 0,
    this.handling = 0,
    this.armor = 0,
    this.plate = 0,
  });

  static const VehicleTuning stock = VehicleTuning();

  final int engine;
  final int turbo;
  final int handling;
  final int armor;
  final int plate;

  int level(TuningPart part) => switch (part) {
        TuningPart.engine => engine,
        TuningPart.turbo => turbo,
        TuningPart.handling => handling,
        TuningPart.armor => armor,
        TuningPart.plate => plate,
      };

  VehicleTuning withLevel(TuningPart part, int value) {
    final v = value.clamp(0, part.maxLevel).toInt();
    return VehicleTuning(
      engine: part == TuningPart.engine ? v : engine,
      turbo: part == TuningPart.turbo ? v : turbo,
      handling: part == TuningPart.handling ? v : handling,
      armor: part == TuningPart.armor ? v : armor,
      plate: part == TuningPart.plate ? v : plate,
    );
  }

  int get totalLevels => engine + turbo + handling + armor + plate;
  bool get isStock => totalLevels == 0;

  /// Faktor auf die Höchstgeschwindigkeit (Motor + Turbo, max. +21 %).
  double get speedFactor => 1 + engine * 0.04 + turbo * 0.03;

  /// Zusatzpunkte auf den Handling-Balken (max. +18).
  int get handlingBonus => handling * 6;

  /// Preisgeld-Faktor bei Street Races (max. +41 %).
  double get prizeFactor =>
      1 + (engine + turbo + handling + armor) * 0.03 + plate * 0.05;

  /// Beitrag zum Crew-Bonus im Heist-Planer in Prozentpunkten.
  double get crewBonusPct => armor * 1.5 + handling * 0.8 + plate * 0.5;

  String encode(String vehicleName) =>
      '$vehicleName|$engine|$turbo|$handling|$armor|$plate';

  static (String, VehicleTuning)? decode(String raw) {
    final parts = raw.split('|');
    if (parts.length != 6 || parts.first.isEmpty) return null;
    int at(int i, TuningPart part) =>
        (int.tryParse(parts[i]) ?? 0).clamp(0, part.maxLevel).toInt();
    return (
      parts.first,
      VehicleTuning(
        engine: at(1, TuningPart.engine),
        turbo: at(2, TuningPart.turbo),
        handling: at(3, TuningPart.handling),
        armor: at(4, TuningPart.armor),
        plate: at(5, TuningPart.plate),
      ),
    );
  }
}

extension VehicleStatTuning on VehicleStat {
  /// Fahrwerte nach Anwendung der Tuning-Upgrades (Handling max. 100).
  VehicleStat tuned(VehicleTuning tuning) => VehicleStat(
        name,
        (topSpeedKmh * tuning.speedFactor).round(),
        (handling + tuning.handlingBonus).clamp(0, 100).toInt(),
        road: road,
      );
}

/// Crew-Bonus (in %) für den Heist-Planer aus getunten Fahrzeugen der Garage
/// und gekauften Waffen (je Waffe +1 %, max. +10 %; Tuning max. +15 %).
double crewBonusPercent({
  required Set<String> garage,
  required Map<String, VehicleTuning> tuning,
  required int weaponCount,
}) {
  var vehicles = 0.0;
  for (final name in garage) {
    vehicles += (tuning[name] ?? VehicleTuning.stock).crewBonusPct;
  }
  return vehicles.clamp(0.0, 15.0).toDouble() +
      weaponCount.clamp(0, 10).toDouble();
}
