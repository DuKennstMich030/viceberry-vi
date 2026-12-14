import 'dart:html' as html;
import 'dart:typed_data';

import 'vice_synth_backend.dart';

SynthBackend createSynthBackend() => _WebAudioBackend();

/// Spielt die im Speicher erzeugte WAV-Datei über ein HTML5-Audio-Element.
class _WebAudioBackend implements SynthBackend {
  html.AudioElement? _audio;
  String? _url;
  double _volume = 0.7;

  @override
  bool get supported => true;

  void _release() {
    _audio?.pause();
    _audio = null;
    final url = _url;
    if (url != null) html.Url.revokeObjectUrl(url);
    _url = null;
  }

  @override
  void load(Uint8List wavBytes) {
    _release();
    final blob = html.Blob(<Object>[wavBytes], 'audio/wav');
    final url = html.Url.createObjectUrlFromBlob(blob);
    _url = url;
    _audio = html.AudioElement(url)
      ..loop = true
      ..volume = _volume;
  }

  @override
  Future<void> play() async {
    try {
      await _audio?.play();
    } catch (_) {
      // Browser-Autoplay-Sperre: der nächste Tap startet erneut.
    }
  }

  @override
  void pause() => _audio?.pause();

  @override
  void setVolume(double volume) {
    _volume = volume.clamp(0.0, 1.0);
    _audio?.volume = _volume;
  }

  @override
  void dispose() => _release();
}
