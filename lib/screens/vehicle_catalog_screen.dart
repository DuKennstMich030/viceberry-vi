import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../app.dart';
import '../providers/session_profile_provider.dart';
import '../providers/vice_cash_provider.dart';
import '../providers/vice_customs_provider.dart';
import '../services/ifruit_feedback_service.dart';
import '../widgets/vehicle_blueprint_painter.dart';
import 'home_hub_screen.dart';

enum _VehicleClass {
  supercar('Supersportwagen', Icons.speed),
  muscle('Muscle-Car', Icons.directions_car_filled_outlined),
  bike('Bike', Icons.two_wheeler),
  boat('Boot', Icons.directions_boat_outlined),
  helicopter('Helikopter', Icons.flight);

  const _VehicleClass(this.label, this.icon);

  final String label;
  final IconData icon;
}

class _Vehicle {
  const _Vehicle(
    this.name,
    this.vehicleClass,
    this.topSpeedKmh,
    this.price,
    this.speed,
    this.acceleration,
    this.handling,
    this.armor,
  );

  /// Statistik-Balken (0–100) im GTA-Stil.
  final int speed;
  final int acceleration;
  final int handling;
  final int armor;

  final String name;
  final _VehicleClass vehicleClass;
  final int topSpeedKmh;
  final int price;
}

const List<_Vehicle> _vehicles = [
  _Vehicle('Vapid Nightfang GT', _VehicleClass.supercar, 330, 1450000, 88, 90, 84, 28),
  _Vehicle('Pegassi Solare RS', _VehicleClass.supercar, 345, 1890000, 95, 94, 80, 25),
  _Vehicle('Grotti Palmetto Turbo', _VehicleClass.supercar, 318, 1275000, 84, 86, 88, 30),
  _Vehicle('Declasse Gator Mk II', _VehicleClass.muscle, 255, 385000, 66, 74, 58, 48),
  _Vehicle('Bravado Sunburst V8', _VehicleClass.muscle, 268, 462000, 72, 78, 62, 46),
  _Vehicle('Imponte Hurricane 69', _VehicleClass.muscle, 247, 318000, 62, 70, 60, 50),
  _Vehicle('Shitzu Neon Viper', _VehicleClass.bike, 235, 96000, 80, 92, 86, 6),
  _Vehicle('Pegassi Reef Rider', _VehicleClass.bike, 218, 72000, 72, 84, 82, 6),
  _Vehicle('Dinka Coastline 750', _VehicleClass.bike, 205, 58000, 64, 76, 78, 8),
  _Vehicle('Speedophile Marlin X', _VehicleClass.boat, 138, 540000, 48, 68, 60, 35),
  _Vehicle('Lampadati Sea Breeze', _VehicleClass.boat, 112, 395000, 40, 55, 66, 32),
  _Vehicle('Nagasaki Skimmer', _VehicleClass.boat, 96, 120000, 34, 60, 72, 18),
  _Vehicle('Maibatsu Pelican', _VehicleClass.helicopter, 290, 2250000, 78, 64, 70, 55),
  _Vehicle('Buckingham Sunset Heli', _VehicleClass.helicopter, 265, 1780000, 70, 58, 66, 60),
];

/// Name und Klasse aller Fahrzeuge (für die Spotlight-Suche).
List<({String name, String detail})> get vehicleSearchEntries => [
      for (final v in _vehicles) (name: v.name, detail: v.vehicleClass.label),
    ];

({VehicleBlueprintKind kind, int speed, int acceleration, int handling})?
    vehicleBlueprintInfo(String name) {
  for (final vehicle in _vehicles) {
    if (vehicle.name == name) {
      return (
        kind: VehicleBlueprintKind.values[vehicle.vehicleClass.index],
        speed: vehicle.speed,
        acceleration: vehicle.acceleration,
        handling: vehicle.handling,
      );
    }
  }
  return null;
}

class VehicleCatalogScreen extends ConsumerStatefulWidget {
  const VehicleCatalogScreen({required this.onNavigate, super.key});

  final void Function(HubAction action, {String? query}) onNavigate;

  @override
  ConsumerState<VehicleCatalogScreen> createState() =>
      _VehicleCatalogScreenState();
}

class _VehicleCatalogScreenState extends ConsumerState<VehicleCatalogScreen> {
  _VehicleClass? _filter;

  void _handOver(_Vehicle vehicle) {
    ref.read(iFruitFeedbackProvider).success();
    ref.read(customsVehicleProvider.notifier).select(vehicle.name);
    widget.onNavigate(HubAction.viceCustoms);
  }

