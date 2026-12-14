import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../app.dart';
import '../providers/exchange_provider.dart';
import '../providers/heist_events_provider.dart';
import '../providers/vice_cash_provider.dart';
import '../providers/vice_customs_provider.dart';
import '../utils/vehicle_stats.dart';
import 'home_hub_screen.dart';

enum _HeistScenario {
  jewelHouse,
  armoredConvoy,
  portWarehouse,
  starfishVault,
}

extension on _HeistScenario {
  String get label => switch (this) {
        _HeistScenario.jewelHouse => 'Vice City Jewel House',
        _HeistScenario.armoredConvoy => 'Leonida Armored Convoy',
        _HeistScenario.portWarehouse => 'Port Gellhorn Warehouse',
        _HeistScenario.starfishVault => 'Starfish Island Vault',
      };

  int get estimatedLoot => switch (this) {
        _HeistScenario.jewelHouse => 540000,
        _HeistScenario.armoredConvoy => 820000,
        _HeistScenario.portWarehouse => 1250000,
        _HeistScenario.starfishVault => 2100000,
      };

  int get fixedCosts => switch (this) {
        _HeistScenario.jewelHouse => 22000,
        _HeistScenario.armoredConvoy => 48000,
        _HeistScenario.portWarehouse => 75000,
        _HeistScenario.starfishVault => 115000,
      };
}

enum _HeistApproach {
  stealth,
  assault;

  String get description => switch (this) {
        _HeistApproach.stealth => 'Wenig Alarm, kleinerer Beute-Multiplikator',
        _HeistApproach.assault => 'Mehr Beute, höhere Einsatzkosten',
      };
}

enum _CrewTier {
  rookie('Rookie'),
  pro('Profi'),
  legend('Legende');

  const _CrewTier(this.label);

  final String label;
}

enum _CrewRole {
  driver('Fahrer', [3, 5, 8], [0, 4, 8]),
  hacker('Hacker', [4, 6, 9], [2, 6, 10]),
  shooter('Schütze', [5, 7, 10], [0, 3, 6]);

  const _CrewRole(this.label, this.cuts, this.timeBonuses);

  final String label;
  final List<int> cuts;
  final List<int> timeBonuses;

  int cutFor(_CrewTier tier) => cuts[tier.index];
  int timeBonusFor(_CrewTier tier) => timeBonuses[tier.index];
}

class HeistPlannerScreen extends ConsumerStatefulWidget {
  const HeistPlannerScreen({
    required this.onNavigate,
    super.key,
  });

  final void Function(HubAction action, {String? query}) onNavigate;

  @override
  ConsumerState<HeistPlannerScreen> createState() => _HeistPlannerScreenState();
}

class _HeistPlannerScreenState extends ConsumerState<HeistPlannerScreen> {
  _HeistScenario _scenario = _HeistScenario.jewelHouse;
  _HeistApproach _approach = _HeistApproach.stealth;
  double _crewShare = 25;
  final Map<_CrewRole, _CrewTier> _crewTiers = {
    for (final role in _CrewRole.values) role: _CrewTier.rookie,
  };

  String _formatMoney(double amount) {
    final grouped = amount.round().toString().replaceAllMapped(
          RegExp(r'\B(?=(\d{3})+(?!\d))'),
          (match) => ',',
        );
    return '\$$grouped';
  }

  String _recommendedVehicle(TuningPreset? preset, bool isGerman) {
    return switch (preset) {
      TuningPreset.topSpeed => isGerman
          ? 'Supersportwagen · schneller Fluchtwagen'
          : 'Supercar · high-speed getaway',
      TuningPreset.drift => isGerman
          ? 'Tuner-Coupé · wendiger Fluchtwagen'
          : 'Tuner coupe · agile getaway',
      TuningPreset.heistArmor => isGerman
          ? 'Gepanzerter SUV · taktischer Transporter'
          : 'Armored SUV · tactical transport',
      null => isGerman
          ? 'Kein aktives Vice-Customs-Preset'
          : 'No active Vice Customs preset',
    };
  }

