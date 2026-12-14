import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../app.dart';
import '../config/app_config.dart';
import '../providers/session_profile_provider.dart';
import '../providers/vice_cash_provider.dart';
import '../services/ifruit_feedback_service.dart';
import '../widgets/vehicle_blueprint_painter.dart';
import 'shooting_range_screen.dart';

enum WeaponClass {
  pistol('Pistolen'),
  smg('MPs'),
  assault('Sturmgewehre'),
  sniper('Scharfschützen'),
  heavy('Schwere Waffen');

  const WeaponClass(this.label);

  final String label;
}

enum _Shape {
  pistol,
  revolver,
  smg,
  smgLong,
  rifle,
  rifleCurved,
  sniper,
  grenade,
  minigun,
  rocket,
}

class _Weapon {
  const _Weapon(
    this.id,
    this.name,
    this.weaponClass,
    this.shape,
    this.price,
    this.damage,
    this.rate,
    this.accuracy,
    this.range,
  );

  final String id;
  final String name;
  final WeaponClass weaponClass;
  final _Shape shape;
  final int price;
  final int damage;
  final int rate;
  final int accuracy;
  final int range;
}

const List<_Weapon> _weapons = <_Weapon>[
  _Weapon('marshal45', 'Marshal .45 Pistole', WeaponClass.pistol, _Shape.pistol, 2500, 34, 48, 62, 30),
  _Weapon('vicemagnum', 'Vice Magnum .357', WeaponClass.pistol, _Shape.revolver, 9500, 66, 22, 70, 42),
  _Weapon('cobrasmg', 'Cobra Micro-SMG', WeaponClass.smg, _Shape.smg, 7500, 28, 90, 40, 26),
  _Weapon('palmsmg', 'Palm Beach Assault-SMG', WeaponClass.smg, _Shape.smgLong, 14000, 38, 78, 55, 36),
  _Weapon('sunrisecarbine', 'Carbine Sunrise', WeaponClass.assault, _Shape.rifle, 27000, 52, 70, 68, 62),
  _Weapon('kalashklassik', 'Kalash Klassik', WeaponClass.assault, _Shape.rifleCurved, 22000, 62, 62, 52, 55),
  _Weapon('pelicanmarksman', 'Pelican Marksman', WeaponClass.sniper, _Shape.sniper, 48000, 92, 12, 96, 98),
  _Weapon('boomstick', 'Granatwerfer Boomstick', WeaponClass.heavy, _Shape.grenade, 95000, 88, 10, 48, 60),
  _Weapon('hurricanegun', 'Minigun Hurricane', WeaponClass.heavy, _Shape.minigun, 250000, 40, 100, 34, 58),
  _Weapon('neonrocket', 'RPG Neon Rocket', WeaponClass.heavy, _Shape.rocket, 180000, 100, 6, 56, 80),
];

const Map<String, int> _attachmentPrices = <String, int>{
  'silencer': 1500,
  'magazine': 800,
  'scope': 1200,
};

class _SilhouettePainter extends CustomPainter {
  const _SilhouettePainter({
    required this.shape,
    required this.color,
    required this.silencer,
    required this.magazine,
    required this.scope,
  });

  final _Shape shape;
  final Color color;
  final bool silencer;
  final bool magazine;
  final bool scope;

  Path _poly(List<Offset> pts) {
    final path = Path()..moveTo(pts.first.dx, pts.first.dy);
    for (final p in pts.skip(1)) {
      path.lineTo(p.dx, p.dy);
    }
    return path..close();
  }

