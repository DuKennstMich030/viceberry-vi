import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../app.dart';
import '../config/app_config.dart';
import '../models/hub_action.dart';
import '../models/radio_catalog.dart';
import '../providers/tactical_search_provider.dart';
import '../providers/database_providers.dart';
import '../providers/map_filter_provider.dart';
import '../providers/session_profile_provider.dart';
import '../screens/vice_fm_screen.dart' show viceFmControllerProvider;
import '../services/tactical_search_engine.dart';
import 'map/district_dossier.dart';
import 'map/leonida_geometry.dart';

/// Schnelles Such-Overlay für Pins, Codes,
/// Fahrzeuge, Waffen, Trophäen, Cheats und Bezirks-Dossiers gleichzeitig.
class SpotlightSearchSheet extends ConsumerStatefulWidget {
  const SpotlightSearchSheet({super.key});

  /// Öffnet das Overlay und führt die Aktion des gewählten Treffers aus.
  static Future<void> show(
    BuildContext context, {
    required void Function(HubAction action, {String? query}) onNavigate,
  }) async {
    HapticFeedback.selectionClick();
    final hit = await showModalBottomSheet<SpotlightHit>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: PalmGridTheme.surfaceBg,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(18)),
      ),
      builder: (_) => const SpotlightSearchSheet(),
    );
    if (hit == null || !context.mounted) return;
    await openHit(context, hit, onNavigate);
  }

  static Future<void> openHit(
    BuildContext context,
    SpotlightHit hit,
    void Function(HubAction action, {String? query}) onNavigate,
  ) async {
    final container = ProviderScope.containerOf(context);
    switch (hit.kind) {
      case SpotlightKind.pin:
        container.read(mapFocusRequestProvider.notifier).focusPoi(hit.id);
        onNavigate(HubAction.map);
      case SpotlightKind.code:
        onNavigate(HubAction.codes, query: hit.title);
      case SpotlightKind.vehicle:
        onNavigate(HubAction.vehicleCatalog);
      case SpotlightKind.weapon:
        onNavigate(HubAction.arsenal);
      case SpotlightKind.trophy:
        onNavigate(HubAction.checklist);
      case SpotlightKind.cheat:
        onNavigate(HubAction.cheats);
      case SpotlightKind.mission:
        onNavigate(HubAction.saves);
      case SpotlightKind.checklist:
      case SpotlightKind.cardSet:
        onNavigate(HubAction.checklist);
      case SpotlightKind.workaround:
        onNavigate(HubAction.guides);
      case SpotlightKind.lexicon:
        onNavigate(HubAction.lexicon);
      case SpotlightKind.radioStation:
        container.read(viceFmControllerProvider).selectStation(
              ViceFmStation.values.byName(hit.id),
            );
        onNavigate(HubAction.viceFm);
      case SpotlightKind.safehouse:
        onNavigate(HubAction.map);
      case SpotlightKind.district:
        final district = LeonidaGeometry.districts.firstWhere(
          (d) => d.id == hit.id,
        );
        final pinCount = container
            .read(poiIndexProvider)
            .where((poi) => poi.regionId == district.id)
            .length;
        await showDistrictDossier(
          context,
          districtId: district.id,
          name: district.name,
          pinCount: pinCount,
          onShowOnMap: () => onNavigate(HubAction.map),
        );
      case SpotlightKind.module:
        final action = HubAction.values.byName(hit.id);
        if ((action == HubAction.vaultCracker &&
                !AppConfig.enablePlayableMinigames) ||
            ((action == HubAction.exchange || action == HubAction.lifeInvader) &&
                !AppConfig.enableSimulationModules)) {
          throw StateError('Disabled module: ${action.name}');
        }
        onNavigate(action);
    }
  }

  @override
  ConsumerState<SpotlightSearchSheet> createState() =>
      _SpotlightSearchSheetState();
}

class _SpotlightSearchSheetState extends ConsumerState<SpotlightSearchSheet> {
  SpotlightKind? _kindFilter;

  final TextEditingController _controller = TextEditingController();
  String _query = '';

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final index = ref.watch(tacticalSearchIndexProvider);
    final accent = Color(
      ref.watch(sessionProfileProvider).hubAccentTheme.colorValue,
    );
    final trimmed = _query.trim();
    final ready =
        trimmed.length >= 2 || (trimmed.isNotEmpty && RegExp(r'\d').hasMatch(trimmed));
    final filter = _kindFilter;
    final browsing = filter != null && !ready;
    final results = browsing
        ? index.where((h) => h.kind == filter).toList(growable: false)
        : ready
            ? TacticalSearchEngine.search(index, trimmed)
                .where((h) => filter == null || h.kind == filter)
                .toList(growable: false)
            : const <SpotlightHit>[];
    final viewInsets = MediaQuery.viewInsetsOf(context).bottom;

