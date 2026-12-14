import 'dart:typed_data';

/// Plattform-Abstraktion für die Wiedergabe der generierten WAV-Bytes.
abstract class SynthBackend {
  /// `false`, wenn die Plattform keine Wiedergabe ohne Zusatzpakete erlaubt.
  bool get supported;

  void load(Uint8List wavBytes);

  Future<void> play();

  void pause();

  void setVolume(double volume);

  void dispose();
}
