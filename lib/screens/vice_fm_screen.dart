import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../app.dart';
import '../providers/session_profile_provider.dart';
import 'home_hub_screen.dart';

enum _ViceFmStation {
  flashFm,
  emotion983,
  vRock,
  fever105,
  viceWave,
}

extension on _ViceFmStation {
  String get title => switch (this) {
        _ViceFmStation.flashFm => 'Flash FM',
        _ViceFmStation.emotion983 => 'Emotion 98.3',
        _ViceFmStation.vRock => 'V-Rock',
        _ViceFmStation.fever105 => 'Fever 105',
        _ViceFmStation.viceWave => 'Vice Wave',
      };

  String get frequency => switch (this) {
        _ViceFmStation.flashFm => '98.4',
        _ViceFmStation.emotion983 => '98.3',
        _ViceFmStation.vRock => '105.9',
        _ViceFmStation.fever105 => '105.0',
        _ViceFmStation.viceWave => '91.2',
      };

  String get format => switch (this) {
        _ViceFmStation.flashFm => 'SUNSHINE POP',
        _ViceFmStation.emotion983 => 'POWER BALLADS',
        _ViceFmStation.vRock => 'PURE ROCK',
        _ViceFmStation.fever105 => 'DISCO FEVER',
        _ViceFmStation.viceWave => 'AFTER-HOURS ELECTRO',
      };

  String get hostLine => switch (this) {
        _ViceFmStation.flashFm =>
          'Sonnenuntergang im Rückspiegel, Flash FM auf Anschlag. Bleib dran!',
        _ViceFmStation.emotion983 =>
          'Atme tief durch, Leonida. Für diese Nacht gehört die Straße dir.',
        _ViceFmStation.vRock =>
          'Motor an, Verstärker auf elf – hier kommt die Nacht in voller Lautstärke.',
        _ViceFmStation.fever105 =>
          'Vice City, die Tanzfläche ist überall dort, wo deine Reifen landen.',
        _ViceFmStation.viceWave =>
          'Zwischen Neon und Ozean: Du hörst die Frequenz der Nacht.',
      };

  Color get accent => switch (this) {
        _ViceFmStation.flashFm => const Color(0xFFFF65C3),
        _ViceFmStation.emotion983 => const Color(0xFFFFB2D7),
        _ViceFmStation.vRock => const Color(0xFFFF6258),
        _ViceFmStation.fever105 => const Color(0xFFFFD35C),
        _ViceFmStation.viceWave => const Color(0xFF52E5F2),
      };
}

class ViceFmScreen extends ConsumerStatefulWidget {
  const ViceFmScreen({
    required this.onNavigate,
    super.key,
  });

  final void Function(HubAction action, {String? query}) onNavigate;

  @override
  ConsumerState<ViceFmScreen> createState() => _ViceFmScreenState();
}

