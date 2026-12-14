import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../app.dart';
import '../providers/database_providers.dart';
import '../providers/session_profile_provider.dart';
import '../providers/vice_cash_provider.dart';
import '../providers/vice_customs_provider.dart';
import '../utils/vehicle_stats.dart';
import '../widgets/vehicle_blueprint_painter.dart';

class ViceCustomsScreen extends ConsumerStatefulWidget {
  const ViceCustomsScreen({super.key});

  @override
  ConsumerState<ViceCustomsScreen> createState() => _ViceCustomsScreenState();
}

class _ViceCustomsScreenState extends ConsumerState<ViceCustomsScreen> {
  late final TextEditingController _plateController;

  @override
  void initState() {
    super.initState();
    _plateController = TextEditingController(
      text: ref.read(viceCustomsProvider).plateText,
    );
  }

  @override
  void dispose() {
    _plateController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final customs = ref.watch(viceCustomsProvider);
    final customsVehicle = ref.watch(customsVehicleProvider);
    final accentTheme = ref.watch(
      sessionProfileProvider.select((profile) => profile.hubAccentTheme),
    );
    final accent = Color(accentTheme.colorValue);
    final isGerman = Localizations.localeOf(context).languageCode == 'de';

    return SafeArea(
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 28),
        children: [
          Text(
            'TAKTIK-WERKSTATT',
            style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                  color: accent,
                  letterSpacing: 1.5,
                ),
          ),
          const SizedBox(height: 4),
          Text(
            isGerman
                ? 'Dein Fahrzeug. Dein Setup. Dein Fortschritt.'
                : 'Your vehicle. Your setup. Your progress.',
            style: Theme.of(context).textTheme.bodySmall,
          ),
          if (customsVehicle != null) ...[
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: PalmGridTheme.surfaceElevated,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: accent.withValues(alpha: 0.6)),
              ),
              child: Row(
                children: [
                  Icon(Icons.garage_outlined, color: accent),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      isGerman
                          ? 'Aus dem Autohaus übergeben: $customsVehicle'
                          : 'Handed over from the dealership: $customsVehicle',
                    ),
                  ),
                  IconButton(
                    tooltip: isGerman ? 'Entfernen' : 'Clear',
                    icon: const Icon(Icons.close, size: 18),
                    onPressed: () =>
                        ref.read(customsVehicleProvider.notifier).select(null),
                  ),
                ],
              ),
            ),
          ],
          const SizedBox(height: 18),
          _PlatePreview(
            text: customs.plateText,
            design: customs.plateDesign,
          ),
          const SizedBox(height: 16),
          TextField(
            controller: _plateController,
            maxLength: 8,
            textCapitalization: TextCapitalization.characters,
            textInputAction: TextInputAction.done,
            decoration: InputDecoration(
              labelText: isGerman ? 'Wunsch-Kennzeichen' : 'Custom plate',
              hintText: 'BLN 030',
              prefixIcon: const Icon(Icons.directions_car_outlined),
            ),
            onChanged: (value) => ref
                .read(viceCustomsProvider.notifier)
                .setPlateText(value),
          ),
          const SizedBox(height: 8),
          Text(
            isGerman ? 'Platten-Design' : 'Plate design',
            style: Theme.of(context).textTheme.titleMedium,
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 4,
            children: PlateDesign.values.map((design) {
              return ChoiceChip(
                label: Text(design.label),
                selected: customs.plateDesign == design,
                onSelected: (_) => ref
                    .read(viceCustomsProvider.notifier)
                    .setPlateDesign(design),
              );
            }).toList(growable: false),
          ),
          const SizedBox(height: 18),
          _TuningGarage(
            accent: accent,
            isGerman: isGerman,
            preferred: customsVehicle,
            plateText: customs.plateText,
            plateDesign: customs.plateDesign,
          ),
          const SizedBox(height: 18),
          Text(
            isGerman ? 'Fuhrpark & Tuning-Presets' : 'Garage & tuning presets',
            style: Theme.of(context).textTheme.titleMedium,
          ),
          const SizedBox(height: 4),
          Text(
            isGerman
                ? 'Speichere Setups lokal und aktiviere dein aktuelles Build.'
                : 'Save builds locally and select your active setup.',
            style: Theme.of(context).textTheme.bodySmall,
          ),
          const SizedBox(height: 6),
          ...TuningPreset.values.map((preset) {
            final saved = customs.savedPresets.contains(preset);
            final active = customs.activePreset == preset;
            return Card(
              child: ListTile(
                leading: Icon(
                  active ? Icons.check_circle : Icons.tune,
                  color: active ? accent : PalmGridTheme.textSecondary,
                ),
                title: Text(preset.label),
                subtitle: Text(preset.description),
                trailing: IconButton(
                  tooltip: saved
                      ? (isGerman ? 'Preset entfernen' : 'Remove preset')
                      : (isGerman ? 'Preset speichern' : 'Save preset'),
                  icon: Icon(saved ? Icons.bookmark : Icons.bookmark_add_outlined),
                  onPressed: () => ref
                      .read(viceCustomsProvider.notifier)
                      .savePreset(preset, !saved),
                ),
                onTap: saved
                    ? () => ref
                        .read(viceCustomsProvider.notifier)
                        .setActivePreset(preset)
                    : null,
              ),
            );
          }),
        ],
      ),
    );
  }
}

