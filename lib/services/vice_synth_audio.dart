import 'dart:math' as math;
import 'dart:typed_data';

import 'vice_synth_backend.dart';
import 'vice_synth_backend_stub.dart'
    if (dart.library.html) 'vice_synth_backend_web.dart';

const int _sampleRate = 22050;
const int _bars = 8;

enum _Wave { saw, square, triangle, sine }

class _SynthStyle {
  const _SynthStyle({
    required this.bpm,
    required this.root,
    required this.progression,
    required this.arp,
    required this.arpWave,
    required this.stepsPerBeat,
    required this.discoBass,
    required this.rockDrums,
    required this.drive,
  });

  final double bpm;

  /// MIDI-Grundton der Tonart.
  final int root;

  /// (Halbtöne über dem Grundton, ist Moll)
  final List<(int, bool)> progression;
  final List<int> arp;
  final _Wave arpWave;
  final int stepsPerBeat;
  final bool discoBass;
  final bool rockDrums;
  final double drive;
}

// Reihenfolge entspricht dem Sender-Enum im Vice-FM-Screen:
// Flash FM, Emotion 98.3, V-Rock, Fever 105, Vice Wave.
const List<_SynthStyle> _styles = <_SynthStyle>[
  _SynthStyle(
    bpm: 118,
    root: 57,
    progression: <(int, bool)>[(0, true), (8, false), (3, false), (10, false)],
    arp: <int>[0, 1, 2, 3, 2, 1, 0, 1, 2, 3, 4, 3, 2, 1, 2, 1],
    arpWave: _Wave.saw,
    stepsPerBeat: 4,
    discoBass: false,
    rockDrums: false,
    drive: 1.6,
  ),
  _SynthStyle(
    bpm: 84,
    root: 62,
    progression: <(int, bool)>[(0, true), (8, false), (3, false), (10, false)],
    arp: <int>[0, 1, 2, 3, 2, 1],
    arpWave: _Wave.triangle,
    stepsPerBeat: 2,
    discoBass: false,
    rockDrums: false,
    drive: 1.0,
  ),
  _SynthStyle(
    bpm: 138,
    root: 52,
    progression: <(int, bool)>[(0, true), (8, false), (10, false), (7, true)],
    arp: <int>[0, 0, 2, 0, 0, 2, 3, 2],
    arpWave: _Wave.square,
    stepsPerBeat: 2,
    discoBass: false,
    rockDrums: true,
    drive: 3.2,
  ),
  _SynthStyle(
    bpm: 100,
    root: 55,
    progression: <(int, bool)>[(0, true), (8, false), (3, false), (10, false)],
    arp: <int>[0, 2, 1, 3, 0, 2, 1, 3],
    arpWave: _Wave.square,
    stepsPerBeat: 2,
    discoBass: true,
    rockDrums: false,
    drive: 1.3,
  ),
  _SynthStyle(
    bpm: 108,
    root: 61,
    progression: <(int, bool)>[(0, true), (8, false), (3, false), (10, false)],
    arp: <int>[0, 1, 2, 1, 3, 2, 1, 2, 0, 1, 2, 3, 4, 3, 2, 1],
    arpWave: _Wave.square,
    stepsPerBeat: 4,
    discoBass: false,
    rockDrums: false,
    drive: 1.8,
  ),
];

double _hz(int midi) => 440.0 * math.pow(2.0, (midi - 69) / 12.0);

double _osc(_Wave wave, double phase) {
  switch (wave) {
    case _Wave.saw:
      return 2 * phase - 1;
    case _Wave.square:
      return phase < 0.5 ? 0.8 : -0.8;
    case _Wave.triangle:
      return 4 * (phase - 0.5).abs() - 1;
    case _Wave.sine:
      return math.sin(2 * math.pi * phase);
  }
}

void _tone(
  Float64List buf,
  double start,
  double dur,
  double hz,
  double amp,
  _Wave wave, {
  double decay = 5,
  double attack = 0.004,
  double detune = 0,
}) {
  final first = (start * _sampleRate).round();
  final count = (dur * _sampleRate).round();
  for (var i = 0; i < count; i++) {
    final idx = first + i;
    if (idx >= buf.length) break;
    final t = i / _sampleRate;
    var env = (t < attack ? t / attack : 1.0) * math.exp(-decay * t);
    final tail = dur - t;
    if (tail < 0.01) env *= tail / 0.01;
    var sample = _osc(wave, (hz * t) % 1.0);
    if (detune != 0) {
      sample = (sample + _osc(wave, (hz * (1 + detune) * t) % 1.0)) / 2;
    }
    buf[idx] += sample * env * amp;
  }
}

void _kick(Float64List buf, double start, double amp) {
  final first = (start * _sampleRate).round();
  final count = (0.22 * _sampleRate).round();
  for (var i = 0; i < count; i++) {
    final idx = first + i;
    if (idx >= buf.length) break;
    final t = i / _sampleRate;
    final phase = 45 * t + 75 * 0.05 * (1 - math.exp(-t / 0.05));
    buf[idx] += math.sin(2 * math.pi * phase) * math.exp(-t * 14) * amp;
  }
}

