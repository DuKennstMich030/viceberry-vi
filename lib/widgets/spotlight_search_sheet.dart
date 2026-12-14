import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../app.dart';
import '../providers/database_providers.dart';
import '../providers/map_filter_provider.dart';
import '../providers/session_profile_provider.dart';
import '../screens/ammu_nation_screen.dart' show weaponSearchEntries;
import '../screens/home_hub_screen.dart' show HubAction;
import '../screens/vehicle_catalog_screen.dart' show vehicleSearchEntries;
import '../services/json_catalog_service.dart' show CatalogBundle;
import 'map/district_dossier.dart';
import 'map/leonida_geometry.dart';

enum SpotlightKind {
  pin('Karten-Pins', Icons.place_outlined),
  code('Codes', Icons.dialpad_rounded),
  vehicle('Fahrzeuge', Icons.directions_car_filled_outlined),
  weapon('Waffen', Icons.gps_fixed),
  trophy('Trophäen', Icons.emoji_events_outlined),
  cheat('Cheats', Icons.sports_esports_outlined),
  district('Bezirks-Dossiers', Icons.location_city_outlined);

  const SpotlightKind(this.label, this.icon);

  final String label;
  final IconData icon;
}

/// Ein Treffer der Spotlight-Suche (bereits sprachaufgelöst).
class SpotlightHit {
  const SpotlightHit({
    required this.kind,
    required this.id,
    required this.title,
    required this.subtitle,
    required this.haystack,
  });

  final SpotlightKind kind;
  final String id;
  final String title;
  final String subtitle;

  /// Kleingeschriebener Suchtext (beide Sprachen).
  final String haystack;
}

/// Blitzschnelles „iFruit Spotlight“-Overlay: durchsucht Pins, Codes,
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
    _open(context, hit, onNavigate);
  }

  static void _open(
    BuildContext context,
    SpotlightHit hit,
    void Function(HubAction action, {String? query}) onNavigate,
  ) {
    final container = ProviderScope.containerOf(context);
    switch (hit.kind) {
      case SpotlightKind.pin:
        container.read(mapFocusRequestProvider.notifier).focusPoi(hit.id);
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
      case SpotlightKind.district:
        final district = LeonidaGeometry.districts.firstWhere(
          (d) => d.id == hit.id,
        );
        final pinCount = container
            .read(poiIndexProvider)
            .where((poi) => poi.regionId == district.id)
            .length;
        showDistrictDossier(
          context,
          districtId: district.id,
          name: district.name,
          pinCount: pinCount,
          onShowOnMap: () => onNavigate(HubAction.map),
        );
    }
  }

  @override
  ConsumerState<SpotlightSearchSheet> createState() =>
      _SpotlightSearchSheetState();
}

class _SpotlightSearchSheetState extends ConsumerState<SpotlightSearchSheet> {
  static const int _perKind = 6;

  /// Synonyme, die eine ganze Kategorie aufrufen.
  static const Map<String, SpotlightKind> _synonyms = {
    'auto': SpotlightKind.vehicle,
    'autos': SpotlightKind.vehicle,
    'wagen': SpotlightKind.vehicle,
    'car': SpotlightKind.vehicle,
    'cars': SpotlightKind.vehicle,
    'fahrzeug': SpotlightKind.vehicle,
    'fahrzeuge': SpotlightKind.vehicle,
    'vehicle': SpotlightKind.vehicle,
    'vehicles': SpotlightKind.vehicle,
    'waffe': SpotlightKind.weapon,
    'waffen': SpotlightKind.weapon,
    'gun': SpotlightKind.weapon,
    'guns': SpotlightKind.weapon,
    'weapon': SpotlightKind.weapon,
    'weapons': SpotlightKind.weapon,
    'arsenal': SpotlightKind.weapon,
    'tresor': SpotlightKind.code,
    'tresore': SpotlightKind.code,
    'safe': SpotlightKind.code,
    'safes': SpotlightKind.code,
  };

  SpotlightKind? _kindFilter;

