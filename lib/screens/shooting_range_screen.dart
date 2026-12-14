import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../app.dart';
import '../providers/vice_cash_provider.dart';

/// Dauer einer Schießstand-Runde.
const int kRangeDurationMs = 30000;
const int _tickMs = 40;
const int _targetLifeMs = 1700;
const int _maxPayout = 40000;

/// Ammu-Nation Schießstand-Challenge: 30 Sekunden Reaktions-Mini-Game.
///
/// Schaden bestimmt Punkte pro Treffer und Treffer pro Ziel, die Feuerrate
/// bestimmt Schussabstand, Magazingröße und Nachladezeit, die Präzision die
/// Trefferzone. Die Punkte werden am Ende als Crew-Guthaben ausgezahlt.
class ShootingRangeScreen extends ConsumerStatefulWidget {
  const ShootingRangeScreen({
    required this.weaponName,
    required this.damage,
    required this.rate,
    required this.accuracy,
    super.key,
  });

  final String weaponName;
  final int damage;
  final int rate;
  final int accuracy;

  @override
  ConsumerState<ShootingRangeScreen> createState() =>
      _ShootingRangeScreenState();
}

class _ShootingRangeScreenState extends ConsumerState<ShootingRangeScreen> {
  final math.Random _random = math.Random();
  Timer? _timer;
  Size _area = Size.zero;

  bool _playing = false;
  bool _finished = false;
  int _msLeft = kRangeDurationMs;
  int _score = 0;
  int _kills = 0;
  int _shots = 0;
  int _hits = 0;
  int _ammo = 0;
  int _reloadLeft = 0;
  int _cooldownLeft = 0;
  int _payout = 0;

  double _fx = 0.5;
  double _fy = 0.5;
  int _targetLife = _targetLifeMs;
  int _targetHitsLeft = 1;

  int get _perHit => (5 + widget.damage * 0.5).round();
  int get _hitsNeeded => (100 / math.max(widget.damage, 1)).ceil();
  int get _cooldownMs => (720 - widget.rate * 5.5).round().clamp(150, 720);
  int get _magSize => 4 + widget.rate ~/ 10;
  int get _reloadMs =>
      (1900 - widget.rate * 6 + widget.damage * 4).round().clamp(700, 2600);
  double get _hitRadius => 30 + widget.accuracy * 0.22;

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  void _spawn() {
    _fx = 0.12 + _random.nextDouble() * 0.76;
    _fy = 0.12 + _random.nextDouble() * 0.76;
    _targetLife = _targetLifeMs;
    _targetHitsLeft = _hitsNeeded;
  }

  void _start() {
    _timer?.cancel();
    setState(() {
      _playing = true;
      _finished = false;
      _msLeft = kRangeDurationMs;
      _score = 0;
      _kills = 0;
      _shots = 0;
      _hits = 0;
      _ammo = _magSize;
      _reloadLeft = 0;
      _cooldownLeft = 0;
      _payout = 0;
      _spawn();
    });
    _timer = Timer.periodic(const Duration(milliseconds: _tickMs), (_) => _tick());
  }

  void _tick() {
    if (!mounted || !_playing) return;
    var finished = false;
    setState(() {
      _msLeft -= _tickMs;
      if (_cooldownLeft > 0) _cooldownLeft -= _tickMs;
      if (_reloadLeft > 0) {
        _reloadLeft -= _tickMs;
        if (_reloadLeft <= 0) {
          _reloadLeft = 0;
          _ammo = _magSize;
        }
      }
      _targetLife -= _tickMs;
      if (_targetLife <= 0) _spawn();
      if (_msLeft <= 0) {
        _msLeft = 0;
        finished = true;
      }
    });
    if (finished) unawaited(_finish());
  }

  Future<void> _finish() async {
    _timer?.cancel();
    final payout = (_score * 5).clamp(0, _maxPayout).toInt();
    setState(() {
      _playing = false;
      _finished = true;
      _payout = payout;
    });
    if (payout > 0) {
      await ref.read(viceCashProvider.notifier).deposit(payout);
    }
    HapticFeedback.mediumImpact();
  }