void _noiseHit(
  Float64List buf,
  math.Random rnd,
  double start,
  double length,
  double amp,
  double decay, {
  bool bright = false,
}) {
  final first = (start * _sampleRate).round();
  final count = (length * _sampleRate).round();
  var previous = 0.0;
  for (var i = 0; i < count; i++) {
    final idx = first + i;
    if (idx >= buf.length) break;
    final t = i / _sampleRate;
    final noise = rnd.nextDouble() * 2 - 1;
    final value = bright ? noise - previous : noise;
    previous = noise;
    buf[idx] += value * math.exp(-t * decay) * amp;
  }
}

/// Erzeugt eine loopbare Retro-Synth-Passage (16-Bit-PCM-WAV, mono) komplett
/// im Speicher. Sender bestimmen Tempo, Tonart und Klangfarbe, der Track
/// transponiert die Melodie.
Uint8List buildSynthWav(int stationIndex, int trackIndex) {
  final style = _styles[stationIndex % _styles.length];
  const shifts = <int>[0, 2, -2, 5, -5];
  final shift = shifts[trackIndex % shifts.length];
  final beat = 60.0 / style.bpm;
  final total = (_bars * 4 * beat * _sampleRate).round();
  final buf = Float64List(total);
  final rnd = math.Random(stationIndex * 31 + trackIndex);

  for (var bar = 0; bar < _bars; bar++) {
    final chord = style.progression[bar % style.progression.length];
    final rootMidi = style.root + shift + chord.$1;
    final intervals = chord.$2 ? const [0, 3, 7, 12, 15] : const [0, 4, 7, 12, 16];
    final barStart = bar * 4 * beat;

    for (var i = 0; i < 3; i++) {
      _tone(buf, barStart, 4 * beat, _hz(rootMidi + intervals[i]), 0.045,
          _Wave.saw, decay: 0.25, attack: 0.25, detune: 0.004);
    }

    final stepDur = beat / style.stepsPerBeat;
    final steps = 4 * style.stepsPerBeat;
    for (var s = 0; s < steps; s++) {
      final idx = style.arp[s % style.arp.length];
      final note = rootMidi + 12 + intervals[idx % intervals.length];
      _tone(buf, barStart + s * stepDur, stepDur * 0.95, _hz(note), 0.1,
          style.arpWave, decay: 7);
    }

    final bassSteps = style.discoBass ? 8 : 4;
    for (var b = 0; b < bassSteps; b++) {
      final dur = 4 * beat / bassSteps;
      final up = style.discoBass && b.isOdd ? 12 : 0;
      _tone(buf, barStart + b * dur, dur * 0.9, _hz(rootMidi - 24 + up), 0.2,
          style.discoBass ? _Wave.square : _Wave.saw, decay: 4);
    }

    for (var b = 0; b < 4; b++) {
      final t = barStart + b * beat;
      if (style.rockDrums) {
        if (b.isEven) _kick(buf, t, 0.55);
        if (b.isOdd) _noiseHit(buf, rnd, t, 0.18, 0.28, 22);
      } else {
        _kick(buf, t, 0.45);
        if (b.isOdd && style.bpm < 110) {
          _noiseHit(buf, rnd, t, 0.16, 0.14, 24);
        }
      }
      _noiseHit(buf, rnd, t + beat / 2, 0.05, 0.1, 70, bright: true);
    }
  }

  var peak = 0.0;
  for (var i = 0; i < total; i++) {
    final shaped = buf[i] * style.drive;
    buf[i] = shaped / (1 + shaped.abs());
    peak = math.max(peak, buf[i].abs());
  }
  final gain = peak == 0 ? 1.0 : 0.85 / peak;

  final dataBytes = total * 2;
  final bytes = ByteData(44 + dataBytes);
  void text(int offset, String value) {
    for (var i = 0; i < value.length; i++) {
      bytes.setUint8(offset + i, value.codeUnitAt(i));
    }
  }

  text(0, 'RIFF');
  bytes.setUint32(4, 36 + dataBytes, Endian.little);
  text(8, 'WAVE');
  text(12, 'fmt ');
  bytes.setUint32(16, 16, Endian.little);
  bytes.setUint16(20, 1, Endian.little);
  bytes.setUint16(22, 1, Endian.little);
  bytes.setUint32(24, _sampleRate, Endian.little);
  bytes.setUint32(28, _sampleRate * 2, Endian.little);
  bytes.setUint16(32, 2, Endian.little);
  bytes.setUint16(34, 16, Endian.little);
  text(36, 'data');
  bytes.setUint32(40, dataBytes, Endian.little);
  for (var i = 0; i < total; i++) {
    bytes.setInt16(44 + i * 2, (buf[i] * gain * 32767).round(), Endian.little);
  }
  return bytes.buffer.asUint8List();
}

/// Steuert Erzeugung und Wiedergabe der Sender-Melodien.
class ViceSynthPlayer {
  final SynthBackend _backend = createSynthBackend();
  int? _loadedKey;
  double _volume = 0.7;

  bool get supported => _backend.supported;

  double get volume => _volume;

  Future<void> start(int stationIndex, int trackIndex) async {
    final key = stationIndex * 100 + trackIndex;
    if (_loadedKey != key) {
      _backend.load(buildSynthWav(stationIndex, trackIndex));
      _backend.setVolume(_volume);
      _loadedKey = key;
    }
    await _backend.play();
  }

  void pause() => _backend.pause();

  void setVolume(double value) {
    _volume = value.clamp(0.0, 1.0);
    _backend.setVolume(_volume);
  }

  void dispose() => _backend.dispose();
}