  final TextEditingController _controller = TextEditingController();
  List<SpotlightHit> _index = const <SpotlightHit>[];
  String? _indexedLanguage;
  Object? _indexedBundle;
  String _query = '';

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  List<SpotlightHit> _buildIndex(String lang, CatalogBundle bundle) {
    final hits = <SpotlightHit>[];

    for (final poi in bundle.pois) {
      hits.add(
        SpotlightHit(
          kind: SpotlightKind.pin,
          id: poi.id,
          title: poi.title.resolve(lang),
          subtitle: poi.category.label.resolve(lang),
          haystack: '${poi.title.de} ${poi.title.en} '
                  '${poi.description.de} ${poi.description.en} '
                  '${poi.category.label.de} ${poi.category.label.en} ${poi.id}'
              .toLowerCase(),
        ),
      );
    }
    for (final code in bundle.safeCodes) {
      final codes = code.combinations.map((c) => c.code).join(' ');
      hits.add(
        SpotlightHit(
          kind: SpotlightKind.code,
          id: code.id,
          title: code.title.resolve(lang),
          subtitle: code.region.resolve(lang),
          haystack: '${code.title.de} ${code.title.en} ${code.region.de} '
                  '${code.region.en} ${code.reward.de} ${code.reward.en} $codes'
              .toLowerCase(),
        ),
      );
    }
    for (final v in vehicleSearchEntries) {
      hits.add(
        SpotlightHit(
          kind: SpotlightKind.vehicle,
          id: v.name,
          title: v.name,
          subtitle: v.detail,
          haystack: '${v.name} ${v.detail}'.toLowerCase(),
        ),
      );
    }
    for (final w in weaponSearchEntries) {
      hits.add(
        SpotlightHit(
          kind: SpotlightKind.weapon,
          id: w.name,
          title: w.name,
          subtitle: w.detail,
          haystack: '${w.name} ${w.detail}'.toLowerCase(),
        ),
      );
    }
    for (final t in bundle.checklist.trophies) {
      hits.add(
        SpotlightHit(
          kind: SpotlightKind.trophy,
          id: t.id,
          title: t.title.resolve(lang),
          subtitle: t.description.resolve(lang),
          haystack: '${t.title.de} ${t.title.en} '
                  '${t.description.de} ${t.description.en}'
              .toLowerCase(),
        ),
      );
    }
    for (final c in bundle.cheats) {
      hits.add(
        SpotlightHit(
          kind: SpotlightKind.cheat,
          id: c.id,
          title: c.title.resolve(lang),
          subtitle: c.effect.resolve(lang),
          haystack: '${c.title.de} ${c.title.en} ${c.effect.de} ${c.effect.en}'
              .toLowerCase(),
        ),
      );
    }
    for (final d in LeonidaGeometry.districts) {
      final data = kDistrictDossiers[d.id];
      if (data == null) continue;
      hits.add(
        SpotlightHit(
          kind: SpotlightKind.district,
          id: d.id,
          title: d.name,
          subtitle: data.tagline,
          haystack: '${d.name} ${data.tagline} ${data.atmosphere} '
                  '${data.characters.join(' ')} ${data.secrets.join(' ')} '
                  '${data.activities.join(' ')} ${data.vehicles.join(' ')}'
              .toLowerCase(),
        ),
      );
    }
    return hits;
  }

  List<SpotlightHit> _search(String query) {
    final tokens = query
        .toLowerCase()
        .split(RegExp(r'\s+'))
        .where((t) => t.isNotEmpty)
        .toList();
    if (tokens.isEmpty) return const <SpotlightHit>[];
    return _index.where((hit) {
      return tokens.every(
        (t) => hit.haystack.contains(t) || _synonyms[t] == hit.kind,
      );
    }).toList(growable: false);
  }

  bool _showsWholeKind(String query, SpotlightKind kind) {
    if (_kindFilter == kind) return true;
    return query
        .toLowerCase()
        .split(RegExp(r'\s+'))
        .any((t) => _synonyms[t] == kind);
  }

  @override
  Widget build(BuildContext context) {
    final lang = ref.watch(appLocaleProvider).languageCode;
    final bundle = ref.watch(importedCatalogBundleProvider);
    if (_indexedLanguage != lang || !identical(_indexedBundle, bundle)) {
      _indexedLanguage = lang;
      _indexedBundle = bundle;
      _index = _buildIndex(lang, bundle);
    }
    final accent = Color(
      ref.watch(sessionProfileProvider).hubAccentTheme.colorValue,
    );
    final trimmed = _query.trim();
    final ready =
        trimmed.length >= 2 || (trimmed.isNotEmpty && RegExp(r'\d').hasMatch(trimmed));
    final filter = _kindFilter;
    final browsing = filter != null && !ready;
    final results = browsing
        ? _index.where((h) => h.kind == filter).toList(growable: false)
        : ready
            ? _search(trimmed)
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
                  hintText: 'Spotlight: Pin, Code, Auto, Waffe, Cheat …',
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
                  ? _buildOverview(accent)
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
                      : _buildResults(results, accent, trimmed),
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

  Widget _buildOverview(Color accent) {
    final counts = <SpotlightKind, int>{};
    for (final hit in _index) {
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
    Color accent,
    String query,
  ) {
    final counts = <SpotlightKind, int>{};
    for (final hit in _index) {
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
    for (final kind in SpotlightKind.values) {
      final group = results.where((h) => h.kind == kind).toList();
      if (group.isEmpty) continue;
      children.add(
        Padding(
          padding: const EdgeInsets.fromLTRB(4, 12, 4, 4),
          child: Row(
            children: [
              Icon(kind.icon, size: 16, color: accent),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  '${kind.label} (${group.length})',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(color: accent, fontWeight: FontWeight.w900),
                ),
              ),
            ],
          ),
        ),
      );
      final all = _showsWholeKind(query, kind);
      for (final hit in all ? group : group.take(_perKind)) {
        children.add(
          ListTile(
            dense: true,
            contentPadding: const EdgeInsets.symmetric(horizontal: 4),
            title: Text(hit.title, maxLines: 1, overflow: TextOverflow.ellipsis),
            subtitle: hit.subtitle.isEmpty
                ? null
                : Text(hit.subtitle, maxLines: 1, overflow: TextOverflow.ellipsis),
            trailing: const Icon(Icons.north_east, size: 16),
            onTap: () => Navigator.of(context).pop(hit),
          ),
        );
      }
      if (!all && group.length > _perKind) {
        children.add(
          Padding(
            padding: const EdgeInsets.fromLTRB(4, 0, 4, 4),
            child: Text(
              '+${group.length - _perKind} weitere – Suchbegriff verfeinern',
              style: Theme.of(context).textTheme.bodySmall,
            ),
          ),
        );
      }
    }
    return ListView(
      padding: const EdgeInsets.fromLTRB(12, 0, 12, 24),
      children: children,
    );
  }
}
