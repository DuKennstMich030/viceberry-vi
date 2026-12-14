import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'database_providers.dart';
import 'ingame_apps_provider.dart';
import 'vice_cash_provider.dart';

@immutable
class Stock {
  const Stock({
    required this.symbol,
    required this.name,
    required this.basePrice,
    required this.volatility,
    required this.tip,
  });

  final String symbol;
  final String name;
  final double basePrice;

  /// Relative Schwankung pro Tick.
  final double volatility;
  final String tip;
}

const List<Stock> exchangeStocks = [
  Stock(
    symbol: 'BRGR',
    name: 'Burger Shot',
    basePrice: 42,
    volatility: 0.018,
    tip: 'Nach jedem großen Coup sinkt die Hemmschwelle für Fast Food – Burger Shot zieht an.',
  ),
  Stock(
    symbol: 'AMMU',
    name: 'Ammu-Nation',
    basePrice: 118,
    volatility: 0.03,
    tip: 'Vor einer Heist-Mission decken sich Crews ein. Ammu-Nation hat oft Rückenwind.',
  ),
  Stock(
    symbol: 'VCST',
    name: 'Vice Customs',
    basePrice: 76,
    volatility: 0.024,
    tip: 'Neue Tuning-Teile, neue Kunden: Wer Fahrzeuge liefert, treibt den Kurs von Vice Customs.',
  ),
  Stock(
    symbol: 'CLCK',
    name: "Cluckin' Bell",
    basePrice: 31,
    volatility: 0.015,
    tip: 'Nachtschwärmer lieben Hähnchen. Nach Club-Besuchen steigt Cluckin\' Bell zuverlässig.',
  ),
  Stock(
    symbol: 'MAZE',
    name: 'Maze Bank',
    basePrice: 205,
    volatility: 0.012,
    tip: 'Bankjobs wirbeln Staub auf. Maze Bank fällt kurz vor Überfällen – ein Kauf für Mutige.',
  ),
];

const int exchangeHistoryLength = 48;

@immutable
class ExchangeState {
  const ExchangeState({
    required this.cash,
    required this.holdings,
    required this.prices,
    required this.history,
  });

  final int cash;
  final Map<String, int> holdings;
  final Map<String, double> prices;
  final Map<String, List<double>> history;

  int sharesOf(String symbol) => holdings[symbol] ?? 0;

  double priceOf(String symbol) => prices[symbol] ?? 0;

  double get portfolioValue => holdings.entries
      .fold(0.0, (sum, e) => sum + e.value * priceOf(e.key));

  double get netWorth => cash + portfolioValue;

  /// Veränderung seit dem vorherigen Tick in Prozent.
  double changePercent(String symbol) {
    final points = history[symbol];
    if (points == null || points.length < 2) return 0;
    final previous = points[points.length - 2];
    if (previous == 0) return 0;
    return (points.last - previous) / previous * 100;
  }
}

class ExchangeNotifier extends Notifier<ExchangeState> {
  static const String _holdingsKey = 'exchange_holdings';

  final math.Random _random = math.Random();

  @override
  ExchangeState build() {
    final prefs = ref.watch(sharedPreferencesProvider);
    final holdings = <String, int>{};
    final rawHoldings = prefs.getString(_holdingsKey);
    if (rawHoldings != null && rawHoldings.isNotEmpty) {
      try {
        final decoded = jsonDecode(rawHoldings);
        if (decoded is Map) {
          for (final stock in exchangeStocks) {
            final value = decoded[stock.symbol];
            if (value is int && value > 0) holdings[stock.symbol] = value;
          }
        }
      } on FormatException {
        // Beschädigte Daten werden verworfen.
      }
    }

    final prices = <String, double>{};
    final history = <String, List<double>>{};
    for (final stock in exchangeStocks) {
      var price = stock.basePrice;
      final points = <double>[price];
      for (var i = 1; i < exchangeHistoryLength; i++) {
        price = _nextPrice(stock, price);
        points.add(price);
      }
      prices[stock.symbol] = price;
      history[stock.symbol] = points;
    }

    final timer = Timer.periodic(const Duration(seconds: 3), (_) => _tick());
    ref.onDispose(timer.cancel);

    // Bargeld ist das gemeinsame Vice-Cash-Konto.
    ref.listen<ViceCashState>(viceCashProvider, (previous, next) {
      if (next.balance == state.cash) return;
      state = ExchangeState(
        cash: next.balance,
        holdings: state.holdings,
        prices: state.prices,
        history: state.history,
      );
    });

    return ExchangeState(
      cash: ref.read(viceCashProvider).balance,
      holdings: Map<String, int>.unmodifiable(holdings),
      prices: prices,
      history: history,
    );
  }

