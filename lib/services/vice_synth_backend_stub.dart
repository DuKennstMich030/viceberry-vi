import 'dart:typed_data';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import 'vice_synth_backend.dart';

SynthBackend createSynthBackend() => _NativeBackend();

/// Android: spielt die PCM-WAV-Bytes über den nativen `AudioTrack`
/// (`MethodChannel viceberry/synth`). Andere Plattformen bleiben stumm.
class _NativeBackend implements SynthBackend {
  static const MethodChannel _channel = MethodChannel('viceberry/synth');

  bool _broken = false;

  @override
  bool get supported =>
      !_broken && defaultTargetPlatform == TargetPlatform.android;

  Future<void> _call(String method, [Map<String, Object?>? args]) async {
    if (!supported) return;
    try {
      await _channel.invokeMethod<void>(method, args);
    } on MissingPluginException {
      _broken = true;
    } on PlatformException {
      _broken = true;
    }
  }

  @override
  void load(Uint8List wavBytes) {
    _call('load', {'wav': wavBytes, 'sampleRate': 22050});
  }

  @override
  Future<void> play() => _call('play');

  @override
  void pause() {
    _call('pause');
  }

  @override
  void setVolume(double volume) {
    _call('setVolume', {'volume': volume});
  }

  @override
  void dispose() {
    _call('dispose');
  }
}
