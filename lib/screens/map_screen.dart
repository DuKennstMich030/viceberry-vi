import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:latlong2/latlong.dart';

import '../app.dart';
import '../models/poi_model.dart';
import '../providers/database_providers.dart';
import '../providers/map_filter_provider.dart';
import '../providers/story_shield_provider.dart';
import '../widgets/map/atlas_pin_layer.dart';

/// Interaktive Offline-Spielkarte auf Basis von `flutter_map` (`CrsSimple`)
/// mit GPU-Canvas-Pin-Layer (`AtlasPinLayer`), 64-Bit-Filterung, 1-Tap-Abhaken
/// und vulkan-sicherem HUD (bewusst ohne `BackdropFilter`).
class MapScreen extends ConsumerStatefulWidget {
  const MapScreen({super.key});

  @override
  ConsumerState<MapScreen> createState() => _MapScreenState();
}

class _MapScreenState extends ConsumerState<MapScreen> {
  static const String _atlasAssetPath = 'assets/sprites/pin_atlas_512.png';

  static final LatLngBounds _mapBounds = LatLngBounds(
    const LatLng(-1000.0, 0.0),
    const LatLng(0.0, 1000.0),
  );

  final MapController _mapController = MapController();
  final PinLayerController _pinController = PinLayerController();
  final TextEditingController _searchController = TextEditingController();

  ui.Image? _spriteAtlas;
  bool _mapReady = false;

  @override
  void initState() {
    super.initState();
    _loadSpriteAtlasIfPresent();
  }

  Future<void> _loadSpriteAtlasIfPresent() async {
    try {
      final data = await rootBundle.load(_atlasAssetPath);
      final codec = await ui.instantiateImageCodec(data.buffer.asUint8List());
      final frame = await codec.getNextFrame();
      if (!mounted) {
        frame.image.dispose();
        return;
      }
      setState(() => _spriteAtlas = frame.image);
    } catch (_) {
      // Kein Atlas-Asset vorhanden: AtlasPinLayer nutzt automatisch den Vektor-Fallback.
    }
  }

  @override
  void dispose() {
    _searchController.dispose();
    _pinController.dispose();
    _mapController.dispose();
    _spriteAtlas?.dispose();
    super.dispose();
  }

  void _handleMapTap(TapPosition tapPosition, LatLng _) {
    final offset = tapPosition.relative;
    if (offset == null || !_mapReady) return;

    final hit = AtlasPinLayer.hitTestPoi(
      camera: _mapController.camera,
      tapScreenOffset: offset,
      visiblePois: _pinController.visiblePois,
      hitRadiusPx: 26.0,
    );

    if (hit == null) {
      _pinController.setSelectedPoi(null);
      return;
    }

    HapticFeedback.selectionClick();
    _pinController.setSelectedPoi(hit.id);
    _showPoiDetailSheet(hit.id);
  }

  void _focusOnPoiId(String poiId) {
    final detail = ref.read(poiByIdProvider)[poiId];
    if (detail == null) return;

    final target = AtlasPinLayer.defaultPoiToLatLng(detail);
    if (_mapReady) {
      _mapController.move(target, 1.4);
    }
    _pinController.setSelectedPoi(detail.id);
    _showPoiDetailSheet(detail.id);
  }

