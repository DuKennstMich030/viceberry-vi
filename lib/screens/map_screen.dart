import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../app.dart';
import '../config/app_config.dart';
import '../models/custom_map_pin.dart';
import '../models/poi_model.dart';
import '../providers/custom_map_pins_provider.dart';
import '../providers/database_providers.dart';
import '../providers/exchange_provider.dart';
import '../providers/global_counters_provider.dart';
import '../providers/map_filter_provider.dart';
import '../providers/route_stops_provider.dart';
import '../providers/session_profile_provider.dart';
import '../providers/story_shield_provider.dart';
import '../providers/vice_cash_provider.dart';
import '../services/syndicate_engine.dart';
import '../utils/route_radar.dart';
import '../utils/vehicle_stats.dart';
import '../widgets/map/atlas_pin_layer.dart';
import '../widgets/map/atlas_geometry_cache.dart' show AtlasGeometryCache;
import '../widgets/map/atlas_projection.dart';
import '../widgets/map/district_dossier.dart';
import '../widgets/map/leonida_atlas_painter.dart';
import '../widgets/map/leonida_geometry.dart';
import '../widgets/map/tactical_map_painters.dart';

/// Deterministische Offline-Spielkarte: `InteractiveViewer` +
/// `TransformationController` (Matrix4) auf einem festen 1200 x 1200-Weltraum
/// (Kartenraum 0..1000 x 1,2). Basiskarte, GPS-Route und alle Pins werden
/// über dieselbe Matrix ([AtlasProjection]) gezeichnet, sodass „Zentrieren"
/// und „Nächstes Ziel" die Insel nie aus dem Sichtfeld schieben.
class MapScreen extends ConsumerStatefulWidget {
  const MapScreen({super.key});

  @override
  ConsumerState<MapScreen> createState() => _MapScreenState();
}

class _MapRouteSummary {
  const _MapRouteSummary({
    required this.stopCount,
    required this.distanceKm,
    required this.minutes,
    required this.vehicleName,
  });

  final int stopCount;
  final double distanceKm;
  final double minutes;
  final String vehicleName;

  String get distanceLabel =>
      '${distanceKm.toStringAsFixed(1).replaceAll('.', ',')} km';

  String get timeLabel {
    if (stopCount == 0) return '—';
    final total = minutes.round().clamp(1, 1000000).toInt();
    if (total < 60) return '$total Min.';
    return '${total ~/ 60} Std. ${(total % 60).toString().padLeft(2, '0')} Min.';
  }
}