  /// Zufallsbewegung mit leichter Rückkehr zum Basiskurs.
  double _nextPrice(Stock stock, double price) {
    final noise = (_random.nextDouble() * 2 - 1) * stock.volatility;
    final pull = (stock.basePrice - price) / stock.basePrice * 0.02;
    final next = price * (1 + noise + pull);
    if (!next.isFinite) return stock.basePrice;
    return next.clamp(stock.basePrice * 0.3, stock.basePrice * 5).toDouble();
  }

  /// Simulierter, begrenzter Kursimpuls für abgeschlossene Heists und Rennen.
  Future<void> applyCompletedActivity({
    required bool heist,
    required String title,
  }) async {
    final deltas = heist
        ? const <String, double>{
            'AMMU': 0.04,
            'BRGR': 0.025,
            'VCST': 0.015,
            'CLCK': -0.01,
            'MAZE': -0.025,
          }
        : const <String, double>{
            'AMMU': 0.005,
            'BRGR': 0.015,
            'VCST': 0.04,
            'CLCK': 0.01,
            'MAZE': 0.002,
          };
    final prices = <String, double>{...state.prices};
    final history = <String, List<double>>{
      for (final e in state.history.entries) e.key: [...e.value],
    };
    for (final stock in exchangeStocks) {
      final previous = state.priceOf(stock.symbol);
      final rawNext = previous * (1 + (deltas[stock.symbol] ?? 0));
      final next = rawNext.isFinite
          ? rawNext
              .clamp(stock.basePrice * 0.3, stock.basePrice * 5)
              .toDouble()
          : stock.basePrice;
      prices[stock.symbol] = next;
      final points = history[stock.symbol];
      if (points == null || points.isEmpty) continue;
      points
        ..removeLast()
        ..add(next);
    }
    state = ExchangeState(
      cash: state.cash,
      holdings: state.holdings,
      prices: prices,
      history: history,
    );
    final moves = exchangeStocks.map((stock) {
      final delta = deltas[stock.symbol] ?? 0;
      final percent = (delta * 100).toStringAsFixed(1).replaceAll('.', ',');
      return '${stock.symbol} ${delta >= 0 ? '+' : ''}$percent %';
    }).join(' · ');
    await ref.read(lifeInvaderProvider.notifier).publish(
          author: 'BAWSAQ-Insider',
          text: heist
              ? 'Insider: "$title" ist abgeschlossen. Simulierter Kursimpuls: '
                  '$moves.'
              : 'Insider: "$title" ist beendet. Simulierter Kursimpuls: '
                  '$moves.',
        );
  }

  void _tick() {
    final prices = <String, double>{};
    final history = <String, List<double>>{};
    for (final stock in exchangeStocks) {
      final next = _nextPrice(stock, state.priceOf(stock.symbol));
      prices[stock.symbol] = next;
      final points = <double>[...?state.history[stock.symbol], next];
      if (points.length > exchangeHistoryLength) {
        points.removeRange(0, points.length - exchangeHistoryLength);
      }
      history[stock.symbol] = points;
    }
    state = ExchangeState(
      cash: state.cash,
      holdings: state.holdings,
      prices: prices,
      history: history,
    );
  }

  Future<void> _persistHoldings(Map<String, int> holdings) => ref
      .read(sharedPreferencesProvider)
      .setString(_holdingsKey, jsonEncode(holdings));

  /// Gibt `true` zurück, wenn der Handel ausgeführt wurde.
  Future<bool> buy(String symbol, int quantity) async {
    final cost = (state.priceOf(symbol) * quantity).round();
    if (quantity <= 0 || !await ref.read(viceCashProvider.notifier).spend(cost)) {
      return false;
    }
    final holdings = <String, int>{...state.holdings}
      ..[symbol] = state.sharesOf(symbol) + quantity;
    state = ExchangeState(
      cash: ref.read(viceCashProvider).balance,
      holdings: Map<String, int>.unmodifiable(holdings),
      prices: state.prices,
      history: state.history,
    );
    await _persistHoldings(holdings);
    return true;
  }

  Future<bool> sell(String symbol, int quantity) async {
    if (quantity <= 0 || quantity > state.sharesOf(symbol)) return false;
    final revenue = (state.priceOf(symbol) * quantity).round();
    final holdings = <String, int>{...state.holdings};
    final remaining = state.sharesOf(symbol) - quantity;
    if (remaining == 0) {
      holdings.remove(symbol);
    } else {
      holdings[symbol] = remaining;
    }
    await ref.read(viceCashProvider.notifier).deposit(revenue);
    state = ExchangeState(
      cash: ref.read(viceCashProvider).balance,
      holdings: Map<String, int>.unmodifiable(holdings),
      prices: state.prices,
      history: state.history,
    );
    await _persistHoldings(holdings);
    return true;
  }

  /// Verkauft das gesamte Depot zum Marktpreis aufs Vice-Cash-Konto.
  Future<void> liquidateAll() async {
    for (final entry in {...state.holdings}.entries) {
      await sell(entry.key, entry.value);
    }
  }
}

final exchangeProvider =
    NotifierProvider<ExchangeNotifier, ExchangeState>(ExchangeNotifier.new);
