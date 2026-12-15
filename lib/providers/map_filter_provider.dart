import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../models/poi_model.dart';
import 'database_providers.dart';
import 'session_profile_provider.dart';
import 'story_shield_provider.dart';

/// Zustand aller aktiven Karten-Filter (64-Bit-Bitmaske + 1-Tap-Ausblenden).
@immutable
class MapFilterState {
  const MapFilterState({
    required this.activeCategoryMask,
    required this.hideCompleted,
    this.searchQuery = '',
  });

  /// 64-Bit-Bitmaske aktiver [PoiCategory]-Flags.
  final int activeCategoryMask;

  /// Blendet abgehakte Pins per 1-Tap vollständig von der Karte aus.
  final bool hideCompleted;

  /// Optionaler Suchtext für die Karten-Schnellsuche (DE/EN).
  final String searchQuery;

  bool isCategoryEnabled(PoiCategory category) =>
      (activeCategoryMask & category.bitMask) != 0;

  bool get areAllCategoriesEnabled =>
      activeCategoryMask == PoiCategory.allMask;

  int get activeFilterCount =>
      (areAllCategoriesEnabled ? 0 : 1) +
      (hideCompleted ? 1 : 0) +
      (searchQuery.trim().isEmpty ? 0 : 1);

  MapFilterState copyWith({
    int? activeCategoryMask,
    bool? hideCompleted,
    String? searchQuery,
  }) {
    return MapFilterState(
      activeCategoryMask: activeCategoryMask ?? this.activeCategoryMask,
      hideCompleted: hideCompleted ?? this.hideCompleted,
      searchQuery: searchQuery ?? this.searchQuery,
    );
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is MapFilterState &&
        other.activeCategoryMask == activeCategoryMask &&
        other.hideCompleted == hideCompleted &&
        other.searchQuery == searchQuery;
  }

  @override
  int get hashCode =>
      Object.hash(activeCategoryMask, hideCompleted, searchQuery);
}

/// Steuert die 64-Bit-Kategorie-Filterung und persistiert sie lokal.
class MapFilterNotifier extends Notifier<MapFilterState> {
  static const String _categoryMaskKey = 'map_active_category_mask';
  static const String _hideCompletedKey = 'map_hide_completed';

  @override
  MapFilterState build() {
    final prefs = ref.watch(sharedPreferencesProvider);
    final savedMask = prefs.getInt(_categoryMaskKey) ?? PoiCategory.allMask;
    final savedHideCompleted = prefs.getBool(_hideCompletedKey) ?? false;

    return MapFilterState(
      activeCategoryMask: savedMask & PoiCategory.allMask,
      hideCompleted: savedHideCompleted,
    );
  }

  Future<void> toggleCategory(PoiCategory category) async {
    final nextMask = state.activeCategoryMask ^ category.bitMask;
    state = state.copyWith(activeCategoryMask: nextMask);
    await ref
        .read(sharedPreferencesProvider)
        .setInt(_categoryMaskKey, nextMask);
  }

  Future<void> setOnlyCategory(PoiCategory category) async {
    final nextMask = category.bitMask;
    state = state.copyWith(activeCategoryMask: nextMask);
    await ref
        .read(sharedPreferencesProvider)
        .setInt(_categoryMaskKey, nextMask);
  }

  Future<void> setCategoryMask(int mask) async {
    final nextMask = mask & PoiCategory.allMask;
    if (state.activeCategoryMask == nextMask) return;
    state = state.copyWith(activeCategoryMask: nextMask);
    await ref.read(sharedPreferencesProvider).setInt(_categoryMaskKey, nextMask);
  }

  Future<void> enableAllCategories() async {
    final nextMask = PoiCategory.allMask;
    state = state.copyWith(activeCategoryMask: nextMask);
    await ref
        .read(sharedPreferencesProvider)
        .setInt(_categoryMaskKey, nextMask);
  }

  Future<void> clearAllCategories() async {
    state = state.copyWith(activeCategoryMask: 0);
    await ref.read(sharedPreferencesProvider).setInt(_categoryMaskKey, 0);
  }

  Future<void> toggleHideCompleted() =>
      setHideCompleted(!state.hideCompleted);

  Future<void> setHideCompleted(bool hide) async {
    if (state.hideCompleted == hide) return;
    state = state.copyWith(hideCompleted: hide);
    await ref.read(sharedPreferencesProvider).setBool(_hideCompletedKey, hide);
  }

  void setSearchQuery(String query) {
    final normalized = query.trim();
    if (state.searchQuery == normalized) return;
    state = state.copyWith(searchQuery: normalized);
  }
}

final mapFilterProvider = NotifierProvider<MapFilterNotifier, MapFilterState>(
  MapFilterNotifier.new,
);

/// Reaktiver Stream aller abgehakten POI-IDs aus `user_progress.sqlite`.
final completedPoiIdsProvider = StreamProvider<Set<String>>((Ref ref) {
  final db = ref.watch(userProgressDbProvider);
  return db.watchCompletedPoiIds();
});

