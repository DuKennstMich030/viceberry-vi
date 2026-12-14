import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:latlong2/latlong.dart' hide Path;

import '../app.dart';
import '../models/custom_map_pin.dart';
import '../models/poi_model.dart';
import '../providers/custom_map_pins_provider.dart';
import '../providers/database_providers.dart';
import '../providers/global_counters_provider.dart';
import '../providers/map_filter_provider.dart';
import '../providers/session_profile_provider.dart';
import '../providers/story_shield_provider.dart';
import '../providers/vice_cash_provider.dart';
import '../utils/route_radar.dart';
import '../utils/vehicle_stats.dart';
import '../widgets/map/atlas_pin_layer.dart';
import '../widgets/map/district_dossier.dart';
import '../widgets/map/leonida_atlas_painter.dart';
import '../widgets/map/leonida_geometry.dart';

/// Interaktive Offline-Spielkarte auf Basis von `flutter_map` (`CrsSimple`)
/// mit automatischer Start-Einpassung (`CameraFit.bounds`), entkoppeltem
/// GPU-Canvas-Pin-Layer und vulkan-sicherem HUD ohne `BackdropFilter`.
class MapScreen extends ConsumerStatefulWidget {
  const MapScreen({
    super.key,
    this.tileProvider,
  });

  final TileProvider? tileProvider;

  @override
  ConsumerState<MapScreen> createState() => _MapScreenState();
}

