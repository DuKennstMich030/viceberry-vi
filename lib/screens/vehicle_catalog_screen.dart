import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../app.dart';
import '../models/simulation_catalog.dart';
import '../providers/database_providers.dart';
import '../providers/session_profile_provider.dart';
import '../providers/vice_cash_provider.dart';
import '../providers/vice_customs_provider.dart';
import '../services/ifruit_feedback_service.dart';
import '../widgets/vehicle_blueprint_painter.dart';
import '../models/hub_action.dart';

extension on VehicleClass {
  IconData get icon => switch (this) {
        VehicleClass.supercar => Icons.speed,
        VehicleClass.muscle => Icons.directions_car_filled_outlined,
        VehicleClass.bike => Icons.two_wheeler,
        VehicleClass.boat => Icons.directions_boat_outlined,
        VehicleClass.helicopter => Icons.flight,
      };
}

class VehicleCatalogScreen extends ConsumerStatefulWidget {
  const VehicleCatalogScreen({required this.onNavigate, super.key});

  final void Function(HubAction action, {String? query}) onNavigate;

  @override
  ConsumerState<VehicleCatalogScreen> createState() =>
      _VehicleCatalogScreenState();
}

class _VehicleCatalogScreenState extends ConsumerState<VehicleCatalogScreen> {
  VehicleClass? _filter;

  void _handOver(CatalogVehicle vehicle) {
    ref.read(iFruitFeedbackProvider).success();
    ref.read(customsVehicleProvider.notifier).select(vehicle.name);
    widget.onNavigate(HubAction.viceCustoms);
  }

  Future<void> _buy(CatalogVehicle vehicle) async {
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
              : 'Nicht genug Crew-Guthaben – öffne Tresore oder plane Einsätze.',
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
    final vehicles = ref.watch(vehiclesCatalogProvider);
    final vehicleNames = vehicles.map((vehicle) => vehicle.name).toSet();
    final visible = vehicles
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
                  'Fuhrpark',
                  style: Theme.of(context).textTheme.titleLarge?.copyWith(
                        color: accent,
                        fontWeight: FontWeight.w900,
                      ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            'Simulationskatalog · keine bestätigten Spielinhalte',
            style: Theme.of(context).textTheme.bodySmall,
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
                    'Crew-Guthaben ${formatViceCash(cash.balance)}',
                    style: const TextStyle(
                      color: Color(0xFF6BFF9E),
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                ),
                Text('Garage: ${cash.garage.intersection(vehicleNames).length}/${vehicles.length}'),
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
              for (final vehicleClass in VehicleClass.values)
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
                          label: const Text('An die Taktik-Werkstatt übergeben'),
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
