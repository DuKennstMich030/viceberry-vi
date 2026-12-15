import 'dart:math' as math;

enum CrewTier {
  einsteiger('Einsteiger'),
  profi('Profi'),
  legende('Legende');

  const CrewTier(this.label);
  final String label;
}

enum CrewRole {
  fahrer('Fahrer', [3, 5, 8], [0, 4, 8]),
  hacker('Hacker', [4, 6, 9], [2, 6, 10]),
  schuetze('Schütze', [5, 7, 10], [0, 3, 6]);

  const CrewRole(this.label, this.cuts, this.timeBonuses);
  final String label;
  final List<int> cuts;
  final List<int> timeBonuses;

  int cutFor(CrewTier tier) => cuts[tier.index];
  int timeBonusFor(CrewTier tier) => timeBonuses[tier.index];
}

enum MarketMilestone { pin, race, heist }

class SyndicateRank {
  const SyndicateRank(this.xp, this.level, this.title, this.progress);
  final int xp;
  final int level;
  final String title;
  final double progress;
}

class HeistResult {
  const HeistResult({
    required this.grossLoot,
    required this.expenses,
    required this.roleCutPercent,
    required this.timeBonus,
    required this.totalCutPercent,
    required this.crewPayout,
    required this.netPayout,
    required this.riskPercent,
  });

  final double grossLoot;
  final double expenses;
  final int roleCutPercent;
  final int timeBonus;
  final double totalCutPercent;
  final double crewPayout;
  final double netPayout;
  final double riskPercent;
}

class RoutePoint {
  const RoutePoint(this.x, this.y);
  final double x;
  final double y;
}

abstract final class SyndicateEngine {
  static const int maxAccrualMs = 86400000;
  static const String safehouseClaimKey = 'syndicate_safehouse_claim_ms';
  static const int maxTickerEntries = 50;
  static const double minMarketPrice = 0.01;
  static const double maxMarketPrice = 1000000;

  static SyndicateRank rankForXp(int xp) {
    final bounded = xp.clamp(0, 4900).toInt();
    final level = (bounded ~/ 100 + 1).clamp(1, 50).toInt();
    final title = level >= 40
        ? 'Legende'
        : level >= 25
            ? 'Stratege'
            : level >= 10
                ? 'Profi'
                : 'Einsteiger';
    return SyndicateRank(
      bounded,
      level,
      title,
      level == 50 ? 1 : (bounded % 100) / 100,
    );
  }

  static SyndicateRank rankFromProgress({
    int pins = 0,
    int missions = 0,
    int tasks = 0,
    int races = 0,
    int heists = 0,
    int trophies = 0,
  }) {
    int safe(int value) => value.clamp(0, 4900).toInt();
    return rankForXp(safe(pins) * 10 +
        safe(missions) * 30 +
        safe(tasks) * 10 +
        safe(races) * 20 +
        safe(heists) * 40 +
        safe(trophies) * 50);
  }

  static int safehousePayout({
    required int unlockedSafehouses,
    required int hourlyRatePerSafehouse,
    required int lastClaimEpochMs,
    required int nowMs,
  }) {
    if (nowMs <= lastClaimEpochMs ||
        unlockedSafehouses <= 0 ||
        hourlyRatePerSafehouse <= 0) {
      return 0;
    }
    final difference = nowMs - lastClaimEpochMs;
    final elapsed = difference < 0
        ? maxAccrualMs
        : difference.clamp(0, maxAccrualMs).toInt();
    final houses = unlockedSafehouses.clamp(0, 10000).toInt();
    final rate = hourlyRatePerSafehouse.clamp(0, 10000).toInt();
    return (elapsed * houses * rate) ~/ 3600000;
  }

  static const double kmPerMapUnit = 0.012;

  static double routeDistanceKm(List<RoutePoint> points) {
    var distance = 0.0;
    for (var i = 1; i < points.length; i++) {
      final a = points[i - 1];
      final b = points[i];
      if (!a.x.isFinite || !a.y.isFinite || !b.x.isFinite || !b.y.isFinite) {
        return 0;
      }
      final dx = b.x - a.x;
      final dy = b.y - a.y;
      final leg = math.sqrt(dx * dx + dy * dy) * kmPerMapUnit * 1.25;
      if (!leg.isFinite) return 0;
      distance += leg;
      if (!distance.isFinite) return 0;
    }
    return distance;
  }

