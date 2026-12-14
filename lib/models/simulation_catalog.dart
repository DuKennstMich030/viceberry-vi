enum VehicleClass {
  supercar('Supersportwagen'),
  muscle('Muscle-Car'),
  bike('Bike'),
  boat('Boot'),
  helicopter('Helikopter');

  const VehicleClass(this.label);
  final String label;
}

class CatalogVehicle {
  const CatalogVehicle({
    required this.name,
    required this.vehicleClass,
    required this.topSpeedKmh,
    required this.price,
    required this.speed,
    required this.acceleration,
    required this.handling,
    required this.armor,
  });

  factory CatalogVehicle.fromJson(Map<String, dynamic> json) => CatalogVehicle(
        name: json['name'] as String,
        vehicleClass: VehicleClass.values.byName(json['class'] as String),
        topSpeedKmh: json['topSpeedKmh'] as int,
        price: json['price'] as int,
        speed: json['speed'] as int,
        acceleration: json['acceleration'] as int,
        handling: json['handling'] as int,
        armor: json['armor'] as int,
      );

  final String name;
  final VehicleClass vehicleClass;
  final int topSpeedKmh;
  final int price;
  final int speed;
  final int acceleration;
  final int handling;
  final int armor;
}

enum WeaponClass {
  pistol('Pistolen'),
  smg('MPs'),
  assault('Sturmgewehre'),
  sniper('Scharfschützen'),
  heavy('Schwere Waffen');

  const WeaponClass(this.label);
  final String label;
}

enum WeaponShape {
  pistol, revolver, smg, smgLong, rifle, rifleCurved, sniper, grenade, minigun, rocket
}

class CatalogWeapon {
  const CatalogWeapon({
    required this.id,
    required this.name,
    required this.weaponClass,
    required this.shape,
    required this.price,
    required this.damage,
    required this.rate,
    required this.accuracy,
    required this.range,
  });

  factory CatalogWeapon.fromJson(Map<String, dynamic> json) => CatalogWeapon(
        id: json['id'] as String,
        name: json['name'] as String,
        weaponClass: WeaponClass.values.byName(json['class'] as String),
        shape: WeaponShape.values.byName(json['shape'] as String),
        price: json['price'] as int,
        damage: json['damage'] as int,
        rate: json['rate'] as int,
        accuracy: json['accuracy'] as int,
        range: json['range'] as int,
      );

  final String id;
  final String name;
  final WeaponClass weaponClass;
  final WeaponShape shape;
  final int price;
  final int damage;
  final int rate;
  final int accuracy;
  final int range;
}
