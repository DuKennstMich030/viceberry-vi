import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../app.dart';
import '../config/app_config.dart';
import '../providers/database_providers.dart';
import '../providers/exchange_provider.dart';
import '../providers/session_profile_provider.dart';
import '../providers/vice_cash_provider.dart';
import '../providers/vice_empire_provider.dart';
import '../utils/vehicle_stats.dart';

class _Race {
  const _Race(this.name, this.km, this.difficulty, this.prize, this.fee);

  final String name;
  final double km;

  /// Gegner-Rating (0–100), vergleichbar mit dem Fahrzeug-Rating.
  final int difficulty;
  final int prize;
  final int fee;
}

const List<_Race> _races = [
  _Race('Ocean Drive Sprint', 6.5, 55, 18000, 2000),
  _Race('Downtown Neon Loop', 9.0, 66, 42000, 5000),
  _Race('Port Vice Dock Run', 12.0, 76, 85000, 10000),
  _Race('Keys Highway Midnight', 22.0, 86, 180000, 20000),
];

/// Fahrzeug-Rating aus Top-Speed und Handling (0–100).
double _rating(VehicleStat v) => v.topSpeedKmh / 350 * 55 + v.handling * 0.45;

double _winChance(VehicleStat v, _Race race) =>
    (0.5 + (_rating(v) - race.difficulty) / 50).clamp(0.05, 0.95).toDouble();

/// Durchschnittstempo auf der Rennstrecke in km/h.
double _raceSpeed(VehicleStat v) => v.topSpeedKmh * 0.62;

int _prizeFor(_Race race, VehicleTuning tuning) =>
    (race.prize * tuning.prizeFactor).round();

String _lapTime(double seconds) {
  final total = seconds.round();
  return '${total ~/ 60}:${(total % 60).toString().padLeft(2, '0')}';
}

/// Vice Empire: Midnight Street Races und Vice-Club-Imperium.
class ViceEmpireScreen extends ConsumerStatefulWidget {
  const ViceEmpireScreen({super.key});

  @override
  ConsumerState<ViceEmpireScreen> createState() => _ViceEmpireScreenState();
}

class _ViceEmpireScreenState extends ConsumerState<ViceEmpireScreen> {
  final math.Random _random = math.Random();
  Timer? _ticker;
  String? _selected;
  String? _lastResult;

