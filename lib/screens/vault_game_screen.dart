import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../app.dart';
import '../providers/ingame_apps_provider.dart';
import '../providers/session_profile_provider.dart';
import '../providers/vice_cash_provider.dart';
import '../services/ifruit_feedback_service.dart';
import '../widgets/daily_contracts_card.dart';

enum _VaultTier {
  streetSafe('Street Safe', 100, 0.44, [2, 3, 4]),
  starfishVilla('Starfish Villa', 200, 0.33, [3, 4, 5]),
  bankOfLeonida('Bank of Leonida', 400, 0.24, [4, 6, 7]);

  const _VaultTier(this.label, this.baseScore, this.tolerance, this.speeds);

  final String label;
  final int baseScore;

  /// Halbe Breite der Zielzone in Radiant.
  final double tolerance;

  /// Umdrehungen je Animationszyklus (ganzzahlig, damit die Schleife nahtlos ist).
  final List<int> speeds;
}

class VaultGameScreen extends ConsumerStatefulWidget {
  const VaultGameScreen({super.key});

  @override
  ConsumerState<VaultGameScreen> createState() => _VaultGameScreenState();
}

class _VaultGameScreenState extends ConsumerState<VaultGameScreen>
    with SingleTickerProviderStateMixin {
  static const double _targetAngle = -math.pi / 2;
  static const int _cashPerPoint = 200;

  late final AnimationController _controller;
  final math.Random _random = math.Random();
  _VaultTier _tier = _VaultTier.streetSafe;
  List<double> _phases = const [0, 0, 0];
  int _lockedRings = 0;
  bool _running = false;
  int _streak = 0;
  int _runScore = 0;
  String _message = 'Tippe auf „Start“ und stoppe die Ringe im Leuchtfeld.';

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 6),
    )..addStatusListener((status) {
        if (status == AnimationStatus.completed && mounted && _running) {
          setState(() {
            _running = false;
            _message = 'Zeitfenster beendet – starte einen neuen Versuch.';
          });
        }
      });
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  double _ringAngle(int ring, double t) {
    final direction = ring.isEven ? 1 : -1;
    return _phases[ring] + direction * t * 2 * math.pi * _tier.speeds[ring];
  }

  void _start() {
    setState(() {
      _phases = List<double>.generate(
        3,
        (_) => _random.nextDouble() * 2 * math.pi,
      );
      _lockedRings = 0;
      _running = true;
      _message = 'Ring 1 – stopp ihn im Leuchtfeld!';
    });
    _controller
      ..reset()
      ..repeat(count: 10);
  }

  void _selectTier(_VaultTier tier) {
    if (_running) return;
    setState(() {
      _tier = tier;
      _streak = 0;
      _runScore = 0;
      _lockedRings = 0;
      _message = '${tier.label} gewählt.';
    });
  }

  double get _multiplier => math.min(3.0, 1 + 0.5 * _streak);

  Future<void> _stopRing() async {
    if (!_running) return;
    final angle = _ringAngle(_lockedRings, _controller.value);
    var diff = (angle - _targetAngle) % (2 * math.pi);
    if (diff > math.pi) diff -= 2 * math.pi;
    final hit = diff.abs() <= _tier.tolerance;
    final notifier = ref.read(vaultStatsProvider.notifier);

    if (!hit) {
      ref.read(iFruitFeedbackProvider).failure();
      _controller.stop();
      final finalScore = _runScore;
      final finalStreak = _streak;
      setState(() {
        _running = false;
        _streak = 0;
        _runScore = 0;
        _message = 'Daneben! Alarm ausgelöst – Run beendet ($finalScore Punkte).';
      });
      await notifier.recordRound(
        score: finalScore,
        streak: finalStreak,
        cracked: false,
      );
      return;
    }

    ref.read(iFruitFeedbackProvider).success();
    if (_lockedRings < 2) {
      setState(() {
        _lockedRings++;
        _message = 'Bolzen $_lockedRings sitzt! Ring ${_lockedRings + 1} …';
      });
      return;
    }

    _controller.stop();
    final previousRank = ref.read(vaultStatsProvider).rankIndex;
    final gained = (_tier.baseScore * _multiplier).round();
    final payout = gained * _cashPerPoint;
    setState(() {
      _lockedRings = 3;
      _running = false;
      _streak++;
      _runScore += gained;
      _message =
          'Tresor offen! +$gained Punkte (x${_multiplier.toStringAsFixed(1)}) · +${formatViceCash(payout)} Crew-Guthaben';
    });
    await ref.read(viceCashProvider.notifier).deposit(payout);
    await notifier.recordRound(
      score: _runScore,
      streak: _streak,
      cracked: true,
    );
    if (!mounted) return;
    final stats = ref.read(vaultStatsProvider);
    if (stats.rankIndex > previousRank) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Rang-Aufstieg: ${stats.rankTitle}!')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final profile = ref.watch(sessionProfileProvider);
    final stats = ref.watch(vaultStatsProvider);
    final accent = Color(profile.hubAccentTheme.colorValue);
    final toNext = stats.cracksToNextRank;

    return SafeArea(
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 64),
        children: [
          Row(
            children: [
              Icon(Icons.lock_open, color: accent),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Tresortraining',
                  style: Theme.of(context).textTheme.titleLarge?.copyWith(
                        color: accent,
                        fontWeight: FontWeight.w900,
                      ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            'Rang: ${stats.rankTitle}'
            '${toNext == null ? '' : ' · noch $toNext Tresor${toNext == 1 ? '' : 'e'} bis zum Aufstieg'}',
            style: Theme.of(context).textTheme.bodySmall,
          ),
          const SizedBox(height: 4),
          Text(
            'Crew-Guthaben: ${formatViceCash(ref.watch(viceCashProvider).balance)}',
            style: TextStyle(color: accent, fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 12),
          const DailyContractsCard(collapsible: true),
          const SizedBox(height: 12),
          SegmentedButton<_VaultTier>(
            showSelectedIcon: false,
            segments: [
              for (final tier in _VaultTier.values)
                ButtonSegment(
                  value: tier,
                  label: Text(
                    tier.label,
                    style: const TextStyle(fontSize: 11),
                    textAlign: TextAlign.center,
                  ),
                ),
            ],
            selected: {_tier},
            onSelectionChanged: (value) => _selectTier(value.first),
          ),
          const SizedBox(height: 16),
          Center(
            child: ConstrainedBox(
              constraints: BoxConstraints(
                maxWidth: (MediaQuery.sizeOf(context).height * 0.36)
                    .clamp(160.0, 340.0)
                    .toDouble(),
              ),
              child: AspectRatio(
                aspectRatio: 1,
                child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: _stopRing,
              child: CustomPaint(
                painter: _VaultPainter(
                  animation: _controller,
                  angleOf: _ringAngle,
                  lockedRings: _lockedRings,
                  running: _running,
                  tolerance: _tier.tolerance,
                  targetAngle: _targetAngle,
                  accent: accent,
                ),
              ),
                ),
              ),
            ),
          ),
          const SizedBox(height: 12),
          FilledButton.icon(
            style: FilledButton.styleFrom(
              backgroundColor: accent,
              foregroundColor: Colors.black,
            ),
            onPressed: _running ? _stopRing : _start,
            icon: Icon(_running ? Icons.pan_tool_alt : Icons.play_arrow),
            label: Text(_running ? 'Stopp!' : 'Start'),
          ),
          const SizedBox(height: 8),
          Text(
            _message,
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.bodyMedium,
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: _VaultStat(
                  label: 'Streak',
                  value: '$_streak (x${_multiplier.toStringAsFixed(1)})',
                  accent: accent,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _VaultStat(
                  label: 'Run-Score',
                  value: '$_runScore',
                  accent: accent,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _VaultStat(
                  label: 'Highscore',
                  value: '${stats.highscore}',
                  accent: accent,
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            'Tresore geknackt: ${stats.totalCracks} · Beste Streak: ${stats.bestStreak}',
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.bodySmall,
          ),
        ],
      ),
    );
  }
}

class _VaultStat extends StatelessWidget {
  const _VaultStat({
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
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: Theme.of(context).textTheme.bodySmall,
          ),
          const SizedBox(height: 2),
          Text(
            value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(color: accent, fontWeight: FontWeight.w800),
          ),
        ],
      ),
    );
  }
}