  Future<void> _buy(_Vehicle vehicle) async {
    final feedback = ref.read(iFruitFeedbackProvider);
    final ok = await ref
        .read(viceCashProvider.notifier)
        .buyVehicle(vehicle.name, vehicle.price);
    if (!mounted) return;
    if (ok) {
      feedback.success();
    } else {
      feedback.failure();
    }
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          ok
              ? '${vehicle.name} steht jetzt in deiner Garage.'
              : 'Nicht genug Vice-Cash – knack Tresore, plane Heists oder handle an der BAWSAQ.',
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final accent = Color(
      ref.watch(sessionProfileProvider).hubAccentTheme.colorValue,
    );
    final cash = ref.watch(viceCashProvider);
    final visible = _vehicles
        .where((v) => _filter == null || v.vehicleClass == _filter)
        .toList(growable: false);

    return SafeArea(
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 48),
        children: [
          Row(
            children: [
              Icon(Icons.garage_outlined, color: accent),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Leonida Autohaus & Fleet',
                  style: Theme.of(context).textTheme.titleLarge?.copyWith(
                        color: accent,
                        fontWeight: FontWeight.w900,
                      ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            decoration: BoxDecoration(
              color: PalmGridTheme.surfaceElevated,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: PalmGridTheme.borderSubtle),
            ),
            child: Row(
              children: [
                const Icon(Icons.account_balance_wallet_outlined,
                    color: Color(0xFF6BFF9E), size: 18),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Vice-Cash ${formatViceCash(cash.balance)}',
                    style: const TextStyle(
                      color: Color(0xFF6BFF9E),
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                ),
                Text('Garage: ${cash.garage.length}/${_vehicles.length}'),
              ],
            ),
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 4,
            children: [
              ChoiceChip(
                label: const Text('Alle'),
                selected: _filter == null,
                onSelected: (_) {
                  ref.read(iFruitFeedbackProvider).tap();
                  setState(() => _filter = null);
                },
              ),
              for (final vehicleClass in _VehicleClass.values)
                ChoiceChip(
                  label: Text(vehicleClass.label),
                  selected: _filter == vehicleClass,
                  onSelected: (_) {
                    ref.read(iFruitFeedbackProvider).tap();
                    setState(() => _filter = vehicleClass);
                  },
                ),
            ],
          ),
          const SizedBox(height: 12),
          for (final vehicle in visible)
            Card(
              color: PalmGridTheme.surfaceBg,
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    ClipRRect(
                      borderRadius: BorderRadius.circular(10),
                      child: SizedBox(
                        height: 96,
                        width: double.infinity,
                        child: CustomPaint(
                          painter: VehicleBlueprintPainter(
                            kind: VehicleBlueprintKind
                                .values[vehicle.vehicleClass.index],
                            color: accent,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        Icon(vehicle.vehicleClass.icon, color: accent),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            vehicle.name,
                            style: Theme.of(context).textTheme.titleMedium,
                          ),
                        ),
                        if (cash.owns(vehicle.name))
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 3,
                            ),
                            decoration: BoxDecoration(
                              color: const Color(0xFF6BFF9E),
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: const Text(
                              'Im Besitz',
                              style: TextStyle(
                                color: Colors.black,
                                fontSize: 11,
                                fontWeight: FontWeight.w900,
                              ),
                            ),
                          ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    Text(
                      '${vehicle.vehicleClass.label} · Top-Speed ${vehicle.topSpeedKmh} km/h · ${formatViceCash(vehicle.price)}',
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                    const SizedBox(height: 10),
                    _StatBar(label: 'Top-Speed', value: vehicle.speed, color: accent),
                    _StatBar(label: 'Beschleunigung', value: vehicle.acceleration, color: accent),
                    _StatBar(label: 'Handling', value: vehicle.handling, color: accent),
                    _StatBar(label: 'Panzerung', value: vehicle.armor, color: accent),
                    const SizedBox(height: 8),
                    if (cash.owns(vehicle.name))
                      SizedBox(
                        width: double.infinity,
                        child: FilledButton.icon(
                          onPressed: () => _handOver(vehicle),
                          icon: const Icon(Icons.build_outlined, size: 18),
                          label: const Text('An Vice Customs übergeben'),
                        ),
                      )
                    else
                      SizedBox(
                        width: double.infinity,
                        child: FilledButton.icon(
                          style: FilledButton.styleFrom(
                            backgroundColor: const Color(0xFF6BFF9E),
                            foregroundColor: Colors.black,
                          ),
                          onPressed: () => _buy(vehicle),
                          icon: const Icon(Icons.shopping_cart_checkout, size: 18),
                          label: FittedBox(
                            fit: BoxFit.scaleDown,
                            child: Text(
                              'Kaufen & in Garage stellen · ${formatViceCash(vehicle.price)}',
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _StatBar extends StatelessWidget {
  const _StatBar({
    required this.label,
    required this.value,
    required this.color,
  });

  final String label;
  final int value;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: Row(
        children: [
          SizedBox(
            width: 104,
            child: Text(label, style: Theme.of(context).textTheme.bodySmall),
          ),
          Expanded(
            child: ClipRRect(
              borderRadius: BorderRadius.circular(3),
              child: LinearProgressIndicator(
                value: value / 100,
                minHeight: 6,
                color: color,
                backgroundColor: Colors.white12,
              ),
            ),
          ),
          SizedBox(
            width: 30,
            child: Text(
              '$value',
              textAlign: TextAlign.end,
              style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w700),
            ),
          ),
        ],
      ),
    );
  }
}