class _VehicleBlueprintPreview extends StatelessWidget {
  const _VehicleBlueprintPreview({
    required this.name,
    required this.kind,
    required this.color,
    required this.plateText,
    required this.plateDesign,
    required this.speed,
    required this.acceleration,
    required this.handling,
  });

  final String name;
  final VehicleBlueprintKind kind;
  final Color color;
  final String plateText;
  final PlateDesign plateDesign;
  final int speed;
  final int acceleration;
  final int handling;

  Widget _stat(BuildContext context, String label, int value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(
        children: [
          SizedBox(
            width: 108,
            child: Text(label, style: Theme.of(context).textTheme.bodySmall),
          ),
          Expanded(
            child: LinearProgressIndicator(
              value: value / 100,
              minHeight: 5,
              color: color,
              backgroundColor: PalmGridTheme.borderSubtle,
            ),
          ),
          const SizedBox(width: 8),
          SizedBox(
            width: 30,
            child: Text(
              '$value',
              textAlign: TextAlign.end,
              style: Theme.of(context).textTheme.bodySmall,
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final plateForeground = Color(plateDesign.foregroundColor);
    final plateAccent = Color(plateDesign.accentColor);
    return Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: const Color(0xFF07111C),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: color.withValues(alpha: 0.62)),
        boxShadow: [
          BoxShadow(color: color.withValues(alpha: 0.17), blurRadius: 16),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            'NEON-FAHRZEUGPLAN · $name',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              color: color,
              fontSize: 10,
              fontWeight: FontWeight.w900,
              letterSpacing: 0.5,
            ),
          ),
          const SizedBox(height: 7),
          ClipRRect(
            borderRadius: BorderRadius.circular(9),
            child: SizedBox(
              height: 82,
              child: RepaintBoundary(
                child: CustomPaint(
                  painter: VehicleBlueprintPainter(kind: kind, color: color),
                ),
              ),
            ),
          ),
          const SizedBox(height: 8),
          Align(
            alignment: Alignment.centerRight,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
              decoration: BoxDecoration(
                color: Color(plateDesign.backgroundColor),
                borderRadius: BorderRadius.circular(5),
                border: Border.all(color: plateAccent, width: 1.5),
              ),
              child: Text(
                plateText.isEmpty ? 'BLN 030' : plateText,
                style: TextStyle(
                  color: plateForeground,
                  fontSize: 11,
                  fontWeight: FontWeight.w900,
                  letterSpacing: 1,
                ),
              ),
            ),
          ),
          const SizedBox(height: 5),
          _stat(context, 'Höchstgeschwindigkeit', speed),
          _stat(context, 'Beschleunigung', acceleration),
          _stat(context, 'Handling', handling),
        ],
      ),
    );
  }
}

class _PlatePreview extends StatelessWidget {
  const _PlatePreview({
    required this.text,
    required this.design,
  });

  final String text;
  final PlateDesign design;