    return Padding(
      padding: EdgeInsets.only(bottom: viewInsets),
      child: SizedBox(
        height: MediaQuery.sizeOf(context).height * 0.82,
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 14, 16, 8),
              child: TextField(
                controller: _controller,
                autofocus: true,
                textInputAction: TextInputAction.search,
                onChanged: (value) => setState(() => _query = value),
                decoration: InputDecoration(
                  prefixIcon: Icon(Icons.search, color: accent),
                  hintText: 'Taktik-Suche: Pin, Code, Auto, Waffe, Cheat …',
                  suffixIcon: _query.isEmpty
                      ? null
                      : IconButton(
                          tooltip: 'Leeren',
                          icon: const Icon(Icons.close),
                          onPressed: () {
                            _controller.clear();
                            setState(() => _query = '');
                          },
                        ),
                ),
              ),
            ),
            Expanded(
              child: !ready && !browsing
                  ? _buildOverview(index, accent)
                  : results.isEmpty
                      ? const Center(
                          child: Padding(
                            padding: EdgeInsets.all(24),
                            child: Text(
                              'Kein Treffer – freigeschaltete Inhalte hängen '
                              'vom Story-Shield ab.',
                              textAlign: TextAlign.center,
                            ),
                          ),
                        )
                      : _buildResults(results, index, accent),
            ),
          ],
        ),
      ),
    );
  }

  Widget _kindChip(SpotlightKind kind, int count, Color accent) {
    return ChoiceChip(
      avatar: Icon(kind.icon, size: 16, color: accent),
      label: Text('$count ${kind.label}'),
      selected: _kindFilter == kind,
      onSelected: (selected) {
        HapticFeedback.selectionClick();
        setState(() => _kindFilter = selected ? kind : null);
      },
    );
  }

  Widget _buildOverview(List<SpotlightHit> index, Color accent) {
    final counts = <SpotlightKind, int>{};
    for (final hit in index) {
      counts[hit.kind] = (counts[hit.kind] ?? 0) + 1;
    }
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
      children: [
        Text(
          'Durchsuche alles gleichzeitig:',
          style: Theme.of(context).textTheme.bodySmall,
        ),
        const SizedBox(height: 10),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final kind in SpotlightKind.values)
              _kindChip(kind, counts[kind] ?? 0, accent),
          ],
        ),
      ],
    );
  }

  Widget _buildResults(
    List<SpotlightHit> results,
    List<SpotlightHit> index,
    Color accent,
  ) {
    final counts = <SpotlightKind, int>{};
    for (final hit in index) {
      counts[hit.kind] = (counts[hit.kind] ?? 0) + 1;
    }
    final children = <Widget>[
      SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: Row(
          children: [
            for (final kind in SpotlightKind.values)
              Padding(
                padding: const EdgeInsets.only(right: 8),
                child: _kindChip(kind, counts[kind] ?? 0, accent),
              ),
          ],
        ),
      ),
    ];
    const maxResults = 80;
    for (final hit in results.take(maxResults)) {
      final subtitle = <String>[
        hit.kind.label,
        if (hit.subtitle.isNotEmpty) hit.subtitle,
      ].join(' · ');
      children.add(
        ListTile(
          dense: true,
          contentPadding: const EdgeInsets.symmetric(horizontal: 4),
          leading: Icon(hit.kind.icon, size: 18, color: accent),
          title: Text(hit.title, maxLines: 1, overflow: TextOverflow.ellipsis),
          subtitle: Text(
            subtitle,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
          trailing: const Icon(Icons.north_east, size: 16),
          onTap: () => Navigator.of(context).pop(hit),
        ),
      );
    }
    if (results.length > maxResults) {
      children.add(
        Padding(
          padding: const EdgeInsets.all(8),
          child: Text(
            '+${results.length - maxResults} weitere – Suchbegriff verfeinern',
            style: Theme.of(context).textTheme.bodySmall,
          ),
        ),
      );
    }
    return ListView(
      padding: const EdgeInsets.fromLTRB(12, 0, 12, 24),
      children: children,
    );
  }
}