  Path _rect(double l, double t, double w, double h) =>
      Path()..addRRect(RRect.fromLTRBR(l, t, l + w, t + h, const Radius.circular(1.5)));

  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawRect(
      Offset.zero & size,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: <Color>[const Color(0xFF07111C), color.withValues(alpha: 0.16)],
        ).createShader(Offset.zero & size),
    );
    final grid = Paint()
      ..strokeWidth = 0.6
      ..color = color.withValues(alpha: 0.12);
    for (var x = 0.0; x <= size.width; x += 16) {
      canvas.drawLine(Offset(x, 0), Offset(x, size.height), grid);
    }
    for (var y = 0.0; y <= size.height; y += 16) {
      canvas.drawLine(Offset(0, y), Offset(size.width, y), grid);
    }

    final scale = math.min(size.width / 200, size.height / 80) * 0.92;
    canvas.save();
    canvas.translate((size.width - 200 * scale) / 2, (size.height - 80 * scale) / 2);
    canvas.scale(scale);

    void neon(Path p, {bool fill = true, double w = 1.8}) =>
        paintNeonPath(canvas, p, color, fill: fill, width: w);

    // Anker für Aufsätze: Mündung, Magazin, Zielfernrohr-Position.
    late final Offset muzzle;
    late final Offset magazinePos;
    late final Offset scopePos;

    switch (shape) {
      case _Shape.pistol:
        neon(_poly(const <Offset>[Offset(60, 26), Offset(142, 26), Offset(142, 40), Offset(108, 40), Offset(100, 62), Offset(84, 62), Offset(88, 40), Offset(60, 40)]));
        neon(_rect(94, 40, 10, 5), fill: false, w: 1.1);
        muzzle = const Offset(142, 33);
        magazinePos = const Offset(86, 62);
        scopePos = const Offset(80, 26);
      case _Shape.revolver:
        neon(_poly(const <Offset>[Offset(52, 28), Offset(146, 28), Offset(146, 38), Offset(100, 38), Offset(94, 66), Offset(74, 66), Offset(74, 40), Offset(52, 40)]));
        neon(Path()..addOval(Rect.fromCenter(center: const Offset(96, 33), width: 24, height: 18)), w: 1.2);
        muzzle = const Offset(146, 33);
        magazinePos = const Offset(84, 66);
        scopePos = const Offset(90, 28);
      case _Shape.smg:
        neon(_poly(const <Offset>[Offset(40, 30), Offset(150, 30), Offset(150, 40), Offset(108, 42), Offset(100, 64), Offset(86, 64), Offset(88, 42), Offset(70, 42), Offset(56, 52), Offset(40, 48)]));
        neon(_rect(110, 42, 8, 20), fill: false, w: 1.1);
        muzzle = const Offset(150, 35);
        magazinePos = const Offset(112, 62);
        scopePos = const Offset(90, 30);
      case _Shape.smgLong:
        neon(_poly(const <Offset>[Offset(24, 34), Offset(56, 28), Offset(160, 28), Offset(160, 38), Offset(112, 40), Offset(104, 60), Offset(88, 60), Offset(92, 42), Offset(60, 44), Offset(24, 48)]));
        neon(_rect(118, 40, 9, 26), fill: false, w: 1.1);
        muzzle = const Offset(160, 33);
        magazinePos = const Offset(120, 66);
        scopePos = const Offset(80, 28);
      case _Shape.rifle:
        neon(_poly(const <Offset>[Offset(14, 36), Offset(48, 30), Offset(90, 30), Offset(176, 32), Offset(176, 38), Offset(100, 40), Offset(92, 62), Offset(76, 62), Offset(80, 42), Offset(48, 46), Offset(14, 52)]));
        neon(_rect(104, 40, 10, 22), fill: false, w: 1.1);
        muzzle = const Offset(176, 35);
        magazinePos = const Offset(109, 62);
        scopePos = const Offset(100, 30);
      case _Shape.rifleCurved:
        neon(_poly(const <Offset>[Offset(12, 38), Offset(50, 32), Offset(92, 32), Offset(180, 34), Offset(180, 40), Offset(100, 42), Offset(80, 44), Offset(50, 48), Offset(12, 54)]));
        final mag = Path()
          ..moveTo(98, 42)
          ..quadraticBezierTo(118, 54, 106, 70)
          ..lineTo(94, 68)
          ..quadraticBezierTo(100, 56, 90, 42)
          ..close();
        neon(mag, w: 1.3);
        muzzle = const Offset(180, 37);
        magazinePos = const Offset(100, 69);
        scopePos = const Offset(100, 32);
      case _Shape.sniper:
        neon(_poly(const <Offset>[Offset(8, 40), Offset(40, 34), Offset(120, 34), Offset(192, 36), Offset(192, 41), Offset(120, 42), Offset(60, 48), Offset(8, 54)]));
        neon(_poly(const <Offset>[Offset(130, 41), Offset(120, 60), Offset(112, 60), Offset(116, 42)]), fill: false, w: 1.2);
        neon(_poly(const <Offset>[Offset(150, 41), Offset(160, 60)]), fill: false, w: 1.2);
        neon(_rect(70, 22, 54, 8), w: 1.4);
        neon(Path()..addOval(Rect.fromCenter(center: const Offset(70, 26), width: 8, height: 10)), fill: false, w: 1.2);
        muzzle = const Offset(192, 38);
        magazinePos = const Offset(118, 60);
        scopePos = const Offset(97, 22);
      case _Shape.grenade:
        neon(_poly(const <Offset>[Offset(20, 38), Offset(60, 32), Offset(120, 32), Offset(120, 24), Offset(176, 24), Offset(176, 52), Offset(120, 52), Offset(110, 46), Offset(70, 48), Offset(20, 54)]));
        neon(Path()..addOval(Rect.fromCenter(center: const Offset(96, 36), width: 30, height: 22)), w: 1.2);
        neon(_poly(const <Offset>[Offset(70, 48), Offset(64, 68), Offset(50, 68), Offset(54, 48)]), fill: false, w: 1.2);
        muzzle = const Offset(176, 38);
        magazinePos = const Offset(58, 68);
        scopePos = const Offset(90, 25);
      case _Shape.minigun:
        for (var i = 0; i < 4; i++) {
          neon(_rect(70, 26 + i * 7.0, 108, 4), w: 1.2);
        }
        neon(Path()..addOval(Rect.fromCenter(center: const Offset(64, 40), width: 30, height: 36)));
        neon(_rect(178, 24, 6, 32), w: 1.2);
        neon(_poly(const <Offset>[Offset(44, 52), Offset(34, 70), Offset(52, 70), Offset(60, 54)]), fill: false);
        muzzle = const Offset(184, 40);
        magazinePos = const Offset(43, 70);
        scopePos = const Offset(110, 26);
      case _Shape.rocket:
        neon(_rect(30, 28, 130, 22), w: 1.6);
        neon(_poly(const <Offset>[Offset(160, 26), Offset(178, 20), Offset(178, 58), Offset(160, 52)]));
        neon(_poly(const <Offset>[Offset(10, 30), Offset(30, 30), Offset(30, 48), Offset(10, 54)]), fill: false);
        neon(_poly(const <Offset>[Offset(100, 50), Offset(96, 70), Offset(84, 70), Offset(86, 50)]), fill: false, w: 1.2);
        neon(_poly(const <Offset>[Offset(172, 22), Offset(196, 38), Offset(172, 54)]), w: 1.4);
        muzzle = const Offset(178, 39);
        magazinePos = const Offset(90, 70);
        scopePos = const Offset(80, 28);
    }

    if (silencer) {
      neon(_rect(muzzle.dx, muzzle.dy - 4, 24, 8), w: 1.4);
    }
    if (magazine) {
      neon(_rect(magazinePos.dx - 2, magazinePos.dy - 2, 12, 14), w: 1.4);
    }
    if (scope) {
      neon(_rect(scopePos.dx - 12, scopePos.dy - 9, 26, 6), w: 1.4);
      neon(_poly(<Offset>[Offset(scopePos.dx - 6, scopePos.dy - 3), Offset(scopePos.dx - 6, scopePos.dy)]), fill: false, w: 1.2);
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _SilhouettePainter old) =>
      old.shape != shape ||
      old.color != color ||
      old.silencer != silencer ||
      old.magazine != magazine ||
      old.scope != scope;
}

