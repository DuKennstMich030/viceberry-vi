import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../app.dart';
import '../providers/session_profile_provider.dart';
import '../services/vice_synth_audio.dart';
import 'home_hub_screen.dart';

enum ViceFmStation {
  flashFm,
  emotion983,
  vRock,
  fever105,
  viceWave,
}

class ViceFmTrack {
  const ViceFmTrack(this.title, this.artist, this.vibe);

  final String title;
  final String artist;
  final String vibe;
}

extension ViceFmStationX on ViceFmStation {
  List<ViceFmTrack> get playlist => switch (this) {
        ViceFmStation.flashFm => const [
            ViceFmTrack('Sunset Drive', 'Coral Static', 'Warm Synth-Pop · 118 BPM'),
            ViceFmTrack('Palm Tree Heartbeat', 'The Pastel Hours', 'Retro Gloss · 112 BPM'),
            ViceFmTrack('Ocean Ave 1986', 'Miami Mirage', 'Neon Funk · 124 BPM'),
            ViceFmTrack('Last Call, First Light', 'Lucy & The Lasers', 'Dreamy Pop · 108 BPM'),
          ],
        ViceFmStation.emotion983 => const [
            ViceFmTrack('Hold the Skyline', 'Velvet Harbor', 'Power-Ballade · 72 BPM'),
            ViceFmTrack('Tears in Turbo', 'Dana Crest', 'Soft Synth · 80 BPM'),
            ViceFmTrack('Midnight Promise', 'Heartline 84', 'Slow Burn · 68 BPM'),
            ViceFmTrack('Rain on Collins Ave', 'Silk Cassette', 'Analog Strings · 74 BPM'),
          ],
        ViceFmStation.vRock => const [
            ViceFmTrack('Burnout Boulevard', 'Iron Flamingo', 'Riff-Gewitter · 146 BPM'),
            ViceFmTrack('Dust & Chrome', 'Gator Highway', 'Southern Rock · 132 BPM'),
            ViceFmTrack('Thunder in the Everglades', 'Black Marlin', 'Stadium Rock · 138 BPM'),
            ViceFmTrack('Eleven', 'The Amp Bandits', 'Garage Punk · 160 BPM'),
          ],
        ViceFmStation.fever105 => const [
            ViceFmTrack('Glitterball Getaway', 'Disco Duchess', 'Disco-Bass · 122 BPM'),
            ViceFmTrack('Saturday Night Siren', 'Funk Patrol', 'Groove · 116 BPM'),
            ViceFmTrack('Platform Shoes', 'Mirrorball Mike', 'Strings & Clap · 120 BPM'),
            ViceFmTrack('Boogie at Gunpoint', 'Velour Gang', 'Funk-Heist · 114 BPM'),
          ],
        ViceFmStation.viceWave => const [
            ViceFmTrack('Neon Tide', 'Kairo Vektor', 'Dark Synthwave · 100 BPM'),
            ViceFmTrack('Afterglow Protocol', 'Static Lotus', 'Electro · 126 BPM'),
            ViceFmTrack('Chrome Horizon', 'Nova Pulse', 'Outrun · 132 BPM'),
            ViceFmTrack('4 AM Harbor', 'Glasswave', 'Deep Chill · 96 BPM'),
          ],
      };

  String get title => switch (this) {
        ViceFmStation.flashFm => 'Flash FM',
        ViceFmStation.emotion983 => 'Emotion 98.3',
        ViceFmStation.vRock => 'V-Rock',
        ViceFmStation.fever105 => 'Fever 105',
        ViceFmStation.viceWave => 'Vice Wave',
      };

  String get frequency => switch (this) {
        ViceFmStation.flashFm => '98.4',
        ViceFmStation.emotion983 => '98.3',
        ViceFmStation.vRock => '105.9',
        ViceFmStation.fever105 => '105.0',
        ViceFmStation.viceWave => '91.2',
      };