  void _fire(Offset position) {
    if (!_playing || _reloadLeft > 0 || _cooldownLeft > 0) return;
    final center = Offset(_fx * _area.width, _fy * _area.height);
    final distance = (position - center).distance;
    setState(() {
      _ammo -= 1;
      _shots += 1;
      _cooldownLeft = _cooldownMs;
      if (distance <= _hitRadius) {
        _hits += 1;
        final bullseye = distance <= _hitRadius * 0.35;
        _score += _perHit * (bullseye ? 2 : 1);
        _targetHitsLeft -= 1;
        if (_targetHitsLeft <= 0) {
          _kills += 1;
          _score += 25;
          _spawn();
        }
      }
      if (_ammo <= 0) _reloadLeft = _reloadMs;
    });
    HapticFeedback.selectionClick();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    const accent = Color(0xFF6BFF9E);
    final accuracyPct = _shots == 0 ? 0 : (_hits * 100 / _shots).round();

    return Scaffold(
      backgroundColor: PalmGridTheme.scaffoldBg,
      appBar: AppBar(
        title: const Text(
          'Schießstand-Challenge',
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
      ),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                widget.weaponName,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: theme.textTheme.titleMedium?.copyWith(color: accent),
              ),
              const SizedBox(height: 6),
              Wrap(
                spacing: 8,
                runSpacing: 4,
                children: [
                  _chip(Icons.timer_outlined, '${(_msLeft / 1000).ceil()} s'),
                  _chip(Icons.star_outline, '$_score Punkte'),
                  _chip(
                    Icons.circle_outlined,
                    _reloadLeft > 0
                        ? 'Nachladen ${(_reloadLeft / 1000).toStringAsFixed(1).replaceAll('.', ',')} s'
                        : 'Munition $_ammo/$_magSize',
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Expanded(
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(16),
                  child: LayoutBuilder(
                    builder: (context, constraints) {
                      _area = constraints.biggest;
                      final r = _hitRadius;
                      return GestureDetector(
                        behavior: HitTestBehavior.opaque,
                        onTapDown: (d) => _fire(d.localPosition),
                        child: Stack(
                          children: [
                            Positioned.fill(
                              child: DecoratedBox(
                                decoration: BoxDecoration(
                                  color: const Color(0xFF101A24),
                                  border: Border.all(
                                    color: PalmGridTheme.borderSubtle,
                                  ),
                                  borderRadius: BorderRadius.circular(16),
                                ),
                              ),
                            ),
                            if (_playing)
                              Positioned(
                                left: _fx * _area.width - r,
                                top: _fy * _area.height - r,
                                width: r * 2,
                                height: r * 2,
                                child: IgnorePointer(
                                  child: _TargetDot(
                                    life: _targetLife / _targetLifeMs,
                                    hitsLeft: _targetHitsLeft,
                                    hitsNeeded: _hitsNeeded,
                                  ),
                                ),
                              ),
                            if (!_playing) _overlay(theme, accent, accuracyPct),
                          ],
                        ),
                      );
                    },
                  ),
                ),
              ),
              const SizedBox(height: 8),
              Text(
                'Tippe auf die Zielscheibe. Schaden: ${widget.damage} · '
                'Feuerrate: ${widget.rate} · Präzision: ${widget.accuracy}',
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: theme.textTheme.bodySmall,
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _chip(IconData icon, String label) {
    return Chip(
      avatar: Icon(icon, size: 16),
      label: Text(label, maxLines: 1, overflow: TextOverflow.ellipsis),
      visualDensity: VisualDensity.compact,
    );
  }

  Widget _overlay(ThemeData theme, Color accent, int accuracyPct) {
    return Positioned.fill(
      child: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                _finished ? 'Runde beendet' : 'Bereit?',
                style: theme.textTheme.headlineSmall?.copyWith(color: accent),
              ),
              const SizedBox(height: 8),
              Text(
                _finished
                    ? '$_score Punkte · $_kills Ziele · $_hits/$_shots Treffer '
                        '($accuracyPct %)\nAuszahlung: ${formatViceCash(_payout)}'
                    : '30 Sekunden. Schaden und Feuerrate deiner Waffe '
                        'bestimmen Punkte und Nachladezeit – Crew-Guthaben als Preis.',
                textAlign: TextAlign.center,
                style: theme.textTheme.bodyMedium,
              ),
              const SizedBox(height: 14),
              FilledButton.icon(
                style: FilledButton.styleFrom(
                  backgroundColor: accent,
                  foregroundColor: Colors.black,
                ),
                onPressed: _start,
                icon: const Icon(Icons.play_arrow),
                label: Text(_finished ? 'Nochmal' : 'Start'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _TargetDot extends StatelessWidget {
  const _TargetDot({
    required this.life,
    required this.hitsLeft,
    required this.hitsNeeded,
  });

  final double life;
  final int hitsLeft;
  final int hitsNeeded;

  @override
  Widget build(BuildContext context) {
    final health = hitsNeeded <= 0 ? 1.0 : hitsLeft / hitsNeeded;
    final color = Color.lerp(
      const Color(0xFF6BFF9E),
      PalmGridTheme.coralAccent,
      1 - life.clamp(0.0, 1.0),
    )!;
    return DecoratedBox(
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: color.withValues(alpha: 0.22 + 0.3 * health),
        border: Border.all(color: color, width: 3),
      ),
      child: Center(
        child: FractionallySizedBox(
          widthFactor: 0.35,
          heightFactor: 0.35,
          child: DecoratedBox(
            decoration: BoxDecoration(shape: BoxShape.circle, color: color),
          ),
        ),
      ),
    );
  }
}