  Future<void> _record(double netProfit, bool executed, bool isGerman) async {
    HapticFeedback.mediumImpact();
    await ref.read(heistEventProvider.notifier).record(
          target: _scenario.label,
          netProfit: netProfit.round(),
          executed: executed,
        );
    if (executed && netProfit > 0) {
      await ref.read(viceCashProvider.notifier).deposit(netProfit.round());
    }
    if (executed) {
      await ref.read(exchangeProvider.notifier).applyCompletedActivity(
            heist: true,
            title: _scenario.label,
          );
    }
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          isGerman
              ? executed
                  ? 'Beute ${_formatMoney(netProfit)} auf dein Vice-Cash-Konto überwiesen – BAWSAQ & LifeInvader reagieren.'
                  : 'Gespeichert – BAWSAQ (AMMU/BRGR) und LifeInvader reagieren.'
              : executed
                  ? 'Loot ${_formatMoney(netProfit)} wired to your Vice-Cash account – BAWSAQ & LifeInvader are reacting.'
                  : 'Saved – BAWSAQ (AMMU/BRGR) and LifeInvader are reacting.',
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final customs = ref.watch(viceCustomsProvider);
    final isGerman = Localizations.localeOf(context).languageCode == 'de';
    final accent = const Color(0xFF66E0B8);
    final baseLoot = _scenario.estimatedLoot.toDouble();
    final grossMultiplier = _approach == _HeistApproach.stealth ? 0.9 : 1.15;
    final expenseRate = _approach == _HeistApproach.stealth ? 0.05 : 0.18;
    final cashState = ref.watch(viceCashProvider);
    final crewBonus = crewBonusPercent(
      garage: cashState.garage,
      tuning: cashState.tuning,
      weaponCount: cashState.arsenal.length,
    );
    final grossLoot = baseLoot * grossMultiplier * (1 + crewBonus / 100);
    final expenses = _scenario.fixedCosts + (grossLoot * expenseRate);
    final availableLoot =
        (grossLoot - expenses).clamp(0, double.infinity).toDouble();
    final roleCutPercent = _CrewRole.values.fold<int>(
      0,
      (total, role) =>
          total + role.cutFor(_crewTiers[role] ?? _CrewTier.rookie),
    );
    final timeWindowBonus = _CrewRole.values.fold<int>(
      0,
      (total, role) =>
          total + role.timeBonusFor(_crewTiers[role] ?? _CrewTier.rookie),
    );
    final totalCrewCutPercent =
        (_crewShare + roleCutPercent).clamp(0, 95).toDouble();
    final crewPayout = availableLoot * (totalCrewCutPercent / 100);
    final netProfit = availableLoot - crewPayout;
    final activePreset = customs.savedPresets.contains(customs.activePreset)
        ? customs.activePreset
        : null;

    return SafeArea(
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 28),
        children: [
          Text(
            'HEIST-PLANER',
            style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                  color: accent,
                  letterSpacing: 1.1,
                ),
          ),
          const SizedBox(height: 4),
          Text(
            isGerman
                ? 'Kalkuliere deinen Anteil. Geh mit Plan rein.'
                : 'Run the numbers. Go in with a plan.',
            style: Theme.of(context).textTheme.bodySmall,
          ),
          const SizedBox(height: 6),
          Text(
            'Vice-Cash: ${formatViceCash(ref.watch(viceCashProvider).balance)}',
            style: TextStyle(color: accent, fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: const Color(0xFF0C211D),
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: accent.withValues(alpha: 0.42)),
              boxShadow: [
                BoxShadow(
                  color: accent.withValues(alpha: 0.12),
                  blurRadius: 18,
                ),
              ],
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Icon(Icons.account_balance_wallet_outlined, color: accent),
                    const SizedBox(width: 8),
                    Text(
                      isGerman ? 'BUCKME · NETTO-AUSZAHLUNG' : 'BUCKME · NET PAYOUT',
                      style: TextStyle(
                        color: accent,
                        fontSize: 10,
                        fontWeight: FontWeight.w900,
                        letterSpacing: 1.1,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: Text(
                    _formatMoney(netProfit),
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 40,
                      fontWeight: FontWeight.w900,
                      shadows: [
                        Shadow(
                          color: accent.withValues(alpha: 0.45),
                          blurRadius: 18,
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                _LedgerLine(
                  label: isGerman ? 'Brutto-Beute' : 'Gross take',
                  value: _formatMoney(grossLoot),
                ),
                _LedgerLine(
                  label: isGerman
                      ? 'Crew-Bonus (Tuning + Waffen)'
                      : 'Crew bonus (tuning + weapons)',
                  value:
                      '+${crewBonus.toStringAsFixed(1).replaceAll('.', ',')} %',
                ),
                _LedgerLine(
                  label: isGerman ? 'Einsatzkosten' : 'Operating costs',
                  value: '− ${_formatMoney(expenses)}',
                ),
                _LedgerLine(
                  label:
                      '${isGerman ? 'Crew-Anteil' : 'Crew share'} '
                      '(${totalCrewCutPercent.round()} %)',
                  value: '− ${_formatMoney(crewPayout)}',
                ),
                const Divider(height: 22, color: Color(0xFF285046)),
                _LedgerLine(
                  label: isGerman ? 'DEIN NETTO' : 'YOUR NET',
                  value: _formatMoney(netProfit),
                  highlight: true,
                  accent: accent,
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: () => _record(netProfit, false, isGerman),
                  icon: const Icon(Icons.calculate_outlined, size: 18),
                  label: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(isGerman ? 'Kalkulieren' : 'Calculate'),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: FilledButton.icon(
                  style: FilledButton.styleFrom(
                    backgroundColor: accent,
                    foregroundColor: Colors.black,
                  ),
                  onPressed: () => _record(netProfit, true, isGerman),
                  icon: const Icon(Icons.flash_on, size: 18),
                  label: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(isGerman ? 'Heist ausführen' : 'Execute heist'),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 18),
          Text(
            isGerman ? 'Heist-Szenario' : 'Heist scenario',
            style: Theme.of(context).textTheme.titleMedium,
          ),
          const SizedBox(height: 8),
          DropdownButtonFormField<_HeistScenario>(
            initialValue: _scenario,
            decoration: InputDecoration(
              prefixIcon: const Icon(Icons.gps_fixed),
              labelText: isGerman ? 'Ziel auswählen' : 'Choose target',
            ),
            items: _HeistScenario.values
                .map(
                  (scenario) => DropdownMenuItem(
                    value: scenario,
                    child: Text(
                      '${scenario.label} · ${_formatMoney(scenario.estimatedLoot.toDouble())}',
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                )
                .toList(growable: false),
            onChanged: (value) {
              if (value == null) return;
              setState(() => _scenario = value);
            },
          ),
          const SizedBox(height: 18),
          Text(
            isGerman ? 'Vorgehen' : 'Approach',
            style: Theme.of(context).textTheme.titleMedium,
          ),
          const SizedBox(height: 8),
          SegmentedButton<_HeistApproach>(
            showSelectedIcon: false,
            segments: _HeistApproach.values
                .map(
                  (approach) => ButtonSegment(
                    value: approach,
                    label: Text(
                      approach == _HeistApproach.stealth
                          ? (isGerman ? 'Leise' : 'Stealth')
                          : (isGerman ? 'Laut' : 'Assault'),
                    ),
                    icon: Icon(
                      approach == _HeistApproach.stealth
                          ? Icons.visibility_off_outlined
                          : Icons.flash_on_outlined,
                    ),
                  ),
                )
                .toList(growable: false),
            selected: {_approach},
            onSelectionChanged: (selection) {
              HapticFeedback.selectionClick();
              setState(() => _approach = selection.first);
            },
          ),
          const SizedBox(height: 5),
          Text(_approach.description,
              style: Theme.of(context).textTheme.bodySmall),
          const SizedBox(height: 18),
          Text(
            'Crew-Rollen · Zeitfenster +$timeWindowBonus Min.',
            style: Theme.of(context).textTheme.titleMedium,
          ),
          const SizedBox(height: 6),
          for (final role in _CrewRole.values)
            Padding(
              padding: const EdgeInsets.only(bottom: 6),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      '${role.label} · +'
                      '${role.cutFor(_crewTiers[role] ?? _CrewTier.rookie)} %',
                      style: Theme.of(context).textTheme.bodyMedium,
                    ),
                  ),
                  DropdownButton<_CrewTier>(
                    value: _crewTiers[role] ?? _CrewTier.rookie,
                    items: [
                      for (final tier in _CrewTier.values)
                        DropdownMenuItem(
                          value: tier,
                          child: Text(tier.label),
                        ),
                    ],
                    onChanged: (tier) {
                      if (tier == null) return;
                      setState(() => _crewTiers[role] = tier);
                    },
                  ),
                ],
              ),
            ),
          Text(
            'Rollenabzug: $roleCutPercent % · '
            'Zeitbonus: $timeWindowBonus Min.',
            style: Theme.of(context).textTheme.bodySmall,
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(
                child: Text(
                  isGerman ? 'Crew-Anteil' : 'Crew share',
                  style: Theme.of(context).textTheme.titleMedium,
                ),
              ),
              Text(
                '${_crewShare.round()}%',
                style: TextStyle(
                  color: accent,
                  fontWeight: FontWeight.w900,
                ),
              ),
            ],
          ),
          Slider(
            value: _crewShare,
            min: 0,
            max: 80,
            divisions: 80,
            label: '${_crewShare.round()}%',
            onChanged: (value) => setState(() => _crewShare = value),
          ),
          const SizedBox(height: 12),
          Text(
            isGerman ? 'Fluchtfahrzeug-Empfehlung' : 'Getaway vehicle recommendation',
            style: Theme.of(context).textTheme.titleMedium,
          ),
          const SizedBox(height: 8),
          DropdownButtonFormField<TuningPreset>(
            initialValue: activePreset,
            decoration: InputDecoration(
              prefixIcon: const Icon(Icons.directions_car_filled_outlined),
              labelText: isGerman ? 'Vice Customs Setup' : 'Vice Customs build',
            ),
            hint: Text(
              isGerman ? 'Preset speichern und aktivieren' : 'Save and activate a preset',
            ),
            items: TuningPreset.values
                .where(customs.savedPresets.contains)
                .map(
                  (preset) => DropdownMenuItem(
                    value: preset,
                    child: Text(preset.label),
                  ),
                )
                .toList(growable: false),
            onChanged: customs.savedPresets.isEmpty
                ? null
                : (preset) => ref
                    .read(viceCustomsProvider.notifier)
                    .setActivePreset(preset),
          ),
          const SizedBox(height: 8),
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: PalmGridTheme.surfaceElevated,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: PalmGridTheme.borderSubtle),
            ),
            child: Row(
              children: [
                Icon(Icons.local_shipping_outlined, color: accent),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    _recommendedVehicle(activePreset, isGerman),
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                ),
              ],
            ),
          ),
          if (customs.savedPresets.isEmpty) ...[
            const SizedBox(height: 8),
            TextButton.icon(
              onPressed: () => widget.onNavigate(HubAction.viceCustoms),
              icon: const Icon(Icons.tune),
              label: Text(
                isGerman
                    ? 'Tuning-Preset in Vice Customs speichern'
                    : 'Save a tuning preset in Vice Customs',
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _LedgerLine extends StatelessWidget {
  const _LedgerLine({
    required this.label,
    required this.value,
    this.highlight = false,
    this.accent = Colors.white,
  });

  final String label;
  final String value;
  final bool highlight;
  final Color accent;

  @override
  Widget build(BuildContext context) {
    final color = highlight ? accent : Colors.white70;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        children: [
          Expanded(
            child: Text(
              label,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: color,
                fontWeight: highlight ? FontWeight.w800 : FontWeight.w500,
              ),
            ),
          ),
          Text(
            value,
            style: TextStyle(
              color: color,
              fontWeight: FontWeight.w800,
            ),
          ),
        ],
      ),
    );
  }
}
