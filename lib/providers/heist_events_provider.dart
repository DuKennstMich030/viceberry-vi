import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'database_providers.dart';

/// Letzter Coup aus dem BuckMe Heist-Planer. Verbindet Heist → Börse → LifeInvader.
@immutable
class HeistEvent {
  const HeistEvent({
    required this.target,
    required this.netProfit,
    required this.executed,
    required this.timestampMillis,
  });

  final String target;
  final int netProfit;

  /// `false` = nur kalkuliert, `true` = ausgeführt.
  final bool executed;
  final int timestampMillis;

  Map<String, Object?> toJson() => {
        'target': target,
        'netProfit': netProfit,
        'executed': executed,
        'timestampMillis': timestampMillis,
      };

  static HeistEvent? tryParse(String? raw) {
    if (raw == null || raw.isEmpty) return null;
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! Map) return null;
      final target = decoded['target'];
      final net = decoded['netProfit'];
      final executed = decoded['executed'];
      final ts = decoded['timestampMillis'];
      if (target is! String || net is! num || executed is! bool || ts is! int) {
        return null;
      }
      return HeistEvent(
        target: target,
        netProfit: net.round(),
        executed: executed,
        timestampMillis: ts,
      );
    } on FormatException {
      return null;
    }
  }
}

class HeistEventNotifier extends Notifier<HeistEvent?> {
  static const String _key = 'heist_last_event';

  @override
  HeistEvent? build() =>
      HeistEvent.tryParse(ref.watch(sharedPreferencesProvider).getString(_key));

  Future<void> record({
    required String target,
    required int netProfit,
    required bool executed,
  }) async {
    if (executed) ref.read(completedHeistsProvider);
    final event = HeistEvent(
      target: target,
      netProfit: netProfit,
      executed: executed,
      timestampMillis: DateTime.now().millisecondsSinceEpoch,
    );
    state = event;
    await ref
        .read(sharedPreferencesProvider)
        .setString(_key, jsonEncode(event.toJson()));
    if (executed) {
      await ref.read(completedHeistsProvider.notifier).record();
    }
  }
}

final heistEventProvider =
    NotifierProvider<HeistEventNotifier, HeistEvent?>(HeistEventNotifier.new);

class CompletedHeistsNotifier extends Notifier<int> {
  static const String _key = 'syndicate_completed_heists';

  @override
  int build() {
    final prefs = ref.watch(sharedPreferencesProvider);
    final saved = prefs.getInt(_key);
    if (saved != null) return saved.clamp(0, 1000000).toInt();
    final last = HeistEvent.tryParse(prefs.getString('heist_last_event'));
    return last != null && last.executed ? 1 : 0;
  }

  Future<void> record() async {
    state = (state + 1).clamp(0, 1000000).toInt();
    await ref.read(sharedPreferencesProvider).setInt(_key, state);
  }
}

final completedHeistsProvider =
    NotifierProvider<CompletedHeistsNotifier, int>(CompletedHeistsNotifier.new);