  static double travelMinutes(double km, double speedKmh) {
    if (!km.isFinite || km <= 0) return 0;
    final speed = speedKmh.isFinite && speedKmh > 0
        ? speedKmh.clamp(1.0, 500.0).toDouble()
        : 50.0;
    final minutes = km / speed * 60;
    return minutes.isFinite ? minutes : 0;
  }

  static HeistResult simulateHeist({
    required double baseLoot,
    required double grossMultiplier,
    required double bonusPercent,
    required double fixedCosts,
    required double expenseRate,
    required double crewShare,
    required Map<CrewRole, CrewTier> crew,
    required bool assault,
  }) {
    double bounded(double value, double max) =>
        value.isFinite ? value.clamp(0.0, max).toDouble() : 0;
    final gross = bounded(baseLoot, 1000000000) *
        bounded(grossMultiplier, 10) *
        (1 + bounded(bonusPercent, 1000) / 100);
    final expenses = bounded(fixedCosts, 1000000000) +
        gross * bounded(expenseRate, 1);
    final available = math.max(0.0, gross - expenses);
    var roleCut = 0;
    var timeBonus = 0;
    var skill = 0;
    for (final role in CrewRole.values) {
      final tier = crew[role] ?? CrewTier.einsteiger;
      roleCut += role.cutFor(tier);
      timeBonus += role.timeBonusFor(tier);
      skill += tier.index;
    }
    final cut = (bounded(crewShare, 100) + roleCut).clamp(0.0, 95.0).toDouble();
    final crewPayout = available * cut / 100;
    return HeistResult(
      grossLoot: gross,
      expenses: expenses,
      roleCutPercent: roleCut,
      timeBonus: timeBonus,
      totalCutPercent: cut,
      crewPayout: crewPayout,
      netPayout: available - crewPayout,
      riskPercent: ((assault ? 70.0 : 40.0) - skill * 5)
          .clamp(0.0, 100.0)
          .toDouble(),
    );
  }

  static double clampMarketPrice(double price, double basePrice) {
    final base = basePrice.isFinite
        ? basePrice.clamp(minMarketPrice, maxMarketPrice).toDouble()
        : 1.0;
    final min = (base * 0.3).clamp(minMarketPrice, maxMarketPrice).toDouble();
    final max = (base * 5).clamp(min, maxMarketPrice).toDouble();
    return price.isFinite ? price.clamp(min, max).toDouble() : base;
  }

  static Map<String, double> marketDeltas(MarketMilestone milestone) =>
      switch (milestone) {
        MarketMilestone.heist => const {
            'AMMU': 0.04, 'BRGR': 0.025, 'VCST': 0.015,
            'CLCK': -0.01, 'MAZE': -0.025,
          },
        MarketMilestone.race => const {
            'AMMU': 0.005, 'BRGR': 0.015, 'VCST': 0.04,
            'CLCK': 0.01, 'MAZE': 0.002,
          },
        MarketMilestone.pin => const {
            'AMMU': 0.005, 'BRGR': 0.002, 'VCST': 0.005,
            'CLCK': 0.002, 'MAZE': 0.001,
          },
      };

  static double marketPriceAfterMilestone({
    required double price,
    required double basePrice,
    required String symbol,
    required MarketMilestone milestone,
  }) {
    final previous = clampMarketPrice(price, basePrice);
    final delta = marketDeltas(milestone)[symbol] ?? 0;
    return clampMarketPrice(previous * (1 + delta), basePrice);
  }

  static String marketHeadline(
    MarketMilestone milestone,
    String title, {
    Map<String, double>? effectiveDeltas,
  }) {
    final moves = (effectiveDeltas ?? marketDeltas(milestone)).entries.map((entry) {
      final percent = (entry.value * 100).toStringAsFixed(1).replaceAll('.', ',');
      return '${entry.key} ${entry.value >= 0 ? '+' : ''}$percent %';
    }).join(' · ');
    return 'Insider: "$title" abgeschlossen. Simulierter Kursimpuls: $moves.';
  }

  static List<T> trimTicker<T>(Iterable<T> entries) =>
      entries.take(maxTickerEntries).toList(growable: false);
}