class _ViceFmScreenState extends ConsumerState<ViceFmScreen>
    with SingleTickerProviderStateMixin {
  late final AnimationController _radioAnimation;
  _ViceFmStation _station = _ViceFmStation.flashFm;

  @override
  void initState() {
    super.initState();
    _radioAnimation = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2200),
    )..repeat();
  }

  @override
  void dispose() {
    _radioAnimation.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final station = _station;
    final accent = station.accent;
    final isGerman = Localizations.localeOf(context).languageCode == 'de';

    return SafeArea(
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 28),
        children: [
          Text(
            'VICE-FM RADIO',
            style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                  color: accent,
                  letterSpacing: 1.6,
                ),
          ),
          const SizedBox(height: 4),
          Text(
            isGerman
                ? 'Der Soundtrack deiner Leonida-Nacht.'
                : 'The soundtrack to your Leonida night.',
            style: Theme.of(context).textTheme.bodySmall,
          ),
          const SizedBox(height: 18),
          Container(
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
              color: const Color(0xFF101722),
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: accent.withValues(alpha: 0.6)),
              boxShadow: [
                BoxShadow(
                  color: accent.withValues(alpha: 0.16),
                  blurRadius: 24,
                ),
              ],
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Icon(Icons.graphic_eq, color: accent),
                    const SizedBox(width: 8),
                    Text(
                      isGerman ? 'LIVE · TUNER' : 'LIVE · TUNER',
                      style: TextStyle(
                        color: accent,
                        fontSize: 11,
                        fontWeight: FontWeight.w900,
                        letterSpacing: 1.8,
                      ),
                    ),
                    const Spacer(),
                    const Icon(Icons.wifi_tethering, color: Colors.white54),
                  ],
                ),
                const SizedBox(height: 12),
                Text(
                  '${station.frequency} MHz',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 44,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 2,
                    shadows: [
                      Shadow(
                        color: accent.withValues(alpha: 0.7),
                        blurRadius: 22,
                      ),
                    ],
                  ),
                ),
                Text(
                  station.title.toUpperCase(),
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: accent,
                    fontSize: 12,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 2.2,
                  ),
                ),
                const SizedBox(height: 15),
                SizedBox(
                  height: 66,
                  child: AnimatedBuilder(
                    animation: _radioAnimation,
                    builder: (context, _) => CustomPaint(
                      painter: _FrequencyBandPainter(
                        phase: _radioAnimation.value,
                        accent: accent,
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 14),
                SizedBox(
                  height: 46,
                  child: AnimatedBuilder(
                    animation: _radioAnimation,
                    builder: (context, _) {
                      return Row(
                        mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: List<Widget>.generate(25, (index) {
                          final wave = math.sin(
                            (_radioAnimation.value * math.pi * 2) +
                                (index * 0.62),
                          );
                          final height = 8 + ((wave + 1) * 15);
                          return Container(
                            width: 5,
                            height: height,
                            decoration: BoxDecoration(
                              color: accent.withValues(
                                alpha: 0.38 + ((wave + 1) * 0.25),
                              ),
                              borderRadius: BorderRadius.circular(4),
                              boxShadow: [
                                BoxShadow(
                                  color: accent.withValues(alpha: 0.3),
                                  blurRadius: 7,
                                ),
                              ],
                            ),
                          );
                        }),
                      );
                    },
                  ),
                ),
                const SizedBox(height: 12),
                Center(
                  child: Text(
                    station.format,
                    style: const TextStyle(
                      color: Colors.white60,
                      fontSize: 10,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 1.6,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 18),
          Text(
            isGerman ? 'Sender wählen' : 'Select station',
            style: Theme.of(context).textTheme.titleMedium,
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 6,
            children: _ViceFmStation.values.map((option) {
              return ChoiceChip(
                avatar: Icon(
                  option == station ? Icons.radio_button_checked : Icons.radio,
                  size: 17,
                  color: option.accent,
                ),
                label: Text(option.title),
                selected: option == station,
                onSelected: (_) {
                  HapticFeedback.selectionClick();
                  setState(() => _station = option);
                },
              );
            }).toList(growable: false),
          ),
          const SizedBox(height: 16),
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: PalmGridTheme.surfaceElevated,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: accent.withValues(alpha: 0.35)),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(Icons.mic_none, color: accent),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        isGerman ? 'ON AIR · MODERATION' : 'ON AIR · HOST',
                        style: TextStyle(
                          color: accent,
                          fontSize: 10,
                          fontWeight: FontWeight.w900,
                          letterSpacing: 1.1,
                        ),
                      ),
                      const SizedBox(height: 5),
                      Text(
                        station.hostLine,
                        style: Theme.of(context).textTheme.bodyMedium,
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 18),
          FilledButton.icon(
            style: FilledButton.styleFrom(
              backgroundColor: accent,
              foregroundColor: Colors.black,
              padding: const EdgeInsets.symmetric(vertical: 14),
            ),
            onPressed: () {
              ref
                  .read(sessionProfileProvider.notifier)
                  .setOledHudEnabled(true);
              widget.onNavigate(HubAction.oledHud);
            },
            icon: const Icon(Icons.hourglass_bottom),
            label: Text(
              isGerman
                  ? 'In den OLED-Tischmodus wechseln'
                  : 'Switch to OLED table mode',
            ),
          ),
        ],
      ),
    );
  }
}

class _FrequencyBandPainter extends CustomPainter {
  const _FrequencyBandPainter({
    required this.phase,
    required this.accent,
  });

  final double phase;
  final Color accent;

  @override
  void paint(Canvas canvas, Size size) {
    final baseline = size.height * 0.72;
    final linePaint = Paint()
      ..color = accent.withValues(alpha: 0.32)
      ..strokeWidth = 1;
    canvas.drawLine(Offset(0, baseline), Offset(size.width, baseline), linePaint);

    for (var tick = 0; tick <= 40; tick++) {
      final x = size.width * tick / 40;
      final major = tick % 5 == 0;
      canvas.drawLine(
        Offset(x, baseline - (major ? 15 : 7)),
        Offset(x, baseline + 2),
        linePaint..strokeWidth = major ? 1.4 : 0.8,
      );
    }

    final needleX = size.width * (0.12 + (phase * 0.76));
    final needlePaint = Paint()
      ..color = accent
      ..strokeWidth = 2.2
      ..strokeCap = StrokeCap.round
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 4);
    canvas.drawLine(
      Offset(needleX, 2),
      Offset(needleX, baseline + 4),
      needlePaint,
    );
    canvas.drawCircle(Offset(needleX, baseline), 4, Paint()..color = accent);
  }

  @override
  bool shouldRepaint(covariant _FrequencyBandPainter oldDelegate) =>
      oldDelegate.phase != phase || oldDelegate.accent != accent;
}