class _MapScreenState extends ConsumerState<MapScreen>
    with TickerProviderStateMixin {
  static const String _atlasAssetPath = 'assets/sprites/pin_atlas_512.png';
  static const double _maxScale = 6.0;

  final TransformationController _transform = TransformationController();
  final PinLayerController _pinController = PinLayerController();
  final TextEditingController _searchController = TextEditingController();
  late final AnimationController _selectionPulseController;
  late final AnimationController _cameraController;
  late final AnimationController _radarPingController;
  Matrix4? _cameraFrom;
  Matrix4? _cameraTo;

  ui.Image? _spriteAtlas;
  Size? _viewport;
  bool _mapReady = false;
  bool _legendOpen = false;
  AtlasStyle _atlasStyle = AtlasStyle.cobaltTacticalAtlas;
  String? _radarVehicle;
  Offset? _routeTarget;
  bool _showDistrictHeat = false;
  bool _clampingTransform = false;
  List<PoiIndexEntry> _pingTargets = const [];
  Offset _pingOrigin = const Offset(500, 500);

  @override
  void initState() {
    super.initState();
    try {
      _atlasStyle = _restoreAtlasStyle();
    } catch (_) {
      _atlasStyle = AtlasStyle.cobaltTacticalAtlas;
    }
    _selectionPulseController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2500),
    )
      ..addListener(() {
        if (!mounted) return;
        _pinController.setSelectionPulse(
          math.sin(_selectionPulseController.value * math.pi * 4).abs(),
        );
      })
      ..addStatusListener((status) {
        if (!mounted) return;
        if (status == AnimationStatus.completed) {
          _pinController.setSelectionPulse(0);
        }
      });
    _radarPingController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2500),
    );
    _transform.addListener(_clampTransform);
    _cameraController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 420),
    )
      ..addListener(() {
        if (!mounted) return;
        final from = _cameraFrom;
        final to = _cameraTo;
        final viewport = _viewport;
        if (from == null || to == null || viewport == null) return;
        _transform.value = AtlasProjection.clampMatrix(viewport, AtlasProjection.lerp(
          from,
          to,
          Curves.easeInOutCubic.transform(_cameraController.value),
        ));
      })
      ..addStatusListener((status) {
        if (!mounted) return;
        final to = _cameraTo;
        if (status == AnimationStatus.completed && to != null) {
          _transform.value = to;
        }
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
    final shield = ref.read(storyShieldProvider);
    final pois = selectedPoi == null ||
            !shield.isVisible(
              storyChapter: selectedPoi.storyChapter,
              spoilerTier: selectedPoi.spoilerTier,
            ) ||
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
    _radarPingController.dispose();
    _pinController.dispose();
    _cameraController.dispose();
    _transform.removeListener(_clampTransform);
    _transform.dispose();
    _spriteAtlas?.dispose();
    super.dispose();
  }

  static const String _atlasStyleKey = 'map_atlas_style';

  AtlasStyle _restoreAtlasStyle() {
    final stored = ref.read(sharedPreferencesProvider).getString(_atlasStyleKey);
    for (final style in AtlasStyle.values) {
      if (style.name == stored) return style;
    }
    return AtlasStyle.cobaltTacticalAtlas;
  }

  static String _styleLabel(AtlasStyle style) => switch (style) {
        AtlasStyle.gtaClassic => 'Klassisch',
        AtlasStyle.neonBlueprint => 'Neon-Blaupause',
        AtlasStyle.nightSatellite => 'Nacht-Satellit',
        AtlasStyle.cobaltTacticalAtlas => 'Taktik-Blaupause',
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
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          duration: const Duration(milliseconds: 1200),
          content: Text('Kartenstil: ${_styleLabel(next)}'),
        ),
      );
  }

  Size? get _usableViewport {
    final v = _viewport;
    if (!_mapReady || v == null) return null;
    return v;
  }

  AtlasProjection get _projection => AtlasProjection(_transform.value);

  void _clampTransform() {
    final viewport = _viewport;
    if (!mounted || viewport == null || _clampingTransform) return;
    final current = _transform.value;
    final clamped = AtlasProjection.clampMatrix(
      viewport,
      current,
      maxScale: _maxScale,
    );
    if (current.storage[0] == clamped.storage[0] &&
        current.storage[12] == clamped.storage[12] &&
        current.storage[13] == clamped.storage[13]) return;
    _clampingTransform = true;
    _transform.value = clamped;
    _clampingTransform = false;
  }

  double _clampScale(double scale, Size viewport) {
    final fit = AtlasProjection.fitScale(viewport);
    if (!scale.isFinite) return fit.clamp(0.0, _maxScale).toDouble();
    return scale.clamp(math.min(fit * 0.5, _maxScale), _maxScale).toDouble();
  }

  static bool _isFiniteMatrix(Matrix4 m) =>
      m.storage.every((value) => value.isFinite);

  /// Einziger Einstieg für Kamerafahrten: validiert Ziel und Skalierung und
  /// fällt bei ungültigen Werten auf die exakte Gesamtansicht zurück.
  void _moveCamera(Matrix4 target, {bool animate = true}) {
    final viewport = _usableViewport;
    if (!mounted || viewport == null) return;
    var safe = target;
    if (!_isFiniteMatrix(safe)) {
      safe = AtlasProjection.fitMatrix(viewport, maxScale: _maxScale);
    }
    safe = AtlasProjection.clampMatrix(
      viewport,
      safe,
      maxScale: _maxScale,
    );
    _cameraController.stop();
    if (!animate) {
      _transform.value = safe;
      return;
    }
    _cameraFrom = Matrix4.copy(_transform.value);
    _cameraTo = safe;
    _cameraController.forward(from: 0);
  }

  /// Zentriert den Kartenpunkt [mapPoint] (0..1000); ohne [scale] bleibt der
  /// Zoom erhalten, mindestens aber [minScaleMultiple] x Fit-Skalierung.
  void _focusMapPoint(
    Offset mapPoint, {
    double? scale,
    double minScaleMultiple = 3.0,
  }) {
    final viewport = _usableViewport;
    if (viewport == null) return;
    final fit = AtlasProjection.fitScale(viewport);
    final target = _clampScale(
      scale ?? math.max(_projection.scale, fit * minScaleMultiple),
      viewport,
    );
    final point = Offset(
      mapPoint.dx.isFinite ? mapPoint.dx.clamp(0.0, 1000.0).toDouble() : 500,
      mapPoint.dy.isFinite ? mapPoint.dy.clamp(0.0, 1000.0).toDouble() : 500,
    );
    _moveCamera(AtlasProjection.focusMatrix(viewport, point, target));
  }

  /// 1-Tap „Zentrieren / Fit": setzt die Matrix exakt auf die ganze Insel.
  void _fitWholeIsland({bool animate = false}) {
    final viewport = _usableViewport;
    if (viewport == null) return;
    _moveCamera(
      AtlasProjection.fitMatrix(viewport, maxScale: _maxScale),
      animate: animate,
    );
  }

  /// Erstes Layout setzt die Matrix sofort (noch ohne Listener), spätere
  /// Größenänderungen (Drehen, Fenstergröße) passen die Insel neu ein.
  void _syncViewport(Size viewport) {
    if (!viewport.width.isFinite ||
        !viewport.height.isFinite ||
        viewport.isEmpty ||
        _viewport == viewport) {
      return;
    }
    final first = _viewport == null;
    _viewport = viewport;
    if (first) {
      _transform.value =
          AtlasProjection.fitMatrix(viewport, maxScale: _maxScale);
      _mapReady = true;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        final pendingFocus = ref.read(mapFocusRequestProvider);
        if (pendingFocus != null && pendingFocus.isNotEmpty) {
          _focusOnPoiId(pendingFocus);
          ref.read(mapFocusRequestProvider.notifier).clear();
        }
      });
    } else {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        _cameraController.stop();
        _transform.value =
            AtlasProjection.fitMatrix(viewport, maxScale: _maxScale);
      });
    }
  }

  void _setRoute(PoiIndexEntry? poi) {
    if (!mounted) return;
    setState(() => _routeTarget = poi == null ? null : Offset(poi.x, poi.y));
  }

  void _selectPoi(String? poiId) {
    _pinController.setSelectedPoi(poiId);
    _selectionPulseController.stop();
    if (poiId == null) {
      _pinController.setSelectionPulse(0);
      return;
    }
    _selectionPulseController.forward(from: 0);
  }

  _MapRouteSummary _summarizeRoute({
    required List<Offset> stops,
    required Safehouse safehouse,
    required Set<String> garage,
    required Map<String, VehicleTuning> tuning,
  }) {
    final vehicles = ownedRoadVehicles(garage, ref.read(vehiclesCatalogProvider));
    VehicleStat? vehicle;
    for (final candidate in vehicles) {
      if (candidate.name == _radarVehicle) {
        vehicle = candidate;
        break;
      }
    }
    vehicle ??= vehicles.isEmpty ? null : vehicles.first;
    final chosenVehicle = vehicle ?? kRentalCar;
    final tunedVehicle = chosenVehicle.tuned(
      tuning[chosenVehicle.name] ?? VehicleTuning.stock,
    );
    final distance = SyndicateEngine.routeDistanceKm([
      RoutePoint(safehouse.point.dx, safehouse.point.dy),
      for (final stop in stops) RoutePoint(stop.dx, stop.dy),
    ]);
    return _MapRouteSummary(
      stopCount: stops.length,
      distanceKm: distance,
      minutes: SyndicateEngine.travelMinutes(distance, tunedVehicle.topSpeedKmh * 0.45),
      vehicleName: tunedVehicle.name,
    );
  }

  void _openRoutePlanner() {
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: PalmGridTheme.surfaceBg,
      isScrollControlled: true,
      useSafeArea: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(18)),
      ),
      builder: (_) => _RoutePlannerBottomSheet(
        activeVehicleName: _radarVehicle,
      ),
    );
  }

  void _handleMapTap(Offset screen) {
    if (!_mapReady) return;
    final projection = _projection;

    final customPin = _hitTestCustomPin(projection, screen);
    if (customPin != null) {
      HapticFeedback.selectionClick();
      _showCustomPinDetailSheet(customPin);
      return;
    }

    final hit = AtlasPinLayer.hitTestPoi(
      projection: projection,
      tapScreenOffset: screen,
      visiblePois: _pinController.visiblePois,
      hitRadiusPx: 44.0,
    );

    if (hit == null) {
      _setRoute(null);
      _selectPoi(null);
      _syncPinLayer(
        visiblePois: ref.read(filteredPoisProvider),
        completedBitset: ref.read(completedPoiBitsetProvider),
      );
      return;
    }

    HapticFeedback.selectionClick();
    _selectPoi(hit.id);
    _setRoute(hit);
    _showPoiDetailSheet(hit.id);
  }

  CustomMapPin? _hitTestCustomPin(AtlasProjection projection, Offset screen) {
    final mapTap = projection.unproject(screen + const Offset(0, 14));
    if (mapTap == null) return null;
    final radius = projection.mapRadiusForScreenRadius(44);
    final radiusSq = radius * radius;
    CustomMapPin? best;
    var bestDistSq = radiusSq;
    for (final pin in ref.read(customMapPinsProvider)) {
      final dx = pin.x - mapTap.dx;
      final dy = pin.y - mapTap.dy;
      final distSq = dx * dx + dy * dy;
      if (distSq <= bestDistSq) {
        bestDistSq = distSq;
        best = pin;
      }
    }
    return best;
  }

  void _handleMapLongPress(Offset screen) {
    if (!_mapReady) return;
    final point = _projection.unproject(screen);
    if (point == null ||
        point.dx < 0 ||
        point.dy < 0 ||
        point.dx > AtlasProjection.mapExtent ||
        point.dy > AtlasProjection.mapExtent) {
      return;
    }
    unawaited(_promptCustomMapPin(point));
  }

  void _focusOnPoiId(String poiId) {
    final detail = ref.read(poiByIdProvider)[poiId];
    if (detail == null) return;

    _focusMapPoint(Offset(detail.x, detail.y), minScaleMultiple: 3.5);
    _selectPoi(detail.id);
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
        _selectPoi(null);
        _syncPinLayer(
          visiblePois: ref.read(filteredPoisProvider),
          completedBitset: ref.read(completedPoiBitsetProvider),
        );
      }
    });
  }

  Future<void> _promptCustomMapPin(Offset point) async {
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
          x: point.dx,
          y: point.dy,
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

  void _zoomBy(double factor) {
    final viewport = _usableViewport;
    if (viewport == null) return;
    final center = _projection.unproject(
      Offset(viewport.width / 2, viewport.height / 2),
    );
    if (center == null) {
      _fitWholeIsland();
      return;
    }
    _focusMapPoint(center, scale: _projection.scale * factor);
  }

  void _goToDistrict(LeonidaDistrict district) {
    final viewport = _usableViewport;
    if (viewport == null) return;
    HapticFeedback.selectionClick();
    _focusMapPoint(
      district.center,
      scale: AtlasProjection.fitScale(viewport) * math.pow(2, district.zoomBoost),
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
      (const Color(0xFFE0B77A), isGerman ? 'Autobahn' : 'Highway'),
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
    _fitWholeIsland();
  }

  /// Offene, sichtbare Pins nach Luftlinie ab dem aktiven Safehouse (max. [limit]).
  List<PoiIndexEntry> _nearestOpenPins(int limit, {Offset? from}) {
    final shield = ref.read(storyShieldProvider);
    final bitset = ref.read(completedPoiBitsetProvider);
    final found = ref.read(foundPoiIdsProvider);
    final origin =
        from ?? ref.read(sessionProfileProvider).activeSafehouse.point;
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
    _focusMapPoint(Offset(poi.x, poi.y), minScaleMultiple: 3.5);
    _selectPoi(poi.id);
    _setRoute(poi);
    _syncPinLayer(
      visiblePois: ref.read(filteredPoisProvider),
      completedBitset: ref.read(completedPoiBitsetProvider),
    );
  }

  void _startRadarPing() {
    final origin = ref.read(sessionProfileProvider).activeSafehouse.point;
    final targets = _nearestOpenPins(3, from: origin);
    setState(() {
      _pingOrigin = origin;
      _pingTargets = targets;
    });
    _radarPingController.stop();
    if (targets.isNotEmpty) _radarPingController.forward(from: 0);
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(
        content: Text(targets.isEmpty
            ? 'Keine offenen Ziele für den Radar-Ping.'
            : '${targets.length} offene ${targets.length == 1 ? 'Ziel gefunden' : 'Ziele gefunden'}.'),
      ));
  }

  String _pingDistance(PoiIndexEntry poi) {
    final km = (Offset(poi.x, poi.y) - _pingOrigin).distance * kKmPerMapUnit;
    return km < 1
        ? '${(km * 1000).round()} m'
        : '${km.toStringAsFixed(1).replaceAll('.', ',')} km';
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

  /// 1-Tap „Nächstes Ziel": sanfte Zentrierung auf den nächstgelegenen offenen
  /// Pin (ab Bildschirmmitte); die Route startet im aktiven Safehouse.
  void _focusNextOpenPin() {
    final viewport = _usableViewport;
    if (viewport == null) return;
    final viewCenter = _projection.unproject(
          Offset(viewport.width / 2, viewport.height / 2),
        ) ??
        const Offset(500, 500);
    final candidates = _nearestOpenPins(1, from: viewCenter);
    if (candidates.isEmpty) {
      final isGerman = ref.read(appLocaleProvider).languageCode == 'de';
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            isGerman ? 'Keine offenen Ziele mehr.' : 'No open targets left.',
          ),
        ),
      );
      return;
    }

    final nextPin = candidates.first;
    HapticFeedback.lightImpact();
    _focusMapPoint(Offset(nextPin.x, nextPin.y), minScaleMultiple: 3.5);
    _selectPoi(nextPin.id);
    _setRoute(nextPin);
    _syncPinLayer(
      visiblePois: ref.read(filteredPoisProvider),
      completedBitset: ref.read(completedPoiBitsetProvider),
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
      case 'hideDone':
        await notifier.toggleHideCompleted();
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
    return Container(
      padding: padding,
      decoration: BoxDecoration(
        color: const Color(0xF00B0F19),
        borderRadius: BorderRadius.circular(radius),
        border: Border.all(
          color: Colors.white.withValues(alpha: 0.22),
          width: 1.5,
        ),
      ),
      child: child,
    );
  }

  Widget _safehouseMenu(Safehouse active, bool isGerman) {
    return PopupMenuButton<Safehouse>(
      tooltip: isGerman ? 'Unterschlupf wählen' : 'Choose safehouse',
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
            Flexible(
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

  Widget _multiStopRouteStatus(_MapRouteSummary route) {
    const neon = Color(0xFF00F0FF);
    return Row(
      children: [
        const Icon(Icons.alt_route_rounded, size: 14, color: neon),
        const SizedBox(width: 6),
        Expanded(
          child: Text(
            '${route.stopCount} Stopps · ${route.distanceLabel}\n'
            'Fahrzeit ${route.timeLabel} · ${route.vehicleName}',
            maxLines: 2,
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

  Widget _buildAtlas({
    required List<CustomMapPin> customPins,
    required bool includeNorthFog,
    required RouteInfo? route,
    required List<Offset> routeStops,
    required Offset routeOrigin,
    required List<DistrictProgress> districts,
    required List<PoiIndexEntry> pingTargets,
    required List<Offset> underwaterPoints,
  }) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final viewport = Size(constraints.maxWidth, constraints.maxHeight);
        _syncViewport(viewport);
        final fit = AtlasProjection.fitScale(
          viewport.isEmpty ? const Size(400, 400) : viewport,
        );
        return ColoredBox(
          color: AtlasPalette.of(_atlasStyle).water,
          child: ClipRect(
            child: Stack(
              fit: StackFit.expand,
              children: [
                RepaintBoundary(
                  child: CustomPaint(
                    size: viewport,
                    painter: LeonidaAtlasPainter(
                      transform: _transform,
                      geometry: AtlasGeometryCache.forStyle(
                        _atlasStyle,
                        underwaterPoints: underwaterPoints,
                      ),
                      includeNorthFog: includeNorthFog,
                      style: _atlasStyle,
                      routeFrom: routeStops.isNotEmpty
                          ? null
                          : route?.hub.point,
                      routeTo: routeStops.isEmpty ? route?.target : null,
                    ),
                  ),
                ),
                if (_showDistrictHeat)
                  IgnorePointer(
                    child: RepaintBoundary(
                      child: CustomPaint(
                        painter: DistrictHeatPainter(_transform, districts),
                        size: viewport,
                      ),
                    ),
                  ),
                AtlasPinLayer(
                  controller: _pinController,
                  transform: _transform,
                  viewportSize: viewport,
                  spriteAtlas: _spriteAtlas,
                  pinSize: 28.0,
                ),
                if (routeStops.isNotEmpty)
                  IgnorePointer(
                    child: RepaintBoundary(
                      child: CustomPaint(
                        painter: TacticalRoutePainter(_transform, routeOrigin, routeStops),
                        size: viewport,
                      ),
                    ),
                  ),
                IgnorePointer(
                  child: RepaintBoundary(
                    child: CustomPaint(
                      painter: RadarPingPainter(
                        _transform,
                        _radarPingController,
                        [for (final poi in pingTargets) Offset(poi.x, poi.y)],
                      ),
                      size: viewport,
                    ),
                  ),
                ),
                IgnorePointer(
                  child: AnimatedBuilder(
                    animation: _transform,
                    builder: (context, _) {
                      final projection = _projection;
                      return Stack(
                        clipBehavior: Clip.hardEdge,
                        children: [
                          for (final pin in customPins)
                            Positioned(
                              left: projection.project(pin.x, pin.y).dx - 21,
                              top: projection.project(pin.x, pin.y).dy - 40,
                              width: 42,
                              height: 46,
                              child: const Icon(
                                Icons.push_pin,
                                color: PalmGridTheme.coralAccent,
                                size: 31,
                                shadows: [
                                  Shadow(color: Colors.black87, blurRadius: 5),
                                ],
                              ),
                            ),
                        ],
                      );
                    },
                  ),
                ),
                GestureDetector(
                  onTapUp: (details) => _handleMapTap(details.localPosition),
                  onLongPressStart: (details) =>
                      _handleMapLongPress(details.localPosition),
                  child: InteractiveViewer(
                    transformationController: _transform,
                    constrained: false,
                    boundaryMargin: const EdgeInsets.all(
                      AtlasProjection.worldSize * _maxScale,
                    ),
                    minScale: math.min(fit * 0.5, _maxScale).toDouble(),
                    maxScale: _maxScale,
                    clipBehavior: Clip.hardEdge,
                    onInteractionStart: (_) => _cameraController.stop(),
                    child: const SizedBox(
                      width: AtlasProjection.worldSize,
                      height: AtlasProjection.worldSize,
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final isGerman = ref.watch(appLocaleProvider).languageCode == 'de';
    final customPins = ref.watch(customMapPinsProvider);
    final shield = ref.watch(storyShieldProvider);
    final maxStoryChapter = shield.maxStoryChapter;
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
    final routeStopIds = ref.watch(routeStopsProvider);
    final poiDetails = ref.watch(poiByIdProvider);
    final allPois = ref.watch(poiIndexProvider);
    final underwaterPoints = <Offset>[
      for (final poi in allPois)
        if (poi.category == PoiCategory.underwater) Offset(poi.x, poi.y),
    ];
    final foundPois = ref.watch(foundPoiIdsProvider);
    final pingTargets = _pingTargets.where((poi) =>
        !foundPois.contains(poi.id) &&
        shield.isVisible(storyChapter: poi.storyChapter, spoilerTier: poi.spoilerTier))
        .toList(growable: false);
    final districts = <DistrictProgress>[];
    if (_showDistrictHeat) {
      for (final district in LeonidaGeometry.districts) {
        var total = 0;
        var completed = 0;
        for (final poi in allPois) {
          if (poi.regionId != district.id) continue;
          total++;
          if (foundPois.contains(poi.id)) completed++;
        }
        districts.add(DistrictProgress(district, completed, total));
      }
    }
    final routeStops = <Offset>[];
    for (final id in routeStopIds) {
      final detail = poiDetails[id];
      if (detail != null) routeStops.add(Offset(detail.x, detail.y));
    }
    final routeSummary = _summarizeRoute(
      stops: routeStops,
      safehouse: safehouse,
      garage: garage,
      tuning: tuning,
    );
    final routeTarget = _routeTarget;
    VehicleStat? radarVehicle;
    final vehicleCatalog = ref.watch(vehiclesCatalogProvider);
    for (final v in ownedRoadVehicles(garage, vehicleCatalog)) {
      if (v.name == _radarVehicle) radarVehicle = v;
    }
    final route = routeTarget == null
        ? null
        : computeRoute(
            target: routeTarget,
            garage: garage,
            vehicleCatalog: vehicleCatalog,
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

    return Stack(
      children: [
        Positioned.fill(
          child: _buildAtlas(
            customPins: customPins,
            includeNorthFog: maxStoryChapter < 3,
            route: route,
            routeStops: routeStops,
            routeOrigin: safehouse.point,
            districts: districts,
            pingTargets: pingTargets,
            underwaterPoints: underwaterPoints,
          ),
        ),

        // Oberes HUD mit opaker, GPU-schonender Fläche.
        Positioned(
          top: MediaQuery.paddingOf(context).top + kToolbarHeight + 4,
          left: MediaQuery.paddingOf(context).left + 12,
          right: MediaQuery.paddingOf(context).right + 12,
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
                        Flexible(child: _safehouseMenu(safehouse, isGerman)),
                      ],
                    ),
                    if (routeStopIds.isNotEmpty) ...[
                      const SizedBox(height: 4),
                      Row(children: [
                        Expanded(child: _multiStopRouteStatus(routeSummary)),
                        TextButton(
                          onPressed: () => ref.read(routeStopsProvider.notifier).clearStops(),
                          child: const Text('Route leeren'),
                        ),
                      ]),
                    ] else if (route != null) ...[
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
                      height: 48,
                      child: ListView(
                        scrollDirection: Axis.horizontal,
                        children: [
                          _quickFilterChip(
                            label: 'Alle',
                            filterKey: 'all',
                            selected: mapFilters.activeCategoryMask ==
                                    PoiCategory.allMask &&
                                !mapFilters.hideCompleted,
                          ),
                          _quickFilterChip(
                            label: 'Safes',
                            filterKey: 'safe',
                            selected: mapFilters.activeCategoryMask ==
                                PoiCategory.safe.bitMask,
                          ),
                          _quickFilterChip(
                            label: 'Verpassbar',
                            filterKey: 'missable',
                            selected: mapFilters.activeCategoryMask ==
                                PoiCategory.missable.bitMask,
                          ),
                          _quickFilterChip(
                            label: 'Sammelobjekte',
                            filterKey: 'collectibles',
                            selected: mapFilters.activeCategoryMask ==
                                collectiblesMask,
                          ),
                          _quickFilterChip(
                            label: 'Abgehakte ausblenden',
                            filterKey: 'hideDone',
                            selected: mapFilters.hideCompleted,
                          ),
                          FilterChip(
                            label: const Text('Bezirks-Status'),
                            selected: _showDistrictHeat,
                            onSelected: (value) => setState(() => _showDistrictHeat = value),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(width: 6),
                  IconButton(
                    constraints: const BoxConstraints.tightFor(
                      width: 40,
                      height: 40,
                    ),
                    tooltip: 'Bezirksfortschritt und Legende',
                    visualDensity: VisualDensity.compact,
                    onPressed: () => _showDistrictProgress(isGerman),
                    icon: const Icon(Icons.info_outline, size: 20),
                  ),
                ],
              ),
              const SizedBox(height: 4),
              _districtBar(),
              if (pingTargets.isNotEmpty)
                SizedBox(
                  height: 40,
                  child: ListView(
                    scrollDirection: Axis.horizontal,
                    children: [
                      for (final poi in pingTargets)
                        Padding(
                          padding: const EdgeInsets.only(right: 6),
                          child: ActionChip(
                            label: ConstrainedBox(
                              constraints: const BoxConstraints(maxWidth: 220),
                              child: Text(
                                '${poiDetails[poi.id]?.title.resolve('de') ?? poi.id} · ${_pingDistance(poi)}',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                            onPressed: () => _focusPoiFromRadar(poi),
                          ),
                        ),
                    ],
                  ),
                ),
            ],
          ),
        ),

        Positioned(
          left: MediaQuery.paddingOf(context).left + 12,
          bottom: MediaQuery.paddingOf(context).bottom + 16,
          child: _legend(isGerman),
        ),

        // Karten-Steuerung unten rechts
        Positioned(
          right: MediaQuery.paddingOf(context).right + 12,
          bottom: MediaQuery.paddingOf(context).bottom + 16,
          child: ConstrainedBox(
            constraints: BoxConstraints(
              maxHeight: math.max(80.0, MediaQuery.sizeOf(context).height -
                  MediaQuery.paddingOf(context).top -
                  MediaQuery.paddingOf(context).bottom - 360),
            ),
            child: SingleChildScrollView(child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              _CompassBadge(accent: PalmGridTheme.coralAccent),
              const SizedBox(height: 6),
              _MapControlButton(
                icon: Icons.palette_outlined,
                tooltip:
                    'Kartenstil: ${_styleLabel(_atlasStyle)} (tippen zum Wechseln)',
                onPressed: _cycleAtlasStyle,
              ),
              const SizedBox(height: 6),
              _MapControlButton(
                icon: Icons.radar,
                tooltip: 'Radar-Ping: Nächste 3 Ziele',
                onPressed: _startRadarPing,
              ),
              const SizedBox(height: 6),
              _MapControlButton(
                icon: Icons.navigation,
                tooltip: isGerman ? 'GPS-Radar (5 nächste Ziele)' : 'GPS radar (5 nearest targets)',
                onPressed: _openGpsRadar,
              ),
              const SizedBox(height: 6),
              _MapControlButton(
                icon: Icons.alt_route_rounded,
                tooltip: 'Mehrstopp-Route planen',
                onPressed: _openRoutePlanner,
              ),
              const SizedBox(height: 6),
              _MapControlButton(
                icon: Icons.my_location,
                tooltip: isGerman ? 'Nächstes Ziel' : 'Next target',
                onPressed: _focusNextOpenPin,
              ),
              const SizedBox(height: 6),
              _MapControlButton(
                icon: Icons.add,
                tooltip: isGerman ? 'Hineinzoomen' : 'Zoom in',
                onPressed: () => _zoomBy(1.6),
              ),
              const SizedBox(height: 6),
              _MapControlButton(
                icon: Icons.remove,
                tooltip: isGerman ? 'Herauszoomen' : 'Zoom out',
                onPressed: () => _zoomBy(1 / 1.6),
              ),
              const SizedBox(height: 6),
              _MapControlButton(
                icon: Icons.center_focus_strong,
                tooltip: isGerman ? 'Zentrieren / Fit' : 'Center / Fit',
                onPressed: _resetCamera,
              ),
            ])),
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
    final vehicleCatalog = ref.watch(vehiclesCatalogProvider);
    final owned = ownedRoadVehicles(cash.garage, vehicleCatalog);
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
                    vehicleCatalog: vehicleCatalog,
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

class _RoutePlannerBottomSheet extends ConsumerStatefulWidget {
  const _RoutePlannerBottomSheet({required this.activeVehicleName});

  final String? activeVehicleName;

  @override
  ConsumerState<_RoutePlannerBottomSheet> createState() =>
      _RoutePlannerBottomSheetState();
}

class _RoutePlannerBottomSheetState
    extends ConsumerState<_RoutePlannerBottomSheet> {
  String? _selectedPoiId;

  String _durationLabel(double minutes) {
    if (minutes <= 0) return '0 Min.';
    final total = minutes.round().clamp(1, 1000000).toInt();
    if (total < 60) return '$total Min.';
    return '${total ~/ 60} Std. ${(total % 60).toString().padLeft(2, '0')} Min.';
  }

  @override
  Widget build(BuildContext context) {
    final stopIds = ref.watch(routeStopsProvider);
    final pois = ref.watch(poiIndexProvider);
    final details = ref.watch(poiByIdProvider);
    final found = ref.watch(foundPoiIdsProvider);
    final shield = ref.watch(storyShieldProvider);
    final safehouse = ref.watch(
      sessionProfileProvider.select((profile) => profile.activeSafehouse),
    );
    final cash = ref.watch(viceCashProvider);
    final vehicles =
        ownedRoadVehicles(cash.garage, ref.watch(vehiclesCatalogProvider));
    VehicleStat? activeVehicle;
    for (final vehicle in vehicles) {
      if (vehicle.name == widget.activeVehicleName) {
        activeVehicle = vehicle;
        break;
      }
    }
    activeVehicle ??= vehicles.isEmpty ? null : vehicles.first;
    final chosenVehicle = activeVehicle ?? kRentalCar;
    final vehicle = chosenVehicle.tuned(
      cash.tuningFor(chosenVehicle.name),
    );
    final points = <Offset>[];
    final stopDetails = <PoiDetail>[];
    for (final id in stopIds) {
      final detail = details[id];
      if (detail == null) continue;
      stopDetails.add(detail);
      points.add(Offset(detail.x, detail.y));
    }
    final distanceKm = SyndicateEngine.routeDistanceKm([
      RoutePoint(safehouse.point.dx, safehouse.point.dy),
      for (final point in points) RoutePoint(point.dx, point.dy),
    ]);
    final minutes =
        SyndicateEngine.travelMinutes(distanceKm, vehicle.topSpeedKmh * 0.45);
    final available = <PoiIndexEntry>[
      for (final poi in pois)
        if (!found.contains(poi.id) &&
            !stopIds.contains(poi.id) &&
            shield.isVisible(
              storyChapter: poi.storyChapter,
              spoilerTier: poi.spoilerTier,
            ))
          poi,
    ];
    final selectedId = available.any((poi) => poi.id == _selectedPoiId)
        ? _selectedPoiId
        : null;
    final poiIdToAdd = selectedId;

    return ConstrainedBox(
      constraints: BoxConstraints(
        maxHeight: MediaQuery.sizeOf(context).height * 0.78,
      ),
      child: ListView(
        padding: const EdgeInsets.fromLTRB(18, 14, 18, 24),
        children: [
          Text(
            'MEHRSTOPP-ROUTE',
            style: Theme.of(context).textTheme.titleLarge?.copyWith(
                  color: PalmGridTheme.oceanAccent,
                  fontWeight: FontWeight.w900,
                ),
          ),
          const SizedBox(height: 4),
          Text(
            'Bis zu ${RouteStopsNotifier.maxStops} offene Ziele ab ${safehouse.label}.',
            style: Theme.of(context).textTheme.bodySmall,
          ),
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: PalmGridTheme.surfaceElevated,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(
                color: PalmGridTheme.oceanAccent.withValues(alpha: 0.5),
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  stopDetails.isEmpty
                      ? 'Noch keine Stopps · 0 km'
                      : '${stopDetails.length} Stopps · '
                          '${distanceKm.toStringAsFixed(1).replaceAll('.', ',')} km '
                          '· ${_durationLabel(minutes)}',
                  style: const TextStyle(fontWeight: FontWeight.w800),
                ),
                const SizedBox(height: 3),
                Text(
                  'Fahrzeug: ${vehicle.name} · ${vehicle.topSpeedKmh} km/h',
                  style: Theme.of(context).textTheme.bodySmall,
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          if (stopDetails.isEmpty)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 14),
              child: Text('Füge ein offenes Ziel hinzu, um die Route zu starten.'),
            )
          else
            for (var index = 0; index < stopDetails.length; index++)
              Card(
                child: ListTile(
                  dense: true,
                  leading: CircleAvatar(
                    radius: 14,
                    child: Text('${index + 1}'),
                  ),
                  title: Text(
                    stopDetails[index].title.resolve('de'),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  subtitle: Text(
                    stopDetails[index].category.label.resolve('de'),
                  ),
                  trailing: IconButton(
                    tooltip: 'Stopp entfernen',
                    icon: const Icon(Icons.close),
                    onPressed: () => ref
                        .read(routeStopsProvider.notifier)
                        .removeStop(stopDetails[index].id),
                  ),
                ),
              ),
          const SizedBox(height: 8),
          DropdownButtonFormField<String>(
            initialValue: selectedId,
            isExpanded: true,
            decoration: const InputDecoration(
              labelText: 'Offenes Ziel hinzufügen',
              prefixIcon: Icon(Icons.add_location_alt_outlined),
            ),
            items: [
              for (final poi in available)
                DropdownMenuItem(
                  value: poi.id,
                  child: Text(
                    details[poi.id]?.title.resolve('de') ?? poi.id,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
            ],
            onChanged: stopIds.length >= RouteStopsNotifier.maxStops ||
                    available.isEmpty
                ? null
                : (id) => setState(() => _selectedPoiId = id),
          ),
          const SizedBox(height: 8),
          Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
                OutlinedButton.icon(
                  onPressed: stopIds.isEmpty
                      ? null
                      : () => ref.read(routeStopsProvider.notifier).clearStops(),
                  icon: const Icon(Icons.delete_sweep_outlined),
                  label: const Text('Route leeren'),
                ),
              const SizedBox(height: 8),
                FilledButton.icon(
                  onPressed: poiIdToAdd == null ||
                          stopIds.length >= RouteStopsNotifier.maxStops
                      ? null
                      : () {
                          final added = ref
                              .read(routeStopsProvider.notifier)
                              .addStop(poiIdToAdd);
                          if (added) {
                            setState(() => _selectedPoiId = null);
                          }
                        },
                  icon: const Icon(Icons.add_road),
                  label: const Text('Stopp hinzufügen'),
                ),
            ],
          ),
        ],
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
  bool _savingCompletion = false;

  Widget _routeRadar(PoiDetail detail) {
    final garage = ref.watch(viceCashProvider).garage;
    final safehouse = ref.watch(
      sessionProfileProvider.select((p) => p.activeSafehouse),
    );
    final route = computeRoute(
      target: Offset(detail.x, detail.y),
      garage: garage,
      vehicleCatalog: ref.watch(vehiclesCatalogProvider),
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
    final lang = 'de';
    final isGerman = lang == 'de';
    final completedIds =
        ref.watch(completedPoiIdsProvider).valueOrNull ?? <String>{};
    final sessionChecked = ref.watch(
      sessionProfileProvider.select((profile) => profile.checkedCardPins),
    );
    final isCompleted =
        completedIds.contains(detail.id) || sessionChecked.contains(detail.id);
    final routeStops = ref.watch(routeStopsProvider);
    final alreadyRouted = routeStops.contains(detail.id);
    final theme = Theme.of(context);

    return SafeArea(
      child: SingleChildScrollView(
        padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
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
            OutlinedButton.icon(
              icon: Icon(
                alreadyRouted ? Icons.remove_road : Icons.add_road,
                size: 18,
              ),
              label: Text(
                alreadyRouted
                    ? 'Aus der Route entfernen'
                    : 'Zur Route hinzufügen',
              ),
              onPressed: alreadyRouted
                  ? () => ref
                      .read(routeStopsProvider.notifier)
                      .removeStop(detail.id)
                  : isCompleted ||
                          routeStops.length >= RouteStopsNotifier.maxStops
                      ? null
                      : () => ref
                          .read(routeStopsProvider.notifier)
                          .addStop(detail.id),
            ),
            const SizedBox(height: 8),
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
              onPressed: _savingCompletion ? null : () async {
                HapticFeedback.mediumImpact();
                setState(() => _savingCompletion = true);
                try {
                  await ref
                      .read(userProgressDbProvider)
                      .setPoiCompleted(
                        poiId: detail.id,
                        isCompleted: !isCompleted,
                      );
                  if (!mounted) return;
                  if (isCompleted && sessionChecked.contains(detail.id)) {
                    await ref
                        .read(sessionProfileProvider.notifier)
                        .setCardPinChecked(detail.id, false);
                    if (!mounted) return;
                  }
                  if (!isCompleted) {
                    ref.read(routeStopsProvider.notifier).removeStop(detail.id);
                    if (AppConfig.enableSimulationModules) {
                      await ref.read(exchangeProvider.notifier).applyMilestone(
                            milestone: MarketMilestone.pin,
                            title: detail.title.resolve('de'),
                          );
                      if (!mounted) return;
                    }
                  }
                  await ref
                      .read(sessionProfileProvider.notifier)
                      .setRecentPin(detail.id, !isCompleted);
                } finally {
                  if (mounted) setState(() => _savingCompletion = false);
                }
              },
            ),
          ],
        ),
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
    final lang = 'de';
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
