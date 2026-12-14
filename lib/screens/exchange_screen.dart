import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../app.dart';
import '../providers/exchange_provider.dart';
import '../providers/heist_events_provider.dart';
import '../providers/session_profile_provider.dart';
import '../services/ifruit_feedback_service.dart';

const Color _gainColor = Color(0xFF6BFF9E);
const Color _lossColor = Color(0xFFFF6B6B);

String _money(num value) {
  final negative = value < 0;
  final digits = value.abs().round().toString();
  final buffer = StringBuffer();
  for (var i = 0; i < digits.length; i++) {
    if (i > 0 && (digits.length - i) % 3 == 0) buffer.write('.');
    buffer.write(digits[i]);
  }
  return '${negative ? '-' : ''}\$$buffer';
}

class ExchangeScreen extends ConsumerStatefulWidget {
  const ExchangeScreen({super.key});

  @override
  ConsumerState<ExchangeScreen> createState() => _ExchangeScreenState();
}

class _ExchangeScreenState extends ConsumerState<ExchangeScreen> {
  String _selected = exchangeStocks.first.symbol;

  Future<void> _trade({required bool buy, required int quantity}) async {
    final notifier = ref.read(exchangeProvider.notifier);
    final feedback = ref.read(iFruitFeedbackProvider);
    final ok = buy
        ? await notifier.buy(_selected, quantity)
        : await notifier.sell(_selected, quantity);
    if (!mounted) return;
    if (ok) {
      feedback.success();
    } else {
      feedback.failure();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            buy ? 'Nicht genug Vice-Cash auf dem Konto.' : 'Nicht genug Aktien im Depot.',
          ),
        ),
      );
    }
  }

  Widget _tradeButton({required bool buy, required int quantity}) {
    return FilledButton(
      style: FilledButton.styleFrom(
        backgroundColor: buy ? _gainColor : _lossColor,
        foregroundColor: Colors.black,
        minimumSize: const Size.fromHeight(46),
      ),
      onPressed: () => _trade(buy: buy, quantity: quantity),
      child: FittedBox(
        fit: BoxFit.scaleDown,
        child: Text(
          '${buy ? 'Kaufen' : 'Verkaufen'} ${quantity}x',
          maxLines: 1,
          softWrap: false,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final heist = ref.watch(heistEventProvider);
    final exchange = ref.watch(exchangeProvider);
    final accent = Color(
      ref.watch(sessionProfileProvider).hubAccentTheme.colorValue,
    );
    final stock = exchangeStocks.firstWhere((s) => s.symbol == _selected);
    final change = exchange.changePercent(stock.symbol);
    final changeColor = change >= 0 ? _gainColor : _lossColor;
    final owned = exchange.sharesOf(stock.symbol);

    return SafeArea(
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 48),
        children: [
          Row(
            children: [
              Icon(Icons.candlestick_chart_outlined, color: accent),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Leonida Exchange (BAWSAQ)',
                  style: Theme.of(context).textTheme.titleLarge?.copyWith(
                        color: accent,
                        fontWeight: FontWeight.w900,
                      ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: _ExchangeStat(
                  label: 'Vice-Cash',
                  value: _money(exchange.cash),
                  accent: accent,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _ExchangeStat(
                  label: 'Depotwert',
                  value: _money(exchange.portfolioValue),
                  accent: accent,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _ExchangeStat(
                  label: 'Vermögen',
                  value: _money(exchange.netWorth),
                  accent: accent,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 4,
            children: [
              for (final s in exchangeStocks)
                ChoiceChip(
                  label: Text(s.symbol),
                  selected: s.symbol == _selected,
                  onSelected: (_) {
                    ref.read(iFruitFeedbackProvider).tap();
                    setState(() => _selected = s.symbol);
                  },
                ),
            ],
          ),
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: PalmGridTheme.surfaceElevated,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: PalmGridTheme.borderSubtle),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        '${stock.name} · ${stock.symbol}',
                        style: Theme.of(context).textTheme.titleMedium,
                      ),
                    ),
                    Text(
                      '${exchange.priceOf(stock.symbol).toStringAsFixed(2)} \$',
                      style: const TextStyle(fontWeight: FontWeight.w800),
                    ),
                    const SizedBox(width: 8),
                    Text(
                      '${change >= 0 ? '+' : ''}${change.toStringAsFixed(2)} %',
                      style: TextStyle(
                        color: changeColor,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                SizedBox(
                  height: 140,
                  width: double.infinity,
                  child: CustomPaint(
                    painter: _ChartPainter(
                      points: exchange.history[stock.symbol] ?? const [],
                      color: changeColor,
                    ),
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  'Im Besitz: $owned · Wert ${_money(owned * exchange.priceOf(stock.symbol))}',
                  style: Theme.of(context).textTheme.bodySmall,
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(child: _tradeButton(buy: true, quantity: 1)),
              const SizedBox(width: 8),
              Expanded(child: _tradeButton(buy: true, quantity: 10)),
            ],
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(child: _tradeButton(buy: false, quantity: 1)),
              const SizedBox(width: 8),
              Expanded(child: _tradeButton(buy: false, quantity: 10)),
            ],
          ),
          if (heist != null) ...[
            const SizedBox(height: 12),
            Row(
              children: [
                Icon(Icons.local_fire_department_outlined, color: accent, size: 18),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    'Heist-Echo: ${heist.target} bewegt AMMU & BRGR.',
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                ),
              ],
            ),
          ],
          const SizedBox(height: 12),
          Card(
            color: PalmGridTheme.surfaceBg,
            child: ListTile(
              leading: Icon(Icons.tips_and_updates_outlined, color: accent),
              title: const Text('Insider-Tipp'),
              subtitle: Text(stock.tip),
            ),
          ),
          const SizedBox(height: 8),
          Align(
            alignment: Alignment.centerRight,
            child: TextButton.icon(
              onPressed: () {
                ref.read(iFruitFeedbackProvider).tap();
                ref.read(exchangeProvider.notifier).liquidateAll();
              },
              icon: const Icon(Icons.restart_alt, size: 18),
              label: const Text('Depot auflösen'),
            ),
          ),
        ],
      ),
    );
  }
}

class _ExchangeStat extends StatelessWidget {
  const _ExchangeStat({
    required this.label,
    required this.value,
    required this.accent,
  });

  final String label;
  final String value;
  final Color accent;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 8),
      decoration: BoxDecoration(
        color: PalmGridTheme.surfaceElevated,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: PalmGridTheme.borderSubtle),
      ),
      child: Column(
        children: [
          Text(label, style: Theme.of(context).textTheme.bodySmall),
          const SizedBox(height: 2),
          FittedBox(
            child: Text(
              value,
              style: TextStyle(color: accent, fontWeight: FontWeight.w800),
            ),
          ),
        ],
      ),
    );
  }
}