  String get format => switch (this) {
        ViceFmStation.flashFm => 'SUNSHINE POP',
        ViceFmStation.emotion983 => 'POWER BALLADS',
        ViceFmStation.vRock => 'PURE ROCK',
        ViceFmStation.fever105 => 'DISCO FEVER',
        ViceFmStation.viceWave => 'AFTER-HOURS ELECTRO',
      };

  String get hostLine => switch (this) {
        ViceFmStation.flashFm =>
          'Sonnenuntergang im Rückspiegel, Flash FM auf Anschlag. Bleib dran!',
        ViceFmStation.emotion983 =>
          'Atme tief durch, Leonida. Für diese Nacht gehört die Straße dir.',
        ViceFmStation.vRock =>
          'Motor an, Verstärker auf elf – hier kommt die Nacht in voller Lautstärke.',
        ViceFmStation.fever105 =>
          'Vice City, die Tanzfläche ist überall dort, wo deine Reifen landen.',
        ViceFmStation.viceWave =>
          'Zwischen Neon und Ozean: Du hörst die Frequenz der Nacht.',
      };

  Color get accent => switch (this) {
        ViceFmStation.flashFm => const Color(0xFFFF65C3),
        ViceFmStation.emotion983 => const Color(0xFFFFB2D7),
        ViceFmStation.vRock => const Color(0xFFFF6258),
        ViceFmStation.fever105 => const Color(0xFFFFD35C),
        ViceFmStation.viceWave => const Color(0xFF52E5F2),
      };
}

/// Geteilter Radio-Zustand (Sender, Track, Wiedergabe) für Vice-FM-Screen und
/// den Mini-Player im Home-Hub. Besitzt den Synth-Player.
class ViceFmController extends ChangeNotifier {
  final ViceSynthPlayer synth = ViceSynthPlayer();
  ViceFmStation _station = ViceFmStation.flashFm;
  int _trackIndex = 0;
  bool _playing = false;
  bool _disposed = false;

  ViceFmStation get station => _station;
  bool get playing => _playing;
  ViceFmTrack get currentTrack {
    final list = _station.playlist;
    return list[_trackIndex % list.length];
  }

  int get trackIndex => _trackIndex % _station.playlist.length;

  /// Radio gilt als aktiv, sobald es einmal gestartet wurde.
  bool _everStarted = false;
  bool get active => _everStarted;

  void _retune() {
    if (_playing) synth.start(_station.index, _trackIndex);
  }

  void selectStation(ViceFmStation station) {
    _station = station;
    _trackIndex = 0;
    _retune();
    notifyListeners();
  }

  void selectTrack(int index) {
    _trackIndex = index;
    _retune();
    notifyListeners();
  }

  void nextTrack() => selectTrack((trackIndex + 1) % _station.playlist.length);

  Future<void> togglePlayback() async {
    if (_playing) {
      synth.pause();
      _playing = false;
      notifyListeners();
    } else {
      _playing = true;
      _everStarted = true;
      notifyListeners();
      await synth.start(_station.index, _trackIndex);
    }
  }

  void setVolume(double value) {
    synth.setVolume(value);
    notifyListeners();
  }

  @override
  void notifyListeners() {
    if (!_disposed) super.notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    synth.dispose();
    super.dispose();
  }
}

