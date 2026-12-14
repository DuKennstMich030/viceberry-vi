import 'dart:typed_data';

import 'vice_synth_backend.dart';

SynthBackend createSynthBackend() => _SilentBackend();

/// Fallback ohne Audioausgabe (Android/iOS/Desktop ohne Zusatzpaket).
class _SilentBackend implements SynthBackend {
  @override
  bool get supported => false;

  @override
  void load(Uint8List wavBytes) {}

  @override
  Future<void> play() async {}

  @override
  void pause() {}

  @override
  void setVolume(double volume) {}

  @override
  void dispose() {}
}