class _ChartPainter extends CustomPainter {
  const _ChartPainter({required this.points, required this.color});

  final List<double> points;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final grid = Paint()
      ..color = PalmGridTheme.borderSubtle
      ..strokeWidth = 1;
    for (var i = 0; i <= 3; i++) {
      final y = size.height * i / 3;
      canvas.drawLine(Offset(0, y), Offset(size.width, y), grid);
    }
    if (points.length < 2) return;

    var minValue = points.first;
    var maxValue = points.first;
    for (final p in points) {
      if (p < minValue) minValue = p;
      if (p > maxValue) maxValue = p;
    }
    final range = (maxValue - minValue).abs() < 0.0001 ? 1.0 : maxValue - minValue;

    Offset at(int index) => Offset(
          size.width * index / (points.length - 1),
          size.height - (points[index] - minValue) / range * (size.height - 8) - 4,
        );

    final line = Path()..moveTo(at(0).dx, at(0).dy);
    for (var i = 1; i < points.length; i++) {
      line.lineTo(at(i).dx, at(i).dy);
    }
    final fill = Path.from(line)
      ..lineTo(size.width, size.height)
      ..lineTo(0, size.height)
      ..close();
    canvas.drawPath(fill, Paint()..color = color.withValues(alpha: 0.12));
    canvas.drawPath(
      line,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.2
        ..strokeJoin = StrokeJoin.round
        ..color = color,
    );
    canvas.drawCircle(at(points.length - 1), 4, Paint()..color = color);
  }

  @override
  bool shouldRepaint(_ChartPainter old) =>
      old.points != points || old.color != color;
}
