import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../app.dart';
import '../providers/session_profile_provider.dart';
import '../providers/vice_customs_provider.dart';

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
            'VICE CUSTOMS',
            style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                  color: accent,
                  letterSpacing: 1.5,
                ),
          ),
          const SizedBox(height: 4),
          Text(
            isGerman
                ? 'Dein Kennzeichen. Dein Setup. Dein Leonida.'
                : 'Your plate. Your setup. Your Leonida.',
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
              hintText: 'VICE 030',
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
          const SizedBox(height: 18),
          Text(
            isGerman ? 'iFruit Hub-Akzentfarbe' : 'iFruit Hub accent color',
            style: Theme.of(context).textTheme.titleMedium,
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 4,
            children: HubAccentTheme.values.map((theme) {
              final color = Color(theme.colorValue);
              return ChoiceChip(
                avatar: CircleAvatar(backgroundColor: color, radius: 8),
                label: Text(theme.label),
                selected: accentTheme == theme,
                onSelected: (_) => ref
                    .read(sessionProfileProvider.notifier)
                    .setHubAccentTheme(theme),
              );
            }).toList(growable: false),
          ),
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
                    text.isEmpty ? 'YOUR PLATE' : text,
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
                  'THE SUNSHINE STATE',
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