/// Name und Klasse aller Waffen (für die Taktik-Suche).
List<({String name, String detail})> get weaponSearchEntries => [
      for (final w in _weapons) (name: w.name, detail: w.weaponClass.label),
    ];

class AmmuNationScreen extends ConsumerStatefulWidget {
  const AmmuNationScreen({super.key});

  @override
  ConsumerState<AmmuNationScreen> createState() => _AmmuNationScreenState();
}

class _AmmuNationScreenState extends ConsumerState<AmmuNationScreen> {
  WeaponClass? _filter;
  final Map<String, Set<String>> _attachments = <String, Set<String>>{};

  Set<String> _on(String id) => _attachments[id] ?? const <String>{};

  int _price(_Weapon weapon) =>
      weapon.price +
      _on(weapon.id).fold<int>(0, (sum, a) => sum + (_attachmentPrices[a] ?? 0));

  int _stat(_Weapon w, int base, String stat) {
    final on = _on(w.id);
    var value = base;
    if (on.contains('silencer')) {
      value += switch (stat) { 'damage' => -3, 'accuracy' => 5, 'range' => -3, _ => 0 };
    }
    if (on.contains('magazine')) {
      value += stat == 'rate' ? 6 : 0;
    }
    if (on.contains('scope')) {
      value += switch (stat) { 'accuracy' => 10, 'range' => 12, _ => 0 };
    }
    return value.clamp(0, 100);
  }

