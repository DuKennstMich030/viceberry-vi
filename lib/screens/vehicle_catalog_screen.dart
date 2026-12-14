import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../app.dart';
import '../providers/session_profile_provider.dart';
import '../providers/vice_customs_provider.dart';
import '../services/ifruit_feedback_service.dart';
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
  const _Vehicle(this.name, this.vehicleClass, this.topSpeedKmh, this.price);

  final String name;
  final _VehicleClass vehicleClass;
  final int topSpeedKmh;
  final int price;
}

const List<_Vehicle> _vehicles = [
  _Vehicle('Vapid Nightfang GT', _VehicleClass.supercar, 330, 1450000),
  _Vehicle('Pegassi Solare RS', _VehicleClass.supercar, 345, 1890000),
  _Vehicle('Grotti Palmetto Turbo', _VehicleClass.supercar, 318, 1275000),
  _Vehicle('Declasse Gator Mk II', _VehicleClass.muscle, 255, 385000),
  _Vehicle('Bravado Sunburst V8', _VehicleClass.muscle, 268, 462000),
  _Vehicle('Imponte Hurricane 69', _VehicleClass.muscle, 247, 318000),
  _Vehicle('Shitzu Neon Viper', _VehicleClass.bike, 235, 96000),
  _Vehicle('Pegassi Reef Rider', _VehicleClass.bike, 218, 72000),
  _Vehicle('Dinka Coastline 750', _VehicleClass.bike, 205, 58000),
  _Vehicle('Speedophile Marlin X', _VehicleClass.boat, 138, 540000),
  _Vehicle('Lampadati Sea Breeze', _VehicleClass.boat, 112, 395000),
  _Vehicle('Nagasaki Skimmer', _VehicleClass.boat, 96, 120000),
  _Vehicle('Maibatsu Pelican', _VehicleClass.helicopter, 290, 2250000),
  _Vehicle('Buckingham Sunset Heli', _VehicleClass.helicopter, 265, 1780000),
];

String _price(int value) {
  final digits = value.toString();
  final buffer = StringBuffer();
  for (var i = 0; i < digits.length; i++) {
    if (i > 0 && (digits.length - i) % 3 == 0) buffer.write('.');
    buffer.write(digits[i]);
  }
  return '\$$buffer';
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

  @override
  Widget build(BuildContext context) {
    final accent = Color(
      ref.watch(sessionProfileProvider).hubAccentTheme.colorValue,
    );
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
                      ],
                    ),
                    const SizedBox(height: 6),
                    Text(
                      '${vehicle.vehicleClass.label} · Top-Speed ${vehicle.topSpeedKmh} km/h · ${_price(vehicle.price)}',
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                    const SizedBox(height: 6),
                    Align(
                      alignment: Alignment.centerRight,
                      child: OutlinedButton.icon(
                        onPressed: () => _handOver(vehicle),
                        icon: const Icon(Icons.build_outlined, size: 18),
                        label: const Text('An Vice Customs'),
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