class _MapScreenState extends ConsumerState<MapScreen>
    with SingleTickerProviderStateMixin {
  static const String _atlasAssetPath = 'assets/sprites/pin_atlas_512.png';
  static const double _minZoom = -10.0;
  static const double _maxZoom = 7.0;

  static final LatLngBounds _mapBounds = LatLngBounds(
    AtlasPinLayer.toLatLng(0.0, 1000.0),
    AtlasPinLayer.toLatLng(1000.0, 0.0),
  );

  // Karte füllt den gesamten Bildschirm von Rand zu Rand (kein Letterbox-Rahmen).
  static final CameraFit _initialCameraFit = CameraFit.insideBounds(
    bounds: _mapBounds,
    minZoom: _minZoom,
    maxZoom: _maxZoom,
  );

  /// Startansicht: Mitte von Leonida + Fit-Zoom (wird in onMapReady gesetzt).
  static final LatLng _defaultCenter = AtlasPinLayer.toLatLng(500.0, 500.0);
  double get _defaultZoom => _fitZoom ?? _minZoomLimit;

  final MapController _mapController = MapController();
  final PinLayerController _pinController = PinLayerController();
  final TextEditingController _searchController = TextEditingController();
  late final AnimationController _selectionPulseController;

  ui.Image? _spriteAtlas;
  bool _mapReady = false;
  bool _legendOpen = false;
  double? _fitZoom;
  AtlasStyle _atlasStyle = AtlasStyle.gtaClassic;
  String? _radarVehicle;
  Offset? _routeTarget;
  double _minZoomLimit = _minZoom;

  @override
  void initState() {
    super.initState();
    try {
      _atlasStyle = _restoreAtlasStyle();
    } catch (_) {
      _atlasStyle = AtlasStyle.gtaClassic;
    }
    _selectionPulseController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 900),
    )
      ..repeat(reverse: true)
      ..addListener(() {
        _pinController.setSelectionPulse(_selectionPulseController.value);
      });
    _syncPinLayer(
      visiblePois: ref.read(filteredPoisProvider),
      completedBitset: ref.read(completedPoiBitsetProvider),
    );
    _loadSpriteAtlasIfPresent();
  }

  void _syncPinLayer({
    required List<PoiIndexEntry> visiblePois,
    required Uint8List completedBitset,
  }) {
    final selectedId = _pinController.selectedPoiId;
    final selectedPoi = selectedId == null
        ? null
        : ref.read(poiByIdProvider)[selectedId];
    final pois = selectedPoi == null ||
            visiblePois.any((poi) => poi.id == selectedPoi.id)
        ? visiblePois
        : <PoiIndexEntry>[...visiblePois, selectedPoi];
    _pinController.update(
      visiblePois: pois,
      completedBitset: completedBitset,
      selectedPoiId: selectedId,
    );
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
    _selectionPulseController.dispose();
    _pinController.dispose();
    _mapController.dispose();
    _spriteAtlas?.dispose();
    super.dispose();
  }

  static const String _atlasStyleKey = 'map_atlas_style';

  AtlasStyle _restoreAtlasStyle() {
    final stored = ref.read(sharedPreferencesProvider).getString(_atlasStyleKey);
    for (final style in AtlasStyle.values) {
      if (style.name == stored) return style;
    }
    return AtlasStyle.gtaClassic;
  }

  static String _styleLabel(AtlasStyle style, bool isGerman) => switch (style) {
        AtlasStyle.gtaClassic => 'GTA Classic',
        AtlasStyle.neonBlueprint => 'Neon Blueprint',
        AtlasStyle.nightSatellite => isGerman ? 'Nacht-Satellit' : 'Night Satellite',
      };

  void _cycleAtlasStyle() {
    final next = AtlasStyle
        .values[(_atlasStyle.index + 1) % AtlasStyle.values.length];
    HapticFeedback.selectionClick();
    setState(() => _atlasStyle = next);
    try {
      unawaited(
        ref.read(sharedPreferencesProvider).setString(_atlasStyleKey, next.name),
      );
    } catch (_) {
      // Stil bleibt für diese Sitzung aktiv, auch ohne persistenten Speicher.
    }
    final isGerman = ref.read(appLocaleProvider).languageCode == 'de';
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          duration: const Duration(milliseconds: 1200),
          content: Text(
            isGerman
                ? 'Kartenstil: ${_styleLabel(next, true)}'
                : 'Map style: ${_styleLabel(next, false)}',
          ),
        ),
      );
  }

  /// Klemmt jede Zielkoordinate auf gültige Werte innerhalb von [_mapBounds]
  /// (Breite -85..85, Länge -180..180); NaN/Infinity fallen auf die Kartenmitte.
  static LatLng _clampLatLng(LatLng point) {
    final centerLat = (_mapBounds.south + _mapBounds.north) / 2;
    final centerLng = (_mapBounds.west + _mapBounds.east) / 2;
    final south = math.max(-85.0, _mapBounds.south);
    final north = math.min(85.0, _mapBounds.north);
    final west = math.max(-180.0, _mapBounds.west);
    final east = math.min(180.0, _mapBounds.east);
    final lat = point.latitude.isFinite ? point.latitude : centerLat;
    final lng = point.longitude.isFinite ? point.longitude : centerLng;
    return LatLng(
      lat.clamp(south, north).toDouble(),
      lng.clamp(west, east).toDouble(),
    );
  }

  /// Einziger Einstieg für Kamerafahrten: validiert Ziel und Zoom und fängt
  /// jede Exception ab, damit die Karte nie abstürzt oder leer bleibt.
  void _safeMove(LatLng target, [double? zoom]) {
    if (!mounted || !_mapReady) return;
    try {
      final requested = zoom ?? _mapController.camera.zoom;
      final safeZoom = requested.isFinite
          ? requested.clamp(_minZoomLimit, _maxZoom).toDouble()
          : (_fitZoom ?? _minZoomLimit);
      _mapController.move(_clampLatLng(target), safeZoom);
    } catch (_) {
      _recoverCamera();
    }
  }

  void _recoverCamera() {
    try {
      _mapController.fitCamera(_initialCameraFit);
    } catch (_) {
      // Kamera ist noch nicht bereit – nächster Aufruf versucht es erneut.
    }
  }

  void _setRoute(PoiIndexEntry? poi) {
    if (!mounted) return;
    setState(() => _routeTarget = poi == null ? null : Offset(poi.x, poi.y));
  }

  void _handleMapTap(TapPosition tapPosition, LatLng _) {
    final offset = tapPosition.relative;
    if (offset == null || !_mapReady) return;

    final hit = AtlasPinLayer.hitTestPoi(
      camera: _mapController.camera,
      tapScreenOffset: offset,
      visiblePois: _pinController.visiblePois,
      hitRadiusPx: 28.0,
    );

    if (hit == null) {
      _setRoute(null);
      _pinController.setSelectedPoi(null);
      _syncPinLayer(
        visiblePois: ref.read(filteredPoisProvider),
        completedBitset: ref.read(completedPoiBitsetProvider),
      );
      return;
    }

    HapticFeedback.selectionClick();
    _pinController.setSelectedPoi(hit.id);
    _setRoute(hit);
    _showPoiDetailSheet(hit.id);
  }

  void _focusOnPoiId(String poiId) {
    final detail = ref.read(poiByIdProvider)[poiId];
    if (detail == null) return;

    final target = AtlasPinLayer.defaultPoiToLatLng(detail);
    if (_mapReady) {
      _safeMove(target, _mapController.camera.zoom + 1.2);
    }
    _pinController.setSelectedPoi(detail.id);
    _setRoute(detail);
    _syncPinLayer(
      visiblePois: ref.read(filteredPoisProvider),
      completedBitset: ref.read(completedPoiBitsetProvider),
    );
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
      builder: (sheetContext) {
        return _PoiDetailBottomSheet(detail: detail);
      },
    ).whenComplete(() {
      if (mounted) {
        _setRoute(null);
        _pinController.setSelectedPoi(null);
        _syncPinLayer(
          visiblePois: ref.read(filteredPoisProvider),
          completedBitset: ref.read(completedPoiBitsetProvider),
        );
      }
    });
  }

  Future<void> _promptCustomMapPin(LatLng point) async {
    final controller = TextEditingController();
    final isGerman = ref.read(appLocaleProvider).languageCode == 'de';
    final name = await showDialog<String>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(isGerman ? 'Eigenen Pin setzen' : 'Add custom pin'),
        content: TextField(
          controller: controller,
          autofocus: true,
          maxLength: 32,
          textCapitalization: TextCapitalization.sentences,
          textInputAction: TextInputAction.done,
          decoration: InputDecoration(
            labelText: isGerman ? 'Name des Pins' : 'Pin name',
          ),
          onSubmitted: (value) => Navigator.of(dialogContext).pop(value),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(),
            child: Text(isGerman ? 'Abbrechen' : 'Cancel'),
          ),
          FilledButton(
            onPressed: () =>
                Navigator.of(dialogContext).pop(controller.text),
            child: Text(isGerman ? 'Pin speichern' : 'Save pin'),
          ),
        ],
      ),
    );
    controller.dispose();
    if (name == null || name.trim().isEmpty || !mounted) return;

    await ref.read(customMapPinsProvider.notifier).addPin(
          name: name,
          x: point.longitude / AtlasPinLayer.crsScale,
          y: -point.latitude / AtlasPinLayer.crsScale,
        );
    if (!mounted) return;
    HapticFeedback.lightImpact();
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          isGerman ? 'Eigener Pin gespeichert.' : 'Custom pin saved.',
        ),
      ),
    );
  }

  void _showCustomPinDetailSheet(CustomMapPin pin) {
    final isGerman = ref.read(appLocaleProvider).languageCode == 'de';
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: PalmGridTheme.surfaceBg,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
      ),
      builder: (sheetContext) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 18, 20, 22),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  const Icon(Icons.push_pin, color: PalmGridTheme.coralAccent),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      pin.name,
                      style: Theme.of(context).textTheme.titleLarge,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              OutlinedButton.icon(
                style: OutlinedButton.styleFrom(
                  foregroundColor: const Color(0xFFFF8A80),
                ),
                onPressed: () async {
                  HapticFeedback.mediumImpact();
                  await ref
                      .read(customMapPinsProvider.notifier)
                      .removePin(pin.id);
                  if (sheetContext.mounted) {
                    Navigator.of(sheetContext).pop();
                  }
                },
                icon: const Icon(Icons.delete_outline),
                label: Text(
                  isGerman ? 'Eigenen Pin löschen' : 'Delete custom pin',
                ),
              ),
            ],
          ),
        ),
      ),
    );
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
      builder: (sheetContext) {
        return const _MapFilterBottomSheet();
      },
    );
  }

  void _zoomBy(double delta) {
    if (!_mapReady) return;
    final cam = _mapController.camera;
    _safeMove(cam.center, cam.zoom + delta);
  }

  void _goToDistrict(LeonidaDistrict district) {
    if (!_mapReady) return;
    HapticFeedback.selectionClick();
    final base = _fitZoom ?? _mapController.camera.zoom;
    _safeMove(
      AtlasPinLayer.toLatLng(district.center.dx, district.center.dy),
      base + district.zoomBoost,
    );
  }

  void _openDistrict(LeonidaDistrict district) {
    _goToDistrict(district);
    final pinCount = ref
        .read(poiIndexProvider)
        .where((poi) => poi.regionId == district.id)
        .length;
    showDistrictDossier(
      context,
      districtId: district.id,
      name: district.name,
      pinCount: pinCount,
      onShowOnMap: () => _goToDistrict(district),
    );
  }

  Widget _districtBar() {
    return SizedBox(
      height: 34,
      child: ListView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.only(right: 68),
        children: [
          for (final district in LeonidaGeometry.districts)
            Padding(
              padding: const EdgeInsets.only(right: 6),
              child: ActionChip(
                visualDensity: VisualDensity.compact,
                avatar: const Icon(Icons.place, size: 14),
                label: Text(district.name, style: const TextStyle(fontSize: 12)),
                onPressed: () => _openDistrict(district),
              ),
            ),
        ],
      ),
    );
  }

  Widget _legend(bool isGerman) {
    final entries = <(Color, String)>[
      (const Color(0xFFE0B77A), isGerman ? 'Highway' : 'Highway'),
      (const Color(0xFFB9C5B2), isGerman ? 'Hauptstraße' : 'Main road'),
      (const Color(0xFF89968B), isGerman ? 'Brücke' : 'Bridge'),
      (const Color(0xFFE2C98A), isGerman ? 'Sandstrand' : 'Beach'),
      (const Color(0xFF1E4A3C), isGerman ? 'Sumpf / Everglades' : 'Swamp'),
      (const Color(0xFF9A8763), isGerman ? 'Hafen-Pier' : 'Harbor pier'),
      (PalmGridTheme.coralAccent, isGerman ? 'Offener Pin' : 'Open pin'),
    ];
    return _glass(
      radius: 14,
      padding: const EdgeInsets.all(8),
      child: AnimatedSize(
        duration: const Duration(milliseconds: 180),
        alignment: Alignment.bottomLeft,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            InkWell(
              onTap: () => setState(() => _legendOpen = !_legendOpen),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(Icons.map_outlined, size: 16),
                  const SizedBox(width: 6),
                  Text(
                    isGerman ? 'Legende' : 'Legend',
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  Icon(
                    _legendOpen ? Icons.expand_more : Icons.expand_less,
                    size: 16,
                  ),
                ],
              ),
            ),
            if (_legendOpen)
              for (final entry in entries)
                Padding(
                  padding: const EdgeInsets.only(top: 5),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        width: 18,
                        height: 6,
                        decoration: BoxDecoration(
                          color: entry.$1,
                          borderRadius: BorderRadius.circular(3),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Text(entry.$2, style: const TextStyle(fontSize: 11)),
                    ],
                  ),
                ),
          ],
        ),
      ),
    );
  }

  void _resetCamera() {
    if (!mounted || !_mapReady) return;
    HapticFeedback.selectionClick();
    final fitZoom = _fitZoom;
    if (fitZoom == null || !fitZoom.isFinite) {
      _recoverCamera();
      return;
    }
    // Exakte Mitte von Leonida + Standard-Zoom (nie in einen leeren Bereich).
    _safeMove(_defaultCenter, _defaultZoom);
  }

  /// Offene, sichtbare Pins nach Luftlinie ab dem aktiven Safehouse (max. [limit]).
  List<PoiIndexEntry> _nearestOpenPins(int limit) {
    final shield = ref.read(storyShieldProvider);
    final bitset = ref.read(completedPoiBitsetProvider);
    final found = ref.read(foundPoiIdsProvider);
    final origin = ref.read(sessionProfileProvider).activeSafehouse.point;
    double distSq(PoiIndexEntry poi) =>
        (poi.x - origin.dx) * (poi.x - origin.dx) +
        (poi.y - origin.dy) * (poi.y - origin.dy);
    final open = ref.read(poiIndexProvider).where((poi) {
      return shield.isVisible(
            storyChapter: poi.storyChapter,
            spoilerTier: poi.spoilerTier,
          ) &&
          !isPoiCompletedInBitset(bitset, poi.idx) &&
          !found.contains(poi.id);
    }).toList()
      ..sort((a, b) => distSq(a).compareTo(distSq(b)));
    return open.take(limit).toList(growable: false);
  }

  void _focusPoiFromRadar(PoiIndexEntry poi) {
    HapticFeedback.lightImpact();
    _safeMove(
      AtlasPinLayer.defaultPoiToLatLng(poi),
      _defaultZoom + 0.6,
    );
    _pinController.setSelectedPoi(poi.id);
    _setRoute(poi);
    _syncPinLayer(
      visiblePois: ref.read(filteredPoisProvider),
      completedBitset: ref.read(completedPoiBitsetProvider),
    );
  }

  /// GPS-Ziel-Radar: die 5 nächsten offenen Pins ab dem aktiven Safehouse.
  void _openGpsRadar() {
    if (!mounted || !_mapReady) return;
    HapticFeedback.selectionClick();
    final isGerman = ref.read(appLocaleProvider).languageCode == 'de';
    final targets = _nearestOpenPins(5);
    if (targets.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            isGerman ? 'Keine offenen Ziele mehr.' : 'No open targets left.',
          ),
        ),
      );
      return;
    }
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: PalmGridTheme.surfaceBg,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
      ),
      builder: (sheetContext) => _GpsRadarSheet(
        targets: targets,
        initialVehicle: _radarVehicle,
        onVehicleChanged: (name) => _radarVehicle = name,
        onSelect: (poi) {
          Navigator.of(sheetContext).pop();
          _focusPoiFromRadar(poi);
        },
      ),
    );
  }

  void _focusNextOpenPin() {
    if (!_mapReady) return;
    final shield = ref.read(storyShieldProvider);
    final bitset = ref.read(completedPoiBitsetProvider);
    final completedIds =
        ref.read(completedPoiIdsProvider).valueOrNull ?? const <String>{};
    final sessionPins = ref.read(sessionProfileProvider).checkedCardPins;
    final center = _mapController.camera.center;
    final centerX = center.longitude / AtlasPinLayer.crsScale;
    final centerY = -center.latitude / AtlasPinLayer.crsScale;
    final candidates = ref.read(poiIndexProvider).where((poi) {
      return poi.storyChapter == shield.maxStoryChapter &&
          shield.isVisible(
            storyChapter: poi.storyChapter,
            spoilerTier: poi.spoilerTier,
          ) &&
          !isPoiCompletedInBitset(bitset, poi.idx) &&
          !completedIds.contains(poi.id) &&
          !sessionPins.contains(poi.id);
    }).toList()
      ..sort((a, b) {
        final aDistance =
            (a.x - centerX) * (a.x - centerX) + (a.y - centerY) * (a.y - centerY);
        final bDistance =
            (b.x - centerX) * (b.x - centerX) + (b.y - centerY) * (b.y - centerY);
        return aDistance.compareTo(bDistance);
      });
    if (candidates.isEmpty) {
      final isGerman = ref.read(appLocaleProvider).languageCode == 'de';
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            isGerman
                ? 'Keine offenen Pins in Kapitel ${shield.maxStoryChapter}.'
                : 'No open pins in Chapter ${shield.maxStoryChapter}.',
          ),
        ),
      );
      return;
    }

    final nextPin = candidates.first;
    HapticFeedback.lightImpact();
    _safeMove(
      AtlasPinLayer.defaultPoiToLatLng(nextPin),
      _defaultZoom + 0.6,
    );
    _pinController.setSelectedPoi(nextPin.id);
    _syncPinLayer(
      visiblePois: ref.read(filteredPoisProvider),
      completedBitset: bitset,
    );
  }

  Future<void> _applyQuickFilter(String filterKey) async {
    final notifier = ref.read(mapFilterProvider.notifier);
    final collectibleMask = PoiCategory.collectibleCard.bitMask |
        PoiCategory.cocaineFlamingo.bitMask |
        PoiCategory.publication.bitMask |
        PoiCategory.meditation.bitMask;
    switch (filterKey) {
      case 'safe':
        await notifier.setCategoryMask(PoiCategory.safe.bitMask);
        await notifier.setHideCompleted(false);
        break;
      case 'missable':
        await notifier.setCategoryMask(PoiCategory.missable.bitMask);
        await notifier.setHideCompleted(false);
        break;
      case 'collectibles':
        await notifier.setCategoryMask(collectibleMask);
        await notifier.setHideCompleted(false);
        break;
      case 'open':
        await notifier.setCategoryMask(PoiCategory.allMask);
        await notifier.setHideCompleted(true);
        break;
      default:
        await notifier.setCategoryMask(PoiCategory.allMask);
        await notifier.setHideCompleted(false);
        break;
    }
  }

  String _districtName(String regionId) {
    return switch (regionId) {
      'vice_beach' => 'Vice Beach',
      'ocean_drive' => 'Ocean Drive',
      'downtown_vice' => 'Downtown Vice',
      'port_vice' => 'Port Vice',
      'starfish_island' => 'Starfish Island',
      'grassrivers' => 'Grassrivers',
      'ambrosia' => 'Ambrosia',
      'leonida_keys' => 'Leonida Keys',
      _ => regionId
          .split('_')
          .map((part) => part.isEmpty
              ? part
              : '${part[0].toUpperCase()}${part.substring(1)}')
          .join(' '),
    };
  }

  void _showDistrictProgress(bool isGerman) {
    final pois = ref.read(poiIndexProvider);
    final foundIds = ref.read(foundPoiIdsProvider);
    final districtPins = <String, List<PoiIndexEntry>>{};
    for (final poi in pois) {
      districtPins.putIfAbsent(poi.regionId, () => <PoiIndexEntry>[]).add(poi);
    }
    final districts = districtPins.keys.toList()
      ..sort((a, b) => _districtName(a).compareTo(_districtName(b)));

    showModalBottomSheet<void>(
      context: context,
      backgroundColor: PalmGridTheme.surfaceBg,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
      ),
      builder: (sheetContext) => SafeArea(
        child: ConstrainedBox(
          constraints: BoxConstraints(
            maxHeight: MediaQuery.sizeOf(sheetContext).height * 0.78,
          ),
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(20, 18, 20, 24),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  isGerman ? 'Bezirksfortschritt' : 'District progress',
                  style: Theme.of(sheetContext).textTheme.titleLarge,
                ),
                const SizedBox(height: 4),
                Text(
                  isGerman
                      ? 'Gefundene Pins im Verhältnis zu allen Karten-Pins.'
                      : 'Found pins compared with all map pins.',
                  style: Theme.of(sheetContext).textTheme.bodySmall,
                ),
                const SizedBox(height: 10),
                ...districts.map((district) {
                  final districtPois = districtPins[district]!;
                  final foundCount = districtPois
                      .where((poi) => foundIds.contains(poi.id))
                      .length;
                  return Padding(
                    padding: const EdgeInsets.symmetric(vertical: 5),
                    child: Row(
                      children: [
                        Expanded(
                          child: Text(
                            _districtName(district),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Text(
                          '$foundCount / ${districtPois.length}',
                          style: const TextStyle(
                            color: PalmGridTheme.textSecondary,
                            fontFeatures: [ui.FontFeature.tabularFigures()],
                          ),
                        ),
                      ],
                    ),
                  );
                }),
                const Divider(height: 22),
                Text(
                  isGerman ? 'Karten-Legende' : 'Map legend',
                  style: Theme.of(sheetContext).textTheme.titleSmall,
                ),
                const SizedBox(height: 4),
                _legendEntry(Icons.lock_outline, const Color(0xFFFFD54F),
                    isGerman ? 'Safe / Tresor' : 'Safe / vault'),
                _legendEntry(Icons.build_outlined, PalmGridTheme.oceanAccent,
                    isGerman ? 'Ausrüstung / Tür' : 'Equipment / keypad'),
                _legendEntry(Icons.star_outline, PalmGridTheme.coralAccent,
                    isGerman ? 'Sammelobjekt' : 'Collectible'),
                _legendEntry(Icons.help_outline, const Color(0xFFBA68C8),
                    isGerman ? 'Geheimnis / Easter Egg' : 'Secret / Easter egg'),
                _legendEntry(Icons.check_circle, const Color(0xFF66D19E),
                    isGerman ? 'Als gefunden markiert' : 'Marked as found'),
                const SizedBox(height: 8),
                Text(
                  isGerman
                      ? 'Linien zeigen Autobahnen und Hauptstraßen; Höhenlinien und Schattierungen markieren Relief und Meerestiefen.'
                      : 'Lines show highways and main roads; contours and shading mark terrain and sea depth.',
                  style: Theme.of(sheetContext).textTheme.bodySmall,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _legendEntry(IconData icon, Color color, String label) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        children: [
          Icon(icon, size: 19, color: color),
          const SizedBox(width: 10),
          Text(label),
        ],
      ),
    );
  }

  Widget _quickFilterChip({
    required String label,
    required bool selected,
    required String filterKey,
  }) {
    return Padding(
      padding: const EdgeInsets.only(right: 6),
      child: FilterChip(
        visualDensity: VisualDensity.compact,
        label: Text(label),
        selected: selected,
        onSelected: (_) {
          HapticFeedback.selectionClick();
          _applyQuickFilter(filterKey);
        },
      ),
    );
  }

  Widget _glass({
    required Widget child,
    EdgeInsets padding = EdgeInsets.zero,
    double radius = 12,
  }) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(radius),
      child: BackdropFilter(
        filter: ui.ImageFilter.blur(sigmaX: 12, sigmaY: 12),
        child: Container(
          padding: padding,
          decoration: BoxDecoration(
            color: const Color(0xFF0B1620).withValues(alpha: 0.52),
            borderRadius: BorderRadius.circular(radius),
            border: Border.all(color: Colors.white.withValues(alpha: 0.2)),
          ),
          child: child,
        ),
      ),
    );
  }

  Widget _safehouseMenu(Safehouse active, bool isGerman) {
    return PopupMenuButton<Safehouse>(
      tooltip: isGerman ? 'Safehouse wählen' : 'Choose safehouse',
      initialValue: active,
      onSelected: (house) {
        HapticFeedback.selectionClick();
        ref.read(sessionProfileProvider.notifier).setActiveSafehouse(house);
      },
      itemBuilder: (_) => [
        for (final house in Safehouse.values)
          PopupMenuItem<Safehouse>(
            value: house,
            child: Text(house.label),
          ),
      ],
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
        decoration: BoxDecoration(
          color: PalmGridTheme.oceanAccent.withValues(alpha: 0.16),
          borderRadius: BorderRadius.circular(8),
          border: Border.all(
            color: PalmGridTheme.oceanAccent.withValues(alpha: 0.6),
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.home_work_outlined,
                size: 14, color: PalmGridTheme.oceanAccent),
            const SizedBox(width: 4),
            ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 110),
              child: Text(
                active.label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                  color: PalmGridTheme.oceanAccent,
                ),
              ),
            ),
            const Icon(Icons.arrow_drop_down,
                size: 16, color: PalmGridTheme.oceanAccent),
          ],
        ),
      ),
    );
  }

  Widget _routeStatus(RouteInfo route, bool isGerman) {
    const neon = Color(0xFF00F0FF);
    return Row(
      children: [
        const Icon(Icons.navigation, size: 14, color: neon),
        const SizedBox(width: 6),
        Expanded(
          child: Text(
            isGerman
                ? 'GPS ab ${route.hub.name}: ${route.distanceLabel} · ${route.timeLabel}'
                : 'GPS from ${route.hub.name}: ${route.distanceLabel} · ${route.timeLabel}',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w700,
              color: neon,
            ),
          ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final isGerman = ref.watch(appLocaleProvider).languageCode == 'de';
    final customPins = ref.watch(customMapPinsProvider);
    final maxStoryChapter = ref.watch(
      storyShieldProvider.select((s) => s.maxStoryChapter),
    );
    final hideCompleted = ref.watch(
      mapFilterProvider.select((f) => f.hideCompleted),
    );
    final hasSearchQuery = ref.watch(
      mapFilterProvider.select((f) => f.searchQuery.isNotEmpty),
    );
    final mapFilters = ref.watch(mapFilterProvider);
    final safehouse = ref.watch(
      sessionProfileProvider.select((p) => p.activeSafehouse),
    );
    final garage = ref.watch(viceCashProvider.select((c) => c.garage));
    final tuning = ref.watch(viceCashProvider.select((c) => c.tuning));
    final routeTarget = _routeTarget;
    VehicleStat? radarVehicle;
    for (final v in ownedRoadVehicles(garage)) {
      if (v.name == _radarVehicle) radarVehicle = v;
    }
    final route = routeTarget == null
        ? null
        : computeRoute(
            target: routeTarget,
            garage: garage,
            origin: RouteHub(safehouse.label, safehouse.point),
            vehicle: radarVehicle,
            tuning: tuning,
          );
    final collectiblesMask = PoiCategory.collectibleCard.bitMask |
        PoiCategory.cocaineFlamingo.bitMask |
        PoiCategory.publication.bitMask |
        PoiCategory.meditation.bitMask;

    ref.listen(filteredPoisProvider, (prev, next) {
      _syncPinLayer(
        visiblePois: next,
        completedBitset: ref.read(completedPoiBitsetProvider),
      );
    });

    ref.listen(completedPoiBitsetProvider, (prev, next) {
      _syncPinLayer(
        visiblePois: ref.read(filteredPoisProvider),
        completedBitset: next,
      );
    });

    ref.listen(mapFocusRequestProvider, (prev, next) {
      if (next != null && next.isNotEmpty) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (!mounted) return;
          _focusOnPoiId(next);
          ref.read(mapFocusRequestProvider.notifier).clear();
        });
      }
    });

    final activeTileProvider = widget.tileProvider;

    return Stack(
      children: [
        FlutterMap(
          mapController: _mapController,
          options: MapOptions(
            crs: const CrsSimple(),
            initialCameraFit: _initialCameraFit,
            minZoom: _minZoomLimit,
            maxZoom: _maxZoom,
            backgroundColor: const Color(0xFF0A141F),
            cameraConstraint: CameraConstraint.containCenter(
              bounds: _mapBounds,
            ),
            interactionOptions: const InteractionOptions(
              flags: InteractiveFlag.all & ~InteractiveFlag.rotate,
            ),
            onMapReady: () {
              _mapReady = true;
              final fit = _mapController.camera.zoom;
              _fitZoom = fit;
              // Entspricht minScale 0.9: nie weiter als 90 % der Fit-Ansicht heraus.
              setState(() {
                _minZoomLimit = (fit + math.log(0.9) / math.ln2)
                    .clamp(_minZoom, _maxZoom)
                    .toDouble();
              });
              final pendingFocus = ref.read(mapFocusRequestProvider);
              if (pendingFocus != null && pendingFocus.isNotEmpty) {
                _focusOnPoiId(pendingFocus);
                ref.read(mapFocusRequestProvider.notifier).clear();
              }
            },
            onTap: _handleMapTap,
            onLongPress: (_, point) =>
                unawaited(_promptCustomMapPin(point)),
          ),
          children: [
            if (activeTileProvider != null)
              TileLayer(
                tileProvider: activeTileProvider,
                tileDimension: 512,
                zoomOffset: -1,
                maxNativeZoom: 5,
                panBuffer: 0,
                keepBuffer: 1,
                tileUpdateTransformer: TileUpdateTransformers.debounce(
                  const Duration(milliseconds: 120),
                ),
              )
            else ...[
              Builder(
                builder: (mapContext) => CustomPaint(
                  size: Size.infinite,
                  painter: LeonidaAtlasPainter(
                    camera: MapCamera.of(mapContext),
                    includeNorthFog: maxStoryChapter < 3,
                    style: _atlasStyle,
                    routeFrom: route?.hub.point,
                    routeTo: route?.target,
                  ),
                ),
              ),
            ],
            AtlasPinLayer(
              controller: _pinController,
              spriteAtlas: _spriteAtlas,
              pinSize: 28.0,
            ),
            MarkerLayer(
              markers: customPins.map((pin) {
                return Marker(
                  point: AtlasPinLayer.toLatLng(pin.x, pin.y),
                  width: 42,
                  height: 46,
                  alignment: Alignment.topCenter,
                  child: Tooltip(
                    message: pin.name,
                    child: GestureDetector(
                      onTap: () => _showCustomPinDetailSheet(pin),
                      child: const Icon(
                        Icons.push_pin,
                        color: PalmGridTheme.coralAccent,
                        size: 31,
                        shadows: [
                          Shadow(color: Colors.black87, blurRadius: 5),
                        ],
                      ),
                    ),
                  ),
                );
              }).toList(growable: false),
            ),
          ],
        ),

        // Oberes HUD (flacher Scrim statt BackdropFilter zur Vulkan-VRAM-Schonung)
        Positioned(
          top: MediaQuery.paddingOf(context).top + kToolbarHeight + 4,
          left: 12,
          right: 12,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _glass(
                padding: const EdgeInsets.all(8),
                radius: 14,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: _searchController,
                        onChanged: (value) {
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
                          suffixIcon: hasSearchQuery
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
                        backgroundColor: hideCompleted
                            ? PalmGridTheme.oceanAccent.withValues(alpha: 0.24)
                            : PalmGridTheme.surfaceElevated,
                        foregroundColor: hideCompleted
                            ? PalmGridTheme.oceanAccent
                            : PalmGridTheme.textSecondary,
                      ),
                      icon: Icon(
                        hideCompleted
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
                    const SizedBox(height: 6),
                    Row(
                      children: [
                        const Expanded(child: _MapPinCountBadge()),
                        const SizedBox(width: 6),
                        _safehouseMenu(safehouse, isGerman),
                      ],
                    ),
                    if (route != null) ...[
                      const SizedBox(height: 4),
                      _routeStatus(route, isGerman),
                    ],
                  ],
                ),
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  Expanded(
                    child: SizedBox(
                      height: 38,
                      child: ListView(
                        scrollDirection: Axis.horizontal,
                        padding: const EdgeInsets.only(right: 68),
                        children: [
                          _quickFilterChip(
                            label: isGerman ? 'Alle' : 'All',
                            filterKey: 'all',
                            selected: mapFilters.activeCategoryMask ==
                                    PoiCategory.allMask &&
                                !mapFilters.hideCompleted,
                          ),
                          _quickFilterChip(
                            label: isGerman ? 'Safes' : 'Safes',
                            filterKey: 'safe',
                            selected: mapFilters.activeCategoryMask ==
                                PoiCategory.safe.bitMask,
                          ),
                          _quickFilterChip(
                            label: isGerman ? 'Verpassbar' : 'Missable',
                            filterKey: 'missable',
                            selected: mapFilters.activeCategoryMask ==
                                PoiCategory.missable.bitMask,
                          ),
                          _quickFilterChip(
                            label: isGerman ? 'Collectibles' : 'Collectibles',
                            filterKey: 'collectibles',
                            selected: mapFilters.activeCategoryMask ==
                                collectiblesMask,
                          ),
                          _quickFilterChip(
                            label: isGerman ? 'Offen' : 'Open',
                            filterKey: 'open',
                            selected: mapFilters.hideCompleted,
                          ),
                        ],
                      ),
                    ),
                  ),
                  IconButton(
                    tooltip: isGerman
                        ? 'Bezirksfortschritt und Legende'
                        : 'District progress and legend',
                    visualDensity: VisualDensity.compact,
                    onPressed: () => _showDistrictProgress(isGerman),
                    icon: const Icon(Icons.info_outline, size: 20),
                  ),
                ],
              ),
              const SizedBox(height: 4),
              _districtBar(),
            ],
          ),
        ),

        Positioned(
          left: 12,
          bottom: 16,
          child: _legend(isGerman),
        ),

        // Karten-Steuerung unten rechts
        Positioned(
          right: 12,
          bottom: 16,
          child: Column(
            children: [
              _CompassBadge(accent: PalmGridTheme.coralAccent),
              const SizedBox(height: 6),
              _MapControlButton(
                icon: Icons.palette_outlined,
                tooltip: isGerman
                    ? 'Kartenstil: ${_styleLabel(_atlasStyle, true)} (tippen zum Wechseln)'
                    : 'Map style: ${_styleLabel(_atlasStyle, false)} (tap to switch)',
                onPressed: _cycleAtlasStyle,
              ),
              const SizedBox(height: 6),
              _MapControlButton(
                icon: Icons.navigation,
                tooltip: isGerman ? 'Nächstes Ziel · GPS-Radar' : 'Next target · GPS radar',
                onPressed: _openGpsRadar,
              ),
              const SizedBox(height: 6),
              _MapControlButton(
                icon: Icons.my_location,
                tooltip: isGerman
                    ? 'Nächsten offenen Pin finden'
                    : 'Find next open pin',
                onPressed: _focusNextOpenPin,
              ),
              const SizedBox(height: 6),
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
                icon: Icons.zoom_out_map,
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

class _MapPinCountBadge extends ConsumerStatefulWidget {
  const _MapPinCountBadge();

  @override
  ConsumerState<_MapPinCountBadge> createState() => _MapPinCountBadgeState();
}

class _MapPinCountBadgeState extends ConsumerState<_MapPinCountBadge> {
  @override
  Widget build(BuildContext context) {
    final isGerman = ref.watch(appLocaleProvider).languageCode == 'de';
    final visibleCount = ref.watch(
      filteredPoisProvider.select((list) => list.length),
    );
    final totalPinCount =
        ref.watch(globalCountersProvider.select((c) => c.pinsTotal));
    final foundPinCount =
        ref.watch(globalCountersProvider.select((c) => c.pinsFound));

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 5),
      child: Text(
        isGerman
            ? '$foundPinCount/$totalPinCount gefunden · $visibleCount sichtbar'
            : '$foundPinCount/$totalPinCount found · $visibleCount visible',
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: const TextStyle(
          fontSize: 11,
          fontWeight: FontWeight.w600,
          color: PalmGridTheme.textSecondary,
        ),
      ),
    );
  }
}

class _CompassBadge extends StatelessWidget {
  const _CompassBadge({required this.accent});

  final Color accent;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 40,
      height: 40,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: PalmGridTheme.surfaceBg.withValues(alpha: 0.94),
        border: Border.all(color: PalmGridTheme.borderSubtle),
      ),
      child: Stack(
        alignment: Alignment.center,
        children: [
          Positioned(
            top: 3,
            child: Text(
              'N',
              style: TextStyle(
                color: accent,
                fontSize: 10,
                fontWeight: FontWeight.w900,
                height: 1,
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Icon(Icons.navigation, size: 18, color: accent),
          ),
        ],
      ),
    );
  }
}