/// Kompaktes `Uint8List`-Bitset für O(1)-Abgehakt-Prüfung im Canvas-Pin-Layer.
final completedPoiBitsetProvider = Provider<Uint8List>((Ref ref) {
  final pois = ref.watch(poiIndexProvider);
  final databaseCompletedIds =
      ref.watch(completedPoiIdsProvider).valueOrNull ?? const <String>{};
  final sessionCompletedIds = ref.watch(
    sessionProfileProvider.select((profile) => profile.checkedCardPins),
  );
  final completedIds = <String>{...databaseCompletedIds, ...sessionCompletedIds};

  if (pois.isEmpty) return Uint8List(0);

  var maxIdx = 0;
  for (final poi in pois) {
    if (poi.idx > maxIdx) maxIdx = poi.idx;
  }

  final byteLength = (maxIdx >> 3) + 1;
  final bitset = Uint8List(byteLength);

  if (completedIds.isEmpty) return bitset;

  for (final poi in pois) {
    if (poi.idx >= 0 && completedIds.contains(poi.id)) {
      bitset[poi.idx >> 3] |= 1 << (poi.idx & 7);
    }
  }
  return bitset;
});

/// O(1)-Bitset-Abfrage, ob ein POI über seinen `idx` als erledigt markiert ist.
bool isPoiCompletedInBitset(Uint8List bitset, int idx) {
  if (idx < 0) return false;
  final byteIndex = idx >> 3;
  if (byteIndex >= bitset.length) return false;
  return (bitset[byteIndex] & (1 << (idx & 7))) != 0;
}

/// Verzögerungsfrei gefilterte Liste aller aktuell sichtbaren Karten-Pins.
final filteredPoisProvider = Provider<List<PoiIndexEntry>>((Ref ref) {
  final allPois = ref.watch(poiIndexProvider);
  final poiById = ref.watch(poiByIdProvider);
  final filter = ref.watch(mapFilterProvider);
  final shield = ref.watch(storyShieldProvider);
  final bitset = ref.watch(completedPoiBitsetProvider);

  if (allPois.isEmpty || filter.activeCategoryMask == 0) {
    return const <PoiIndexEntry>[];
  }

  final hasQuery = filter.searchQuery.isNotEmpty;
  final visible = <PoiIndexEntry>[];

  for (final poi in allPois) {
    final isCompleted = isPoiCompletedInBitset(bitset, poi.idx);
    if (!poi.matchesFilter(
      activeCategoryMask: filter.activeCategoryMask,
      maxStoryChapter: shield.maxStoryChapter,
      maxSpoilerTier: shield.maxSpoilerTier,
      hideCompleted: filter.hideCompleted,
      isCompleted: isCompleted,
    )) {
      continue;
    }

    if (hasQuery) {
      final detail = poiById[poi.id];
      if (detail != null &&
          !detail.title.matchesQuery(filter.searchQuery) &&
          !detail.description.matchesQuery(filter.searchQuery)) {
        continue;
      }
    }

    visible.add(poi);
  }

  return List<PoiIndexEntry>.unmodifiable(visible);
});

/// Entkoppelter `ChangeNotifier` für `AtlasPinLayer` (`CustomPainter(repaint: ...)`),
/// damit Filter- oder Abhak-Änderungen den `TileLayer` niemals neu bauen.
class PinLayerController extends ChangeNotifier {
  List<PoiIndexEntry> _visiblePois = const <PoiIndexEntry>[];
  Uint8List _completedBitset = Uint8List(0);
  String? _selectedPoiId;
  double _selectionPulse = 0;

  List<PoiIndexEntry> get visiblePois => _visiblePois;
  Uint8List get completedBitset => _completedBitset;
  String? get selectedPoiId => _selectedPoiId;
  double get selectionPulse => _selectionPulse;

  void update({
    required List<PoiIndexEntry> visiblePois,
    required Uint8List completedBitset,
    String? selectedPoiId,
  }) {
    _visiblePois = visiblePois;
    _completedBitset = completedBitset;
    _selectedPoiId = selectedPoiId;
    notifyListeners();
  }

  void setSelectedPoi(String? poiId) {
    if (_selectedPoiId == poiId) return;
    _selectedPoiId = poiId;
    notifyListeners();
  }

  void setSelectionPulse(double value) {
    if (_selectedPoiId == null) return;
    _selectionPulse = value;
    notifyListeners();
  }
}

/// Cross-Tab-Sprungziel (z. B. „Auf Karte zeigen“ aus dem Code-Tresor in Tab 2).
class MapFocusRequestNotifier extends Notifier<String?> {
  @override
  String? build() => null;

  void focusPoi(String poiId) {
    final normalized = poiId.trim();
    if (normalized.isEmpty) return;
    state = normalized;
  }

  void clear() {
    if (state == null) return;
    state = null;
  }
}

final mapFocusRequestProvider =
    NotifierProvider<MapFocusRequestNotifier, String?>(
  MapFocusRequestNotifier.new,
);