  void _showPoiDetailSheet(String poiId) {
    final detail = ref.read(poiByIdProvider)[poiId];
    if (detail == null || !mounted) return;

    showModalBottomSheet<void>(
      context: context,
      backgroundColor: PalmGridTheme.surfaceBg,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
      ),
      builder: (BuildContext sheetContext) {
        return _PoiDetailBottomSheet(detail: detail);
      },
    ).whenComplete(() {
      if (mounted) {
        _pinController.setSelectedPoi(null);
      }
    });
  }

  void _openFilterSheet() {
    HapticFeedback.selectionClick();
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: PalmGridTheme.surfaceBg,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
      ),
      builder: (BuildContext sheetContext) {
        return const _MapFilterBottomSheet();
      },
    );
  }

  void _zoomBy(double delta) {
    if (!_mapReady) return;
    final cam = _mapController.camera;
    final nextZoom = (cam.zoom + delta).clamp(-1.0, 4.0);
    _mapController.move(cam.center, nextZoom);
  }

  void _resetCamera() {
    if (!_mapReady) return;
    HapticFeedback.selectionClick();
    _mapController.move(const LatLng(-500.0, 500.0), -0.35);
  }

  List<Polygon> _buildBaseGridPolygons(int maxStoryChapter) {
    final polygons = <Polygon>[
      // Eigenständige schematische Leonida-Basiskarte (Legal-by-Design)
      Polygon(
        points: const <LatLng>[
          LatLng(-920, 120),
          LatLng(-880, 740),
          LatLng(-760, 860),
          LatLng(-520, 910),
          LatLng(-260, 860),
          LatLng(-110, 620),
          LatLng(-160, 290),
          LatLng(-340, 120),
          LatLng(-680, 90),
        ],
        color: const Color(0xFF192734),
        borderColor: PalmGridTheme.oceanAccent.withValues(alpha: 0.35),
        borderStrokeWidth: 2.0,
      ),
      // Lake Leonida (schematisches Binnengewässer)
      Polygon(
        points: const <LatLng>[
          LatLng(-470, 420),
          LatLng(-440, 560),
          LatLng(-560, 590),
          LatLng(-610, 470),
        ],
        color: const Color(0xFF0E1D2B),
        borderColor: PalmGridTheme.oceanAccent.withValues(alpha: 0.28),
        borderStrokeWidth: 1.5,
      ),
    ];

    // Leichtgewichtiger Fog-of-War für Kapitel-3+ Nord-/Vice-City-Sektoren (ohne Blur)
    if (maxStoryChapter < 3) {
      polygons.add(
        Polygon(
          points: const <LatLng>[
            LatLng(-50, 50),
            LatLng(-50, 950),
            LatLng(-420, 950),
            LatLng(-420, 50),
          ],
          color: PalmGridTheme.scaffoldBg.withValues(alpha: 0.52),
          borderColor: PalmGridTheme.coralAccent.withValues(alpha: 0.4),
          borderStrokeWidth: 1.5,
        ),
      );
    }

    return polygons;
  }

  List<Polyline> _buildGridLines() {
    final lines = <Polyline>[];
    final gridColor = PalmGridTheme.borderSubtle.withValues(alpha: 0.35);

    for (var coord = 100.0; coord < 1000.0; coord += 100.0) {
      lines.add(
        Polyline(
          points: <LatLng>[LatLng(-coord, 0), LatLng(-coord, 1000)],
          color: gridColor,
          strokeWidth: 1.0,
        ),
      );
      lines.add(
        Polyline(
          points: <LatLng>[LatLng(0, coord), LatLng(-1000, coord)],
          color: gridColor,
          strokeWidth: 1.0,
        ),
      );
    }
    return lines;
  }

  @override
  Widget build(BuildContext context) {
    final isGerman = ref.watch(appLocaleProvider).languageCode == 'de';
    final filter = ref.watch(mapFilterProvider);
    final shield = ref.watch(storyShieldProvider);
    final visiblePois = ref.watch(filteredPoisProvider);
    final completedBitset = ref.watch(completedPoiBitsetProvider);

    _pinController.update(
      visiblePois: visiblePois,
      completedBitset: completedBitset,
      selectedPoiId: _pinController.selectedPoiId,
    );

    ref.listen<String?>(mapFocusRequestProvider, (String? prev, String? next) {
      if (next != null && next.isNotEmpty) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (!mounted) return;
          _focusOnPoiId(next);
          ref.read(mapFocusRequestProvider.notifier).clear();
        });
      }
    });

    return Stack(
      children: <Widget>[
        FlutterMap(
          mapController: _mapController,
          options: MapOptions(
            crs: const CrsSimple(),
            initialCenter: const LatLng(-500.0, 500.0),
            initialZoom: -0.35,
            minZoom: -1.0,
            maxZoom: 4.0,
            backgroundColor: const Color(0xFF0A141F),
            cameraConstraint: CameraConstraint.contain(bounds: _mapBounds),
            interactionOptions: const InteractionOptions(
              flags: InteractiveFlag.all & ~InteractiveFlag.rotate,
            ),
            onMapReady: () {
              _mapReady = true;
              final pendingFocus = ref.read(mapFocusRequestProvider);
              if (pendingFocus != null && pendingFocus.isNotEmpty) {
                _focusOnPoiId(pendingFocus);
                ref.read(mapFocusRequestProvider.notifier).clear();
              }
            },
            onTap: _handleMapTap,
          ),
          children: <Widget>[
            PolygonLayer(
              polygons: _buildBaseGridPolygons(shield.maxStoryChapter),
            ),
            PolylineLayer(
              polylines: _buildGridLines(),
            ),
            AtlasPinLayer(
              controller: _pinController,
              spriteAtlas: _spriteAtlas,
              pinSize: 26.0,
            ),
          ],
        ),

        // Oberes HUD (flacher Scrim statt BackdropFilter zur Vulkan-VRAM-Schonung)
        Positioned(
          top: 12,
          left: 12,
          right: 12,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: PalmGridTheme.surfaceBg.withValues(alpha: 0.94),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: PalmGridTheme.borderSubtle),
                ),
                child: Row(
                  children: <Widget>[
                    Expanded(
                      child: TextField(
                        controller: _searchController,
                        onChanged: (String value) {
                          ref
                              .read(mapFilterProvider.notifier)
                              .setSearchQuery(value);
                        },
                        style: const TextStyle(fontSize: 13),
                        decoration: InputDecoration(
                          isDense: true,
                          contentPadding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 10,
                          ),
                          prefixIcon: const Icon(Icons.search, size: 18),
                          hintText: isGerman
                              ? 'Pins suchen (DE / EN)...'
                              : 'Search pins (DE / EN)...',
                          suffixIcon: filter.searchQuery.isNotEmpty
                              ? IconButton(
                                  icon: const Icon(Icons.close, size: 16),
                                  onPressed: () {
                                    _searchController.clear();
                                    ref
                                        .read(mapFilterProvider.notifier)
                                        .setSearchQuery('');
                                  },
                                )
                              : null,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    IconButton.filledTonal(
                      tooltip: isGerman
                          ? 'Abgehakte ausblenden'
                          : 'Hide completed',
                      style: IconButton.styleFrom(
                        backgroundColor: filter.hideCompleted
                            ? PalmGridTheme.oceanAccent.withValues(alpha: 0.24)
                            : PalmGridTheme.surfaceElevated,
                        foregroundColor: filter.hideCompleted
                            ? PalmGridTheme.oceanAccent
                            : PalmGridTheme.textSecondary,
                      ),
                      icon: Icon(
                        filter.hideCompleted
                            ? Icons.visibility_off
                            : Icons.visibility_outlined,
                        size: 20,
                      ),
                      onPressed: () {
                        HapticFeedback.selectionClick();
                        ref
                            .read(mapFilterProvider.notifier)
                            .toggleHideCompleted();
                      },
                    ),
                    const SizedBox(width: 6),
                    IconButton.filledTonal(
                      tooltip: isGerman ? 'Kategorien filtern' : 'Filter pins',
                      style: IconButton.styleFrom(
                        backgroundColor: PalmGridTheme.surfaceElevated,
                        foregroundColor: PalmGridTheme.textPrimary,
                      ),
                      icon: const Icon(Icons.filter_list, size: 20),
                      onPressed: _openFilterSheet,
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 8),
              Align(
                alignment: Alignment.centerLeft,
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 5,
                  ),
                  decoration: BoxDecoration(
                    color: PalmGridTheme.surfaceBg.withValues(alpha: 0.9),
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: PalmGridTheme.borderSubtle),
                  ),
                  child: Text(
                    isGerman
                        ? '${visiblePois.length} Pins sichtbar · K${shield.maxStoryChapter}'
                        : '${visiblePois.length} pins visible · Ch.${shield.maxStoryChapter}',
                    style: const TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                      color: PalmGridTheme.textSecondary,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),

        // Karten-Steuerung unten rechts
        Positioned(
          right: 12,
          bottom: 16,
          child: Column(
            children: <Widget>[
              _MapControlButton(
                icon: Icons.add,
                tooltip: isGerman ? 'Hineinzoomen' : 'Zoom in',
                onPressed: () => _zoomBy(0.7),
              ),
              const SizedBox(height: 6),
              _MapControlButton(
                icon: Icons.remove,
                tooltip: isGerman ? 'Herauszoomen' : 'Zoom out',
                onPressed: () => _zoomBy(-0.7),
              ),
              const SizedBox(height: 6),
              _MapControlButton(
                icon: Icons.my_location,
                tooltip: isGerman ? 'Ansicht zurücksetzen' : 'Reset view',
                onPressed: _resetCamera,
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _MapControlButton extends StatelessWidget {
  const _MapControlButton({
    required this.icon,
    required this.tooltip,
    required this.onPressed,
  });

  final IconData icon;
  final String tooltip;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: PalmGridTheme.surfaceBg.withValues(alpha: 0.94),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(10),
        side: const BorderSide(color: PalmGridTheme.borderSubtle),
      ),
      child: IconButton(
        tooltip: tooltip,
        icon: Icon(icon, size: 20, color: PalmGridTheme.textPrimary),
        onPressed: onPressed,
      ),
    );
  }
}

class _PoiDetailBottomSheet extends ConsumerWidget {
  const _PoiDetailBottomSheet({required this.detail});

  final PoiDetail detail;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final lang = ref.watch(appLocaleProvider).languageCode;
    final isGerman = lang == 'de';
    final completedIds =
        ref.watch(completedPoiIdsProvider).valueOrNull ?? const <String>{};
    final isCompleted = completedIds.contains(detail.id);
    final theme = Theme.of(context);

    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 14, 20, 22),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            Center(
              child: Container(
                width: 36,
                height: 4,
                decoration: BoxDecoration(
                  color: PalmGridTheme.borderSubtle,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
            const SizedBox(height: 14),
            Wrap(
              spacing: 8,
              runSpacing: 6,
              children: <Widget>[
                Chip(
                  label: Text(detail.category.label.resolve(lang)),
                  visualDensity: VisualDensity.compact,
                ),
                Chip(
                  label: Text(
                    isGerman
                        ? 'Kapitel ${detail.storyChapter}'
                        : 'Chapter ${detail.storyChapter}',
                  ),
                  visualDensity: VisualDensity.compact,
                ),
                if (detail.isMissable)
                  Chip(
                    backgroundColor:
                        const Color(0xFFFF5252).withValues(alpha: 0.18),
                    label: Text(
                      isGerman ? 'Verpassbar' : 'Missable',
                      style: const TextStyle(color: Color(0xFFFF8A80)),
                    ),
                    visualDensity: VisualDensity.compact,
                  ),
              ],
            ),
            const SizedBox(height: 10),
            Text(
              detail.title.bilingual(lang),
              style: theme.textTheme.titleLarge,
            ),
            if (detail.description.isNotEmpty) ...<Widget>[
              const SizedBox(height: 8),
              Text(
                detail.description.resolve(lang),
                style: theme.textTheme.bodyMedium,
              ),
            ],
            if (detail.hint.isNotEmpty) ...<Widget>[
              const SizedBox(height: 10),
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: PalmGridTheme.surfaceElevated,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: PalmGridTheme.borderSubtle),
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    const Icon(
                      Icons.lightbulb_outline,
                      size: 16,
                      color: PalmGridTheme.oceanAccent,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        detail.hint.resolve(lang),
                        style: theme.textTheme.bodySmall,
                      ),
                    ),
                  ],
                ),
              ),
            ],
            if (detail.reward.isNotEmpty) ...<Widget>[
              const SizedBox(height: 8),
              Text(
                '${isGerman ? 'Belohnung' : 'Reward'}: ${detail.reward.resolve(lang)}',
                style: const TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: PalmGridTheme.coralAccent,
                ),
              ),
            ],
            const SizedBox(height: 16),
            FilledButton.icon(
              style: FilledButton.styleFrom(
                backgroundColor: isCompleted
                    ? PalmGridTheme.surfaceElevated
                    : PalmGridTheme.oceanAccent,
                foregroundColor: isCompleted
                    ? PalmGridTheme.textPrimary
                    : const Color(0xFF071A18),
              ),
              icon: Icon(
                isCompleted ? Icons.undo : Icons.check_circle_outline,
                size: 18,
              ),
              label: Text(
                isCompleted
                    ? (isGerman
                        ? 'Als offen markieren'
                        : 'Mark as incomplete')
                    : (isGerman
                        ? 'Als gefunden abhaken'
                        : 'Mark as found'),
              ),
              onPressed: () async {
                HapticFeedback.mediumImpact();
                await ref.read(userProgressDbProvider).setPoiCompleted(
                      poiId: detail.id,
                      isCompleted: !isCompleted,
                    );
              },
            ),
          ],
        ),
      ),
    );
  }
}