/// Bottom-Sheet des GPS-Ziel-Radars (5 nächste offene Pins ab Safehouse).
class _GpsRadarSheet extends ConsumerStatefulWidget {
  const _GpsRadarSheet({
    required this.targets,
    required this.initialVehicle,
    required this.onVehicleChanged,
    required this.onSelect,
  });

  final List<PoiIndexEntry> targets;
  final String? initialVehicle;
  final ValueChanged<String?> onVehicleChanged;
  final ValueChanged<PoiIndexEntry> onSelect;

  @override
  ConsumerState<_GpsRadarSheet> createState() => _GpsRadarSheetState();
}

class _GpsRadarSheetState extends ConsumerState<_GpsRadarSheet> {
  String? _vehicle;

  @override
  void initState() {
    super.initState();
    _vehicle = widget.initialVehicle;
  }

  @override
  Widget build(BuildContext context) {
    final isGerman = ref.watch(appLocaleProvider).languageCode == 'de';
    final lang = isGerman ? 'de' : 'en';
    final cash = ref.watch(viceCashProvider);
    final safehouse = ref.watch(
      sessionProfileProvider.select((p) => p.activeSafehouse),
    );
    final details = ref.watch(poiByIdProvider);
    final owned = ownedRoadVehicles(cash.garage);
    VehicleStat? selected;
    for (final v in owned) {
      if (v.name == _vehicle) selected = v;
    }
    final theme = Theme.of(context);

    return SafeArea(
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.sizeOf(context).height * 0.82,
        ),
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 18, 20, 24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  const Icon(Icons.radar, color: Color(0xFF00F0FF)),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      isGerman ? 'GPS-Ziel-Radar' : 'GPS target radar',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.titleLarge,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 4),
              Text(
                isGerman
                    ? 'Die 5 nächsten offenen Pins ab ${safehouse.label}.'
                    : 'The 5 nearest open pins from ${safehouse.label}.',
                style: theme.textTheme.bodySmall,
              ),
              const SizedBox(height: 10),
              Wrap(
                spacing: 6,
                runSpacing: 4,
                children: [
                  ChoiceChip(
                    avatar: const Icon(Icons.speed, size: 14),
                    label: Text(
                      isGerman ? 'Schnellstes' : 'Fastest',
                      style: const TextStyle(fontSize: 12),
                    ),
                    selected: selected == null,
                    onSelected: (_) {
                      setState(() => _vehicle = null);
                      widget.onVehicleChanged(null);
                    },
                  ),
                  for (final v in owned)
                    ChoiceChip(
                      avatar: const Icon(Icons.directions_car, size: 14),
                      label: Text(
                        v.name,
                        style: const TextStyle(fontSize: 12),
                      ),
                      selected: selected?.name == v.name,
                      onSelected: (_) {
                        setState(() => _vehicle = v.name);
                        widget.onVehicleChanged(v.name);
                      },
                    ),
                ],
              ),
              if (owned.isEmpty)
                Padding(
                  padding: const EdgeInsets.only(top: 6),
                  child: Text(
                    isGerman
                        ? 'Kein Garage-Fahrzeug – Mietwagen wird verwendet.'
                        : 'No garage vehicle – using the rental car.',
                    style: theme.textTheme.bodySmall,
                  ),
                ),
              const SizedBox(height: 10),
              for (var i = 0; i < widget.targets.length; i++)
                _radarTile(
                  context,
                  i,
                  widget.targets[i],
                  details[widget.targets[i].id]?.title.resolve(lang) ??
                      widget.targets[i].id,
                  computeRoute(
                    target: Offset(widget.targets[i].x, widget.targets[i].y),
                    garage: cash.garage,
                    origin: RouteHub(safehouse.label, safehouse.point),
                    vehicle: selected,
                    tuning: cash.tuning,
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _radarTile(
    BuildContext context,
    int index,
    PoiIndexEntry poi,
    String title,
    RouteInfo route,
  ) {
    const neon = Color(0xFF00F0FF);
    return Card(
      margin: const EdgeInsets.symmetric(vertical: 4),
      child: ListTile(
        onTap: () => widget.onSelect(poi),
        leading: CircleAvatar(
          radius: 15,
          backgroundColor: neon.withValues(alpha: 0.18),
          child: Text(
            '${index + 1}',
            style: const TextStyle(
              color: neon,
              fontWeight: FontWeight.w900,
              fontSize: 13,
            ),
          ),
        ),
        title: Text(title, maxLines: 1, overflow: TextOverflow.ellipsis),
        subtitle: Text(
          '${route.distanceLabel} · ${route.timeLabel} · ${route.vehicleName}',
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
        ),
        trailing: const Icon(Icons.chevron_right),
      ),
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
        visualDensity: VisualDensity.compact,
        icon: Icon(icon, size: 20, color: PalmGridTheme.textPrimary),
        onPressed: onPressed,
      ),
    );
  }
}

class _PoiDetailBottomSheet extends ConsumerStatefulWidget {
  const _PoiDetailBottomSheet({required this.detail});