class _VaultPainter extends CustomPainter {
  _VaultPainter({
    required this.animation,
    required this.angleOf,
    required this.lockedRings,
    required this.running,
    required this.tolerance,
    required this.targetAngle,
    required this.accent,
  }) : super(repaint: animation);

  final Animation<double> animation;
  final double Function(int ring, double t) angleOf;
  final int lockedRings;
  final bool running;
  final double tolerance;
  final double targetAngle;
  final Color accent;

  @override
  void paint(Canvas canvas, Size size) {
    final center = size.center(Offset.zero);
    final maxRadius = size.shortestSide / 2 - 8;
    canvas.drawCircle(
      center,
      maxRadius + 6,
      Paint()..color = PalmGridTheme.surfaceBg,
    );

    for (var ring = 0; ring < 3; ring++) {
      final radius = maxRadius - ring * (maxRadius / 4.2);
      final locked = ring < lockedRings;
      final active = running && ring == lockedRings;
      final color = locked
          ? const Color(0xFF6BFF9E)
          : (active ? accent : PalmGridTheme.borderSubtle);
      final rect = Rect.fromCircle(center: center, radius: radius);

      canvas.drawCircle(
        center,
        radius,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 10
          ..color = color.withValues(alpha: active || locked ? 0.35 : 0.2),
      );
      canvas.drawArc(
        rect,
        targetAngle - tolerance,
        tolerance * 2,
        false,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 10
          ..strokeCap = StrokeCap.round
          ..color = color,
      );

      final angle = locked || !running
          ? (locked ? targetAngle : angleOf(ring, 0))
          : angleOf(ring, animation.value);
      final marker = center + Offset(math.cos(angle), math.sin(angle)) * radius;
      canvas.drawCircle(marker, 8, Paint()..color = Colors.white);
      canvas.drawCircle(marker, 5, Paint()..color = color);
    }

    canvas.drawCircle(
      center,
      maxRadius / 6,
      Paint()
        ..color = lockedRings >= 3 ? const Color(0xFF6BFF9E) : accent,
    );
  }

  @override
  bool shouldRepaint(_VaultPainter old) =>
      old.lockedRings != lockedRings ||
      old.running != running ||
      old.tolerance != tolerance ||
      old.accent != accent ||
      old.angleOf != angleOf;
}