  @override
  void initState() {
    super.initState();
    _ticker = Timer.periodic(const Duration(seconds: 5), (_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _ticker?.cancel();
    super.dispose();
  }

  void _toast(String message) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  VehicleStat _activeVehicle(List<VehicleStat> options) {
    for (final v in options) {
      if (v.name == _selected) return v;
    }
    return options.first;
  }

  Future<void> _race(_Race race, VehicleStat baseVehicle) async {
    final tuning = ref.read(viceCashProvider).tuningFor(baseVehicle.name);
    final vehicle = baseVehicle.tuned(tuning);
    final prize = _prizeFor(race, tuning);
    final paid = await ref.read(viceCashProvider.notifier).spend(race.fee);
    if (!paid) {
      _toast('Nicht genug Crew-Guthaben für die Startgebühr.');
      return;
    }
    final won = _random.nextDouble() < _winChance(vehicle, race);
    final base = race.km / _raceSpeed(vehicle) * 3600;
    final seconds = base * (0.96 + _random.nextDouble() * 0.08) *
        (won ? 0.98 : 1.04);
    if (won) await ref.read(viceCashProvider.notifier).deposit(prize);
    await ref.read(viceEmpireProvider.notifier).recordRace(won: won);
    if (AppConfig.enableSimulationModules) {
      await ref.read(exchangeProvider.notifier).applyCompletedActivity(
            heist: false,
            title: race.name,
          );
    }
    if (!mounted) return;
    setState(() {
      _lastResult = won
          ? '🏁 Sieg in ${race.name}! Rundenzeit ${_lapTime(seconds)} · '
              '+${formatViceCash(prize)}'
          : '💥 Verloren in ${race.name}. Rundenzeit ${_lapTime(seconds)} · '
              '-${formatViceCash(race.fee)} Startgebühr';
    });
  }

  @override
  Widget build(BuildContext context) {
    final accent = Color(
      ref.watch(sessionProfileProvider).hubAccentTheme.colorValue,
    );
    final cash = ref.watch(viceCashProvider);
    final empire = ref.watch(viceEmpireProvider);
    final theme = Theme.of(context);
    final options = <VehicleStat>[
      ...ownedRoadVehicles(cash.garage, ref.watch(vehiclesCatalogProvider)),
      kRentalCar,
    ];
    final baseVehicle = _activeVehicle(options);
    final tuning = cash.tuningFor(baseVehicle.name);
    final vehicle = baseVehicle.tuned(tuning);

    return SafeArea(
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 48),
        children: [
          Wrap(
            spacing: 12,
            runSpacing: 6,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Text(
                'Vice Empire',
                style: theme.textTheme.titleLarge?.copyWith(
                  color: accent,
                  fontWeight: FontWeight.w900,
                ),
              ),
              Chip(
                avatar: const Icon(Icons.attach_money, size: 16),
                label: Text(formatViceCash(cash.balance)),
                visualDensity: VisualDensity.compact,
              ),
              Chip(
                avatar: const Icon(Icons.emoji_events_outlined, size: 16),
                label: Text('${empire.raceWins}/${empire.raceStarts} Siege'),
                visualDensity: VisualDensity.compact,
              ),
            ],
          ),
          const SizedBox(height: 16),
          _sectionTitle(theme, accent, Icons.speed, 'Midnight Street Races'),
          const SizedBox(height: 8),
          Text(
            'Wähle dein Auto: Siegchance, Rundenzeit und Preisgeld hängen von '
            'Top-Speed und Handling ab.',
            style: theme.textTheme.bodySmall,
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 4,
            children: [
              for (final v in options)
                ChoiceChip(
                  avatar: Icon(
                    v == kRentalCar ? Icons.key : Icons.directions_car,
                    size: 16,
                  ),
                  label: Text(v.name),
                  selected: v.name == vehicle.name,
                  onSelected: (_) => setState(() => _selected = v.name),
                ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            '${vehicle.topSpeedKmh} km/h Top-Speed · Handling '
            '${vehicle.handling} · Rating ${_rating(vehicle).round()}',
            style: theme.textTheme.bodySmall,
          ),
          if (!tuning.isStock)
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Text(
                'Tuning-Bonus: +${vehicle.topSpeedKmh - baseVehicle.topSpeedKmh} '
                'km/h · +${vehicle.handling - baseVehicle.handling} Handling · '
                '+${((tuning.prizeFactor - 1) * 100).round()} % Preisgeld',
                style: theme.textTheme.bodySmall?.copyWith(color: accent),
              ),
            ),
          if (options.length == 1)
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Text(
                'Kein eigenes Auto – kaufe eins im Leonida Autohaus!',
                style: theme.textTheme.bodySmall?.copyWith(
                  color: Colors.amberAccent,
                ),
              ),
            ),
          if (_lastResult != null) ...[
            const SizedBox(height: 10),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: accent.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: accent.withValues(alpha: 0.5)),
              ),
              child: Text(_lastResult!),
            ),
          ],
          const SizedBox(height: 10),
          for (final race in _races) _raceCard(theme, accent, race, vehicle, baseVehicle, tuning, cash),
          const SizedBox(height: 18),
          _sectionTitle(theme, accent, Icons.nightlife, 'Vice Club Imperium'),
          const SizedBox(height: 8),
          _clubCard(theme, accent, cash, empire),
        ],
      ),
    );
  }

  Widget _sectionTitle(
    ThemeData theme,
    Color accent,
    IconData icon,
    String title,
  ) {
    return Row(
      children: [
        Icon(icon, color: accent),
        const SizedBox(width: 8),
        Flexible(
          child: Text(
            title,
            style: theme.textTheme.titleMedium?.copyWith(
              fontWeight: FontWeight.w800,
            ),
          ),
        ),
      ],
    );
  }

  Widget _raceCard(
    ThemeData theme,
    Color accent,
    _Race race,
    VehicleStat vehicle,
    VehicleStat baseVehicle,
    VehicleTuning tuning,
    ViceCashState cash,
  ) {
    final chance = _winChance(vehicle, race);
    final seconds = race.km / _raceSpeed(vehicle) * 3600;
    return Card(
      color: PalmGridTheme.surfaceBg,
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              race.name,
              style: theme.textTheme.titleSmall?.copyWith(
                fontWeight: FontWeight.w800,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              '${race.km.toStringAsFixed(1).replaceAll('.', ',')} km · '
              'Rundenzeit ca. ${_lapTime(seconds)} · '
              'Startgebühr ${formatViceCash(race.fee)}',
              style: theme.textTheme.bodySmall,
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                Expanded(
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(6),
                    child: LinearProgressIndicator(
                      minHeight: 8,
                      value: chance,
                      color: accent,
                      backgroundColor: Colors.white12,
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Text('${(chance * 100).round()} % Siegchance'),
              ],
            ),
            const SizedBox(height: 8),
            Align(
              alignment: Alignment.centerRight,
              child: FilledButton.icon(
                onPressed: cash.balance >= race.fee
                    ? () => _race(race, baseVehicle)
                    : null,
                icon: const Icon(Icons.flag),
                label: Text('Starten · Preis ${formatViceCash(_prizeFor(race, tuning))}'),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _clubCard(
    ThemeData theme,
    Color accent,
    ViceCashState cash,
    EmpireState empire,
  ) {
    if (!empire.clubOwned) {
      return Card(
        color: PalmGridTheme.surfaceBg,
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Club „Neon Palms“ · Vice Beach',
                style: theme.textTheme.titleSmall?.copyWith(
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 4),
              const Text(
                'Kaufe deinen eigenen Nachtclub und kassiere passives '
                'Crew-Guthaben – auch offline (max. 8 Std.).',
              ),
              const SizedBox(height: 10),
              FilledButton.icon(
                onPressed: cash.balance >= clubPrice
                    ? () async {
                        final ok =
                            await ref.read(viceEmpireProvider.notifier).buyClub();
                        if (ok) _toast('Club „Neon Palms“ gehört jetzt dir!');
                      }
                    : null,
                icon: const Icon(Icons.storefront),
                label: Text('Club kaufen · ${formatViceCash(clubPrice)}'),
              ),
            ],
          ),
        ),
      );
    }

    final pending = empire.pending(DateTime.now());
    return Card(
      color: PalmGridTheme.surfaceBg,
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Club „Neon Palms“ · ${formatViceCash(empire.incomePerHour)}/Std.',
              style: theme.textTheme.titleSmall?.copyWith(
                fontWeight: FontWeight.w800,
              ),
            ),
            const SizedBox(height: 8),
            FilledButton.icon(
              onPressed: pending > 0
                  ? () async {
                      final amount =
                          await ref.read(viceEmpireProvider.notifier).collect();
                      _toast('+${formatViceCash(amount)} aus der Clubkasse!');
                    }
                  : null,
              icon: const Icon(Icons.savings_outlined),
              label: Text('Kasse leeren · ${formatViceCash(pending)}'),
            ),
            const Divider(height: 24),
            for (final upgrade in ClubUpgrade.values)
              _upgradeRow(theme, accent, cash, empire, upgrade),
          ],
        ),
      ),
    );
  }

  Widget _upgradeRow(
    ThemeData theme,
    Color accent,
    ViceCashState cash,
    EmpireState empire,
    ClubUpgrade upgrade,
  ) {
    final level = empire.level(upgrade);
    final maxed = level >= clubMaxLevel;
    final cost = empire.upgradeCost(upgrade);
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '${upgrade.label} · Stufe $level/$clubMaxLevel',
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 4),
                ClipRRect(
                  borderRadius: BorderRadius.circular(6),
                  child: LinearProgressIndicator(
                    minHeight: 6,
                    value: level / clubMaxLevel,
                    color: accent,
                    backgroundColor: Colors.white12,
                  ),
                ),
                Text(
                  '+${formatViceCash(upgrade.incomePerLevel)}/Std. pro Stufe',
                  style: theme.textTheme.bodySmall,
                ),
              ],
            ),
          ),
          const SizedBox(width: 10),
          OutlinedButton(
            onPressed: maxed || cash.balance < cost
                ? null
                : () async {
                    final ok = await ref
                        .read(viceEmpireProvider.notifier)
                        .upgrade(upgrade);
                    if (ok) _toast('${upgrade.label} verbessert!');
                  },
            child: Text(maxed ? 'MAX' : formatViceCash(cost)),
          ),
        ],
      ),
    );
  }
}