  final PoiDetail detail;

  @override
  ConsumerState<_PoiDetailBottomSheet> createState() =>
      _PoiDetailBottomSheetState();
}

class _PoiDetailBottomSheetState extends ConsumerState<_PoiDetailBottomSheet> {
  Widget _routeRadar(PoiDetail detail) {
    final garage = ref.watch(viceCashProvider).garage;
    final safehouse = ref.watch(
      sessionProfileProvider.select((p) => p.activeSafehouse),
    );
    final route = computeRoute(
      target: Offset(detail.x, detail.y),
      garage: garage,
      origin: RouteHub(safehouse.label, safehouse.point),
    );
    const neon = Color(0xFF00F0FF);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: neon.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: neon.withValues(alpha: 0.5)),
      ),
      child: Row(
        children: [
          const Icon(Icons.navigation, color: neon, size: 20),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'GPS · ${route.distanceLabel} ab ${route.hub.name}',
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
                Text(
                  '${route.timeLabel} mit ${route.vehicleName}',
                  style: Theme.of(context).textTheme.bodySmall,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final detail = widget.detail;
    final lang = ref.watch(appLocaleProvider).languageCode;
    final isGerman = lang == 'de';
    final completedIds =
        ref.watch(completedPoiIdsProvider).valueOrNull ?? <String>{};
    final isCompleted = completedIds.contains(detail.id);
    final theme = Theme.of(context);

    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 14, 20, 22),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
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
              children: [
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
                if (detail.isMissable &&
                    detail.category != PoiCategory.missable)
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
              detail.title.resolve(lang),
              style: theme.textTheme.titleLarge,
            ),
            const SizedBox(height: 8),
            _routeRadar(detail),
            if (detail.description.isNotEmpty) ...[
              const SizedBox(height: 8),
              Text(
                detail.description.resolve(lang),
                style: theme.textTheme.bodyMedium,
              ),
            ],
            if (detail.hint.isNotEmpty) ...[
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
                  children: [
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
            if (detail.reward.isNotEmpty) ...[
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
            const SizedBox(height: 20),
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
                    ? (isGerman ? 'Als offen markieren' : 'Mark as incomplete')
                    : (isGerman ? 'Als gefunden abhaken' : 'Mark as found'),
              ),
              onPressed: () async {
                HapticFeedback.mediumImpact();
                await ref.read(userProgressDbProvider).setPoiCompleted(
                      poiId: detail.id,
                      isCompleted: !isCompleted,
                    );
                await ref
                    .read(sessionProfileProvider.notifier)
                    .setRecentPin(detail.id, !isCompleted);
              },
            ),
          ],
        ),
      ),
    );
  }
}

class _MapFilterBottomSheet extends ConsumerStatefulWidget {
  const _MapFilterBottomSheet();

  @override
  ConsumerState<_MapFilterBottomSheet> createState() =>
      _MapFilterBottomSheetState();
}

class _MapFilterBottomSheetState extends ConsumerState<_MapFilterBottomSheet> {
  @override
  Widget build(BuildContext context) {
    final lang = ref.watch(appLocaleProvider).languageCode;
    final isGerman = lang == 'de';
    final filter = ref.watch(mapFilterProvider);
    final theme = Theme.of(context);

    return SafeArea(
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.sizeOf(context).height * 0.72,
        ),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 14, 20, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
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
                children: [
                  Text(
                    isGerman ? 'Karten-Kategorien' : 'Map Categories',
                    style: theme.textTheme.titleLarge,
                  ),
                  Row(
                    children: [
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
                    children: PoiCategory.values.map((category) {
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