  @override
  Widget build(BuildContext context) {
    final foreground = Color(design.foregroundColor);
    final accent = Color(design.accentColor);

    return Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [
            Color(design.backgroundColor),
            Color(design.backgroundColor).withValues(alpha: 0.88),
          ],
        ),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: accent, width: 2),
        boxShadow: [
          BoxShadow(
            color: accent.withValues(alpha: 0.2),
            blurRadius: 18,
            spreadRadius: 1,
          ),
        ],
      ),
      child: AspectRatio(
        aspectRatio: 2.25,
        child: DecoratedBox(
          decoration: BoxDecoration(
            border: Border.all(color: foreground.withValues(alpha: 0.22)),
            borderRadius: BorderRadius.circular(8),
          ),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
            child: Column(
              children: [
                Text(
                  'LEONIDA',
                  style: TextStyle(
                    color: accent,
                    fontSize: 13,
                    fontWeight: FontWeight.w900,
                    letterSpacing: 4,
                  ),
                ),
                const Spacer(),
                FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    text.isEmpty ? 'DEIN KENNZEICHEN' : text,
                    style: TextStyle(
                      color: foreground,
                      fontSize: 34,
                      fontWeight: FontWeight.w900,
                      letterSpacing: 3,
                    ),
                  ),
                ),
                const Spacer(),
                Text(
                  'DER SONNENSTAAT',
                  style: TextStyle(
                    color: foreground.withValues(alpha: 0.78),
                    fontSize: 9,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 2,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Dauerhafte Tuning-Upgrades pro Fahrzeug (Motor, Turbo, Handling, Panzerung, Kennzeichen).
class _TuningGarage extends ConsumerStatefulWidget {
  const _TuningGarage({
    required this.accent,
    required this.isGerman,
    required this.preferred,
    required this.plateText,
    required this.plateDesign,
  });

  final Color accent;
  final bool isGerman;
  final String? preferred;
  final String plateText;
  final PlateDesign plateDesign;

  @override
  ConsumerState<_TuningGarage> createState() => _TuningGarageState();
}

class _TuningGarageState extends ConsumerState<_TuningGarage> {
  String? _selected;

  @override
  Widget build(BuildContext context) {
    final isGerman = widget.isGerman;
    final cash = ref.watch(viceCashProvider);
    final catalog = ref.watch(vehiclesCatalogProvider);
    final owned = ownedRoadVehicles(cash.garage, catalog);
    final theme = Theme.of(context);

    final header = Text(
      isGerman ? 'Leistungs-Tuning' : 'Performance tuning',
      style: theme.textTheme.titleMedium,
    );
    if (owned.isEmpty) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          header,
          const SizedBox(height: 4),
          Text(
            isGerman
                ? 'Kaufe zuerst ein Fahrzeug im Autohaus, um es zu tunen.'
                : 'Buy a vehicle at the dealership first to tune it.',
            style: theme.textTheme.bodySmall,
          ),
        ],
      );
    }

    final vehicle = owned.firstWhere(
      (v) => v.name == (_selected ?? widget.preferred),
      orElse: () => owned.first,
    );
    final tuning = cash.tuningFor(vehicle.name);
    final tuned = vehicle.tuned(tuning);
    final blueprint = catalog.firstWhere((entry) => entry.name == vehicle.name);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        header,
        const SizedBox(height: 4),
        Text(
          isGerman
              ? 'Upgrades gelten dauerhaft in Street Races und im Heist-Planer.'
              : 'Upgrades persist in street races and the heist planner.',
          style: theme.textTheme.bodySmall,
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 4,
          children: [
            for (final v in owned)
              ChoiceChip(
                label: Text(v.name),
                selected: v.name == vehicle.name,
                onSelected: (_) => setState(() => _selected = v.name),
              ),
          ],
        ),
        const SizedBox(height: 10),
        _VehicleBlueprintPreview(
            name: vehicle.name,
            kind: VehicleBlueprintKind.values[blueprint.vehicleClass.index],
            color: widget.accent,
            plateText: widget.plateText,
            plateDesign: widget.plateDesign,
            speed: (blueprint.speed +
                    ((tuning.speedFactor - 1) * 100).round())
                .clamp(0, 100)
                .toInt(),
            acceleration: (blueprint.acceleration +
                    (tuning.engine + tuning.turbo) * 2)
                .clamp(0, 100)
                .toInt(),
            handling: (blueprint.handling + tuning.handlingBonus)
                .clamp(0, 100)
                .toInt(),
        ),
        const SizedBox(height: 10),
        Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: PalmGridTheme.surfaceElevated,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: widget.accent.withValues(alpha: 0.5)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                '${vehicle.name} · ${tuned.topSpeedKmh} km/h · '
                'Handling ${tuned.handling}',
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: theme.textTheme.titleSmall,
              ),
              const SizedBox(height: 2),
              Text(
                '${isGerman ? 'Preisgeld' : 'Prize money'} '
                '+${((tuning.prizeFactor - 1) * 100).round()} %  ·  '
                'Crew +${tuning.crewBonusPct.toStringAsFixed(1).replaceAll('.', ',')} %',
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: theme.textTheme.bodySmall,
              ),
              const SizedBox(height: 6),
              for (final part in TuningPart.values)
                _partRow(context, vehicle.name, part, tuning, cash.balance),
            ],
          ),
        ),
      ],
    );
  }

  Widget _partRow(
    BuildContext context,
    String vehicleName,
    TuningPart part,
    VehicleTuning tuning,
    int balance,
  ) {
    final level = tuning.level(part);
    final maxed = level >= part.maxLevel;
    final cost = part.costForNext(level);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  part.label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: 2),
                LinearProgressIndicator(
                  value: level / part.maxLevel,
                  minHeight: 5,
                  color: widget.accent,
                  backgroundColor: PalmGridTheme.borderSubtle,
                ),
              ],
            ),
          ),
          const SizedBox(width: 10),
          SizedBox(
            width: 112,
            child: FilledButton.tonal(
              onPressed: maxed || cost > balance
                  ? null
                  : () async {
                      final ok = await ref
                          .read(viceCashProvider.notifier)
                          .upgradeTuning(vehicleName, part);
                      if (!ok || !mounted) return;
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(
                          content: Text(
                            '${part.label} ${widget.isGerman ? 'Stufe' : 'level'} '
                            '${level + 1}/${part.maxLevel}',
                          ),
                        ),
                      );
                    },
              style: FilledButton.styleFrom(
                padding: const EdgeInsets.symmetric(horizontal: 8),
                minimumSize: const Size(0, 36),
              ),
              child: Text(
                maxed ? 'MAX' : formatViceCash(cost),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
