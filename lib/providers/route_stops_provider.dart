import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'database_providers.dart';
import 'map_filter_provider.dart';
import 'session_profile_provider.dart';
import 'story_shield_provider.dart';

class RouteStopsNotifier extends Notifier<List<String>> {
  static const String _key = 'map_route_stops';
  static const int maxStops = 5;

  Future<void> _pendingWrite = Future<void>.value();

  @override
  List<String> build() {
    final preferences = ref.watch(sharedPreferencesProvider);
    final validStops = _validOpenPoiIds();
    final stops = <String>[];
    for (final id in preferences.getStringList(_key) ?? const <String>[]) {
      if (validStops.contains(id) && !stops.contains(id)) {
        stops.add(id);
        if (stops.length == maxStops) break;
      }
    }
    ref.listen<AsyncValue<Set<String>>>(completedPoiIdsProvider, (_, next) {
      if (next.hasValue) _removeCompletedStops();
    });
    ref.listen<Set<String>>(
      sessionProfileProvider.select((profile) => profile.checkedCardPins),
      (_, __) => _removeCompletedStops(),
    );
    if (preferences.getStringList(_key)?.length != stops.length) {
      _persist(stops);
    }
    return List<String>.unmodifiable(stops);
  }

  Set<String> _validOpenPoiIds() {
    final completed = <String>{
      ...?ref.read(completedPoiIdsProvider).valueOrNull,
      ...ref.read(sessionProfileProvider).checkedCardPins,
    };
    final shield = ref.read(storyShieldProvider);
    return {
      for (final poi in ref.read(poiIndexProvider))
        if (!completed.contains(poi.id) &&
            shield.isVisible(
              storyChapter: poi.storyChapter,
              spoilerTier: poi.spoilerTier,
            ))
          poi.id,
    };
  }

  void _removeCompletedStops() {
    final validStops = _validOpenPoiIds();
    final next = state.where(validStops.contains).toList(growable: false);
    if (next.length == state.length) return;
    state = List<String>.unmodifiable(next);
    _persist(next);
  }

  bool addStop(String poiId) {
    if (state.length >= maxStops ||
        state.contains(poiId) ||
        !_validOpenPoiIds().contains(poiId)) {
      return false;
    }
    final next = List<String>.unmodifiable([...state, poiId]);
    state = next;
    _persist(next);
    return true;
  }

  void removeStop(String poiId) {
    if (!state.contains(poiId)) return;
    final next = state.where((id) => id != poiId).toList(growable: false);
    state = List<String>.unmodifiable(next);
    _persist(next);
  }

  void clearStops() {
    if (state.isEmpty) return;
    state = const <String>[];
    _persist(state);
  }

  void _persist(List<String> stops) {
    final snapshot = List<String>.unmodifiable(stops.take(maxStops));
    final SharedPreferencesWithCache preferences = ref.read(sharedPreferencesProvider);
    _pendingWrite = _pendingWrite.then((_) async {
      try {
        await preferences.setStringList(_key, snapshot);
      } catch (error, stack) {
        FlutterError.reportError(FlutterErrorDetails(
          exception: error,
          stack: stack,
          library: 'Routenplanung',
          context: ErrorDescription('beim Speichern der Route'),
        ));
      }
    });
  }
}

final routeStopsProvider =
    NotifierProvider<RouteStopsNotifier, List<String>>(RouteStopsNotifier.new);