class _MapFilterBottomSheet extends ConsumerWidget {
  const _MapFilterBottomSheet();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final lang = ref.watch(appLocaleProvider).languageCode;
    final isGerman = lang == 'de';
    final filter = ref.watch(mapFilterProvider);
    final theme = Theme.of(context);

    return SafeArea(
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.of(context).size.height * 0.72,
        ),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 14, 20, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              Center(
                child: Container(
                  width: 36,
                  height: 4,
                  decoration: BoxDecoration(
                    color: PalmGridTheme.borderSubtle,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              const SizedBox(height: 12),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: <Widget>[
                  Text(
                    isGerman ? 'Karten-Kategorien' : 'Map Categories',
                    style: theme.textTheme.titleLarge,
                  ),
                  Row(
                    children: <Widget>[
                      TextButton(
                        onPressed: () {
                          HapticFeedback.selectionClick();
                          ref
                              .read(mapFilterProvider.notifier)
                              .enableAllCategories();
                        },
                        child: Text(isGerman ? 'Alle' : 'All'),
                      ),
                      TextButton(
                        onPressed: () {
                          HapticFeedback.selectionClick();
                          ref
                              .read(mapFilterProvider.notifier)
                              .clearAllCategories();
                        },
                        child: Text(isGerman ? 'Keine' : 'None'),
                      ),
                    ],
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Flexible(
                child: SingleChildScrollView(
                  child: Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: PoiCategory.values.map((PoiCategory category) {
                      final selected = filter.isCategoryEnabled(category);
                      return FilterChip(
                        label: Text(category.label.resolve(lang)),
                        selected: selected,
                        onSelected: (_) {
                          HapticFeedback.selectionClick();
                          ref
                              .read(mapFilterProvider.notifier)
                              .toggleCategory(category);
                        },
                      );
                    }).toList(growable: false),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
