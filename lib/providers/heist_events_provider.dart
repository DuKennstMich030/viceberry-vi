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
  }
}

final heistEventProvider =
    NotifierProvider<HeistEventNotifier, HeistEvent?>(HeistEventNotifier.new);