  Future<void> _buy(_Weapon weapon) async {
    final feedback = ref.read(iFruitFeedbackProvider);
    final ok = await ref
        .read(viceCashProvider.notifier)
        .buyWeapon(weapon.id, _price(weapon));
    if (!mounted) return;
    if (ok) {
      feedback.success();
    } else {
      feedback.failure();
    }
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          ok
              ? '${weapon.name} liegt jetzt in deinem Arsenal.'
              : 'Nicht genug Crew-Guthaben für ${weapon.name}.',
        ),
      ),
    );
  }

  void _openRange(_Weapon weapon) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        fullscreenDialog: true,
        builder: (_) => ShootingRangeScreen(
          weaponName: weapon.name,
          damage: _stat(weapon, weapon.damage, 'damage'),
          rate: _stat(weapon, weapon.rate, 'rate'),
          accuracy: _stat(weapon, weapon.accuracy, 'accuracy'),
        ),
      ),
    );
  }

  Widget _bar(String label, int value, Color color) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: Row(
        children: [
          SizedBox(
            width: 92,
            child: Text(label, style: Theme.of(context).textTheme.bodySmall),
          ),
          Expanded(
            child: ClipRRect(
              borderRadius: BorderRadius.circular(3),
              child: LinearProgressIndicator(
                value: value / 100,
                minHeight: 6,
                color: color,
                backgroundColor: Colors.white12,
              ),
            ),
          ),
          SizedBox(
            width: 30,
            child: Text(
              '$value',
              textAlign: TextAlign.end,
              style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w700),
            ),
          ),
        ],
      ),
    );
  }

  Widget _attachmentChip(_Weapon weapon, String key, String label, IconData icon) {
    final selected = _on(weapon.id).contains(key);
    return FilterChip(
      visualDensity: VisualDensity.compact,
      avatar: Icon(icon, size: 14),
      label: Text(
        '$label +${formatViceCash(_attachmentPrices[key] ?? 0)}',
        style: const TextStyle(fontSize: 11),
      ),
      selected: selected,
      onSelected: ref.read(viceCashProvider).ownsWeapon(weapon.id)
          ? null
          : (value) => setState(() {
                final next = <String>{..._on(weapon.id)};
                value ? next.add(key) : next.remove(key);
                _attachments[weapon.id] = next;
              }),
    );
  }

  @override
  Widget build(BuildContext context) {
    final accent = Color(
      ref.watch(sessionProfileProvider).hubAccentTheme.colorValue,
    );
    final cash = ref.watch(viceCashProvider);
    final visible = _weapons
        .where((w) => _filter == null || w.weaponClass == _filter)
        .toList(growable: false);

    return SafeArea(
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 48),
        children: [
          Wrap(
            spacing: 12,
            runSpacing: 6,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.gps_fixed, color: accent),
                  const SizedBox(width: 8),
                  Text(
                    'Ammu-Nation Arsenal',
                    style: Theme.of(context).textTheme.titleLarge?.copyWith(
                          color: accent,
                          fontWeight: FontWeight.w900,
                        ),
                  ),
                ],
              ),
              Text(
                'Crew-Guthaben ${formatViceCash(cash.balance)} · Arsenal ${cash.arsenal.length}/$arsenalSize',
                style: Theme.of(context).textTheme.bodySmall,
              ),
            ],
          ),
          const SizedBox(height: 10),
          if (AppConfig.enablePlayableMinigames) ...[
            SizedBox(
              width: double.infinity,
              child: FilledButton.icon(
                style: FilledButton.styleFrom(
                  backgroundColor: const Color(0xFFFF2D95),
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  textStyle: const TextStyle(fontWeight: FontWeight.w900),
                ),
                onPressed: () => _openRange(_weapons.first),
                icon: const Icon(Icons.gps_fixed),
                label: const Text('Schießstand-Challenge starten (30 s)'),
              ),
            ),
            const SizedBox(height: 10),
          ],
          Wrap(
            spacing: 6,
            runSpacing: 4,
            children: [
              ChoiceChip(
                label: const Text('Alle'),
                selected: _filter == null,
                onSelected: (_) => setState(() => _filter = null),
              ),
              for (final weaponClass in WeaponClass.values)
                ChoiceChip(
                  label: Text(weaponClass.label),
                  selected: _filter == weaponClass,
                  onSelected: (_) => setState(() => _filter = weaponClass),
                ),
            ],
          ),
          const SizedBox(height: 12),
          for (final weapon in visible)
            Card(
              color: PalmGridTheme.surfaceBg,
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    ClipRRect(
                      borderRadius: BorderRadius.circular(10),
                      child: SizedBox(
                        height: 96,
                        width: double.infinity,
                        child: CustomPaint(
                          painter: _SilhouettePainter(
                            shape: weapon.shape,
                            color: accent,
                            silencer: _on(weapon.id).contains('silencer'),
                            magazine: _on(weapon.id).contains('magazine'),
                            scope: _on(weapon.id).contains('scope'),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            weapon.name,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: Theme.of(context).textTheme.titleMedium,
                          ),
                        ),
                        if (AppConfig.enablePlayableMinigames &&
                            cash.ownsWeapon(weapon.id))
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 3,
                            ),
                            decoration: BoxDecoration(
                              color: const Color(0xFF6BFF9E),
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: const Text(
                              'Im Besitz',
                              style: TextStyle(
                                color: Colors.black,
                                fontSize: 11,
                                fontWeight: FontWeight.w900,
                              ),
                            ),
                          ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text(
                      weapon.weaponClass.label,
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                    const SizedBox(height: 8),
                    _bar('Schaden', _stat(weapon, weapon.damage, 'damage'), accent),
                    _bar('Feuerrate', _stat(weapon, weapon.rate, 'rate'), accent),
                    _bar('Präzision', _stat(weapon, weapon.accuracy, 'accuracy'), accent),
                    _bar('Reichweite', _stat(weapon, weapon.range, 'range'), accent),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 6,
                      runSpacing: 0,
                      children: [
                        _attachmentChip(weapon, 'silencer', 'Schalldämpfer', Icons.volume_off),
                        _attachmentChip(weapon, 'magazine', 'Großes Magazin', Icons.view_column),
                        _attachmentChip(weapon, 'scope', 'Reflexvisier', Icons.center_focus_strong),
                      ],
                    ),
                    const SizedBox(height: 8),
                    if (!cash.ownsWeapon(weapon.id))
                      SizedBox(
                        width: double.infinity,
                        child: FilledButton.icon(
                          style: FilledButton.styleFrom(
                            backgroundColor: const Color(0xFF6BFF9E),
                            foregroundColor: Colors.black,
                          ),
                          onPressed: () => _buy(weapon),
                          icon: const Icon(Icons.shopping_cart_checkout, size: 18),
                          label: FittedBox(
                            fit: BoxFit.scaleDown,
                            child: Text('Kaufen · ${formatViceCash(_price(weapon))}'),
                          ),
                        ),
                      ),
                    if (cash.ownsWeapon(weapon.id))
                      SizedBox(
                        width: double.infinity,
                        child: FilledButton.tonalIcon(
                          onPressed: () => _openRange(weapon),
                          icon: const Icon(Icons.track_changes, size: 18),
                          label: const FittedBox(
                            fit: BoxFit.scaleDown,
                            child: Text('Schießstand-Challenge · 30 s'),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }
}