final viceFmControllerProvider = Provider<ViceFmController>((ref) {
  final controller = ViceFmController();
  ref.onDispose(controller.dispose);
  return controller;
});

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
  ViceFmController get _fm => ref.read(viceFmControllerProvider);
  ViceFmStation get _station => _fm.station;
  int get _trackIndex => _fm.trackIndex;
  ViceSynthPlayer get _synth => _fm.synth;
  bool get _playing => _fm.playing;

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

  Future<void> _togglePlayback() {
    HapticFeedback.selectionClick();
    return _fm.togglePlayback();
  }

  Widget _buildPlayer(Color accent, bool isGerman) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: const Color(0xFF101722),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: accent.withValues(alpha: 0.45)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              FilledButton.icon(
                style: FilledButton.styleFrom(
                  backgroundColor: accent,
                  foregroundColor: Colors.black,
                ),
                onPressed: _togglePlayback,
                icon: Icon(_playing ? Icons.pause : Icons.play_arrow),
                label: Text(
                  _playing
                      ? 'Pause'
                      : (isGerman ? 'Sender abspielen' : 'Play station'),
                ),
              ),
              const SizedBox(width: 8),
              Icon(
                _synth.volume == 0 ? Icons.volume_off : Icons.volume_up,
                color: accent,
                size: 20,
              ),
              Expanded(
                child: Slider(
                  value: _synth.volume,
                  activeColor: accent,
                  onChanged: _fm.setVolume,
                ),
              ),
            ],
          ),
          if (!_synth.supported)
            Text(
              isGerman
                  ? 'Synth-Audio läuft im Web-Build. Auf diesem Gerät zeigt der Sender nur Tracklist und Visualizer.'
                  : 'Synth audio plays in the web build. On this device the station shows tracklist and visualizer only.',
              style: const TextStyle(color: Colors.white54, fontSize: 11),
            ),
        ],
      ),
    );
  }

  Widget _buildNowPlaying(
    ViceFmStation station,
    Color accent,
    bool isGerman,
  ) {
    final playlist = station.playlist;
    final current = playlist[_trackIndex % playlist.length];
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: const Color(0xFF101722),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: accent.withValues(alpha: 0.45)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.music_note, color: accent, size: 18),
              const SizedBox(width: 6),
              Text(
                isGerman ? 'AKTUELLER TRACK & PLAYLIST' : 'NOW PLAYING & PLAYLIST',
                style: TextStyle(
                  color: accent,
                  fontSize: 10,
                  fontWeight: FontWeight.w900,
                  letterSpacing: 1.1,
                ),
              ),
              const Spacer(),
              IconButton(
                tooltip: isGerman ? 'Nächster Track' : 'Next track',
                visualDensity: VisualDensity.compact,
                onPressed: () {
                  HapticFeedback.selectionClick();
                  _fm.nextTrack();
                },
                icon: Icon(Icons.skip_next, color: accent),
              ),
            ],
          ),
          Text(
            current.title,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 20,
              fontWeight: FontWeight.w900,
            ),
          ),
          Text(
            current.artist,
            style: const TextStyle(color: Colors.white70, fontSize: 13),
          ),
          const SizedBox(height: 4),
          Text(
            'Synth-Vibe: ${current.vibe}',
            style: TextStyle(color: accent, fontSize: 12, fontWeight: FontWeight.w700),
          ),
          const Divider(height: 20, color: Colors.white12),
          for (var i = 0; i < playlist.length; i++)
            InkWell(
              onTap: () {
                _fm.selectTrack(i);
              },
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 4),
                child: Row(
                  children: [
                    SizedBox(
                      width: 22,
                      child: i == _trackIndex % playlist.length
                          ? Icon(Icons.graphic_eq, size: 16, color: accent)
                          : Text(
                              '${i + 1}',
                              style: const TextStyle(color: Colors.white38),
                            ),
                    ),
                    Expanded(
                      child: Text(
                        '${playlist[i].title} · ${playlist[i].artist}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: i == _trackIndex % playlist.length
                              ? Colors.white
                              : Colors.white60,
                          fontSize: 12,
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

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: _fm,
      builder: (context, _) => _buildScreen(context),
    );
  }

  Widget _buildScreen(BuildContext context) {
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
            children: ViceFmStation.values.map((option) {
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
                  _fm.selectStation(option);
                },
              );
            }).toList(growable: false),
          ),
          const SizedBox(height: 16),
          _buildPlayer(accent, isGerman),
          const SizedBox(height: 12),
          _buildNowPlaying(station, accent, isGerman),
          const SizedBox(height: 12),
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
