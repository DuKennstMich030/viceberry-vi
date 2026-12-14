import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../providers/session_profile_provider.dart';

/// Zentraler Haptik-/Sound-Dienst: respektiert die Einstellungen
/// „iFruit-Haptik“ und „iFruit-Sound“ aus dem Session-Profil.
class IFruitFeedbackService {
  const IFruitFeedbackService(this._ref);

  final Ref _ref;

  SessionProfileState get _profile => _ref.read(sessionProfileProvider);

  void _click() {
    if (_profile.soundEnabled) SystemSound.play(SystemSoundType.click);
  }

  /// App öffnen, Auswahl, Like/Stalk.
  void tap() {
    if (_profile.hapticsEnabled) HapticFeedback.selectionClick();
    _click();
  }

  /// Erfolgreicher Treffer, Kauf/Verkauf.
  void success() {
    if (_profile.hapticsEnabled) HapticFeedback.heavyImpact();
    _click();
  }

  /// Fehlschlag (z. B. Alarm im Tresor).
  void failure() {
    if (_profile.hapticsEnabled) HapticFeedback.vibrate();
  }
}

final iFruitFeedbackProvider = Provider<IFruitFeedbackService>(
  IFruitFeedbackService.new,
);
