import 'dart:async';
import 'dart:ui' show Offset;

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'database_providers.dart';

enum CharacterFocus { lucia, jason, both }

enum HubAccentTheme {
  viceSunsetPink,
  midnightCyan,
  classicIfruitLime;

  String get label => switch (this) {
        HubAccentTheme.viceSunsetPink => 'Vice Sunset Pink',
        HubAccentTheme.midnightCyan => 'Midnight Cyan',
        HubAccentTheme.classicIfruitLime => 'Classic iFruit Lime',
      };

  int get colorValue => switch (this) {
        HubAccentTheme.viceSunsetPink => 0xFFFF8AD6,
        HubAccentTheme.midnightCyan => 0xFF53E5F2,
        HubAccentTheme.classicIfruitLime => 0xFFB8F34A,
      };
}

/// Wählbare Safehouses (Karten-Koordinaten 0..1000) als GPS-Startpunkt.
enum Safehouse {
  viceBeachApartment('Vice Beach Apartment', Offset(735, 180)),
  starfishVilla('Starfish Villa', Offset(627, 472)),
  downtownPenthouse('Downtown Penthouse', Offset(440, 480)),
  ambrosiaHideout('Ambrosia Hideout', Offset(285, 200)),
  keysBoathouse('Keys Boathouse', Offset(330, 980));

  const Safehouse(this.label, this.point);

  final String label;
  final Offset point;
}

@immutable
class SessionProfileState {
  const SessionProfileState({
    required this.playerName,
    required this.characterFocus,
    required this.hubAccentTheme,
    required this.onboardingComplete,
    required this.clipModeEnabled,
    required this.oledHudEnabled,
    required this.hapticsEnabled,
    required this.soundEnabled,
    required this.sessionDuration,
    required this.sessionRunning,
    required this.fieldNotes,
    required this.checkedCardPins,
    required this.recentPinIds,
    this.activeSafehouse = Safehouse.viceBeachApartment,
  });

  final String playerName;
  final CharacterFocus characterFocus;
  final HubAccentTheme hubAccentTheme;
  final bool onboardingComplete;
  final bool clipModeEnabled;
  final bool oledHudEnabled;
  final bool hapticsEnabled;
  final bool soundEnabled;
  final Duration sessionDuration;
  final bool sessionRunning;
  final String fieldNotes;
  final Set<String> checkedCardPins;
  final List<String> recentPinIds;
  final Safehouse activeSafehouse;

  SessionProfileState copyWith({
    String? playerName,
    CharacterFocus? characterFocus,
    HubAccentTheme? hubAccentTheme,
    bool? onboardingComplete,
    bool? clipModeEnabled,
    bool? oledHudEnabled,
    bool? hapticsEnabled,
    bool? soundEnabled,
    Duration? sessionDuration,
    bool? sessionRunning,
    String? fieldNotes,
    Set<String>? checkedCardPins,
    List<String>? recentPinIds,
    Safehouse? activeSafehouse,
  }) {
    return SessionProfileState(
      playerName: playerName ?? this.playerName,
      characterFocus: characterFocus ?? this.characterFocus,
      hubAccentTheme: hubAccentTheme ?? this.hubAccentTheme,
      onboardingComplete: onboardingComplete ?? this.onboardingComplete,
      clipModeEnabled: clipModeEnabled ?? this.clipModeEnabled,
      oledHudEnabled: oledHudEnabled ?? this.oledHudEnabled,
      hapticsEnabled: hapticsEnabled ?? this.hapticsEnabled,
      soundEnabled: soundEnabled ?? this.soundEnabled,
      sessionDuration: sessionDuration ?? this.sessionDuration,
      sessionRunning: sessionRunning ?? this.sessionRunning,
      fieldNotes: fieldNotes ?? this.fieldNotes,
      checkedCardPins: checkedCardPins ?? this.checkedCardPins,
      recentPinIds: recentPinIds ?? this.recentPinIds,
      activeSafehouse: activeSafehouse ?? this.activeSafehouse,
    );
  }
}

class SessionProfileNotifier extends Notifier<SessionProfileState> {
  static const String _playerNameKey = 'session_player_name';
  static const String _characterFocusKey = 'session_character_focus';
  static const String _hubAccentThemeKey = 'session_hub_accent_theme';
  static const String _onboardingCompleteKey = 'session_onboarding_complete';
  static const String _clipModeKey = 'session_clip_mode';
  static const String _hapticsKey = 'session_ifruit_haptics';
  static const String _soundKey = 'session_ifruit_sound';
  static const String _sessionDurationKey = 'session_timer_duration_ms';
  static const String _sessionStartedAtKey = 'session_timer_started_at_ms';
  static const String _fieldNotesKey = 'session_field_notes';
  static const String _checkedPinsKey = 'session_checked_card_pins';
  static const String _recentPinsKey = 'session_recent_pins';
  static const String _safehouseKey = 'session_active_safehouse';

  Timer? _timer;
  int? _sessionStartedAtMillis;
  Duration _sessionBaseDuration = Duration.zero;

  @override
  SessionProfileState build() {
    final prefs = ref.watch(sharedPreferencesProvider);
    final savedCharacterFocus = prefs.getString(_characterFocusKey);
    final characterFocus = CharacterFocus.values.firstWhere(
      (focus) => focus.name == savedCharacterFocus,
      orElse: () => CharacterFocus.both,
    );
    final savedAccentTheme = prefs.getString(_hubAccentThemeKey);
    final accentTheme = HubAccentTheme.values.firstWhere(
      (theme) => theme.name == savedAccentTheme,
      orElse: () => HubAccentTheme.viceSunsetPink,
    );
    final savedDuration = prefs.getInt(_sessionDurationKey) ?? 0;
    final startedAt = prefs.getInt(_sessionStartedAtKey);
    final sessionRunning = startedAt != null;
    _sessionBaseDuration = Duration(milliseconds: savedDuration);
    final elapsed = _sessionBaseDuration +
        (sessionRunning ? _elapsedSince(startedAt) : Duration.zero);

    _sessionStartedAtMillis = startedAt;
    if (sessionRunning) _startTicker();
    ref.onDispose(() => _timer?.cancel());

    return SessionProfileState(
      playerName: prefs.getString(_playerNameKey) ?? '',
      characterFocus: characterFocus,
      hubAccentTheme: accentTheme,
      onboardingComplete: prefs.getBool(_onboardingCompleteKey) ?? false,
      clipModeEnabled: prefs.getBool(_clipModeKey) ?? false,
      oledHudEnabled: false,
      hapticsEnabled: prefs.getBool(_hapticsKey) ?? true,
      soundEnabled: prefs.getBool(_soundKey) ?? true,
      sessionDuration: elapsed,
      sessionRunning: sessionRunning,
      fieldNotes: prefs.getString(_fieldNotesKey) ?? '',
      checkedCardPins: Set<String>.unmodifiable(
        prefs.getStringList(_checkedPinsKey) ?? const <String>[],
      ),
      recentPinIds: List<String>.unmodifiable(
        prefs.getStringList(_recentPinsKey) ?? const <String>[],
      ),
      activeSafehouse: Safehouse.values.firstWhere(
        (house) => house.name == prefs.getString(_safehouseKey),
        orElse: () => Safehouse.viceBeachApartment,
      ),
    );
  }

  Future<void> setPlayerName(String name) async {
    final normalized = name.trim();
    state = state.copyWith(playerName: normalized);
    await ref
        .read(sharedPreferencesProvider)
        .setString(_playerNameKey, normalized);
  }

  Future<void> setCharacterFocus(CharacterFocus focus) async {
    state = state.copyWith(characterFocus: focus);
    await ref
        .read(sharedPreferencesProvider)
        .setString(_characterFocusKey, focus.name);
  }

  Future<void> setHubAccentTheme(HubAccentTheme theme) async {
    state = state.copyWith(hubAccentTheme: theme);
    await ref
        .read(sharedPreferencesProvider)
        .setString(_hubAccentThemeKey, theme.name);
  }

  Future<void> completeOnboarding({
    required String playerName,
    required CharacterFocus characterFocus,
  }) async {
    final normalizedName = playerName.trim();
    if (normalizedName.isEmpty) return;

    state = state.copyWith(
      playerName: normalizedName,
      characterFocus: characterFocus,
      onboardingComplete: true,
    );
    final prefs = ref.read(sharedPreferencesProvider);
    await prefs.setString(_playerNameKey, normalizedName);
    await prefs.setString(_characterFocusKey, characterFocus.name);
    await prefs.setBool(_onboardingCompleteKey, true);
  }

  Future<void> setClipModeEnabled(bool enabled) async {
    state = state.copyWith(clipModeEnabled: enabled);
    await ref
        .read(sharedPreferencesProvider)
        .setBool(_clipModeKey, enabled);
  }

  Future<void> toggleClipMode() =>
      setClipModeEnabled(!state.clipModeEnabled);

  void setOledHudEnabled(bool enabled) {
    if (state.oledHudEnabled == enabled) return;
    state = state.copyWith(oledHudEnabled: enabled);
  }

  Future<void> setHapticsEnabled(bool enabled) async {
    state = state.copyWith(hapticsEnabled: enabled);
    await ref.read(sharedPreferencesProvider).setBool(_hapticsKey, enabled);
  }

  Future<void> toggleHaptics() => setHapticsEnabled(!state.hapticsEnabled);

  Future<void> setSoundEnabled(bool enabled) async {
    state = state.copyWith(soundEnabled: enabled);
    await ref.read(sharedPreferencesProvider).setBool(_soundKey, enabled);
  }

  Future<void> toggleSound() => setSoundEnabled(!state.soundEnabled);

  Future<void> startSessionTimer() async {
    if (state.sessionRunning) return;
    final now = DateTime.now().millisecondsSinceEpoch;
    _sessionBaseDuration = state.sessionDuration;
    _sessionStartedAtMillis = now;
    state = state.copyWith(sessionRunning: true);
    _startTicker();

    final prefs = ref.read(sharedPreferencesProvider);
    await prefs.setInt(
      _sessionDurationKey,
      state.sessionDuration.inMilliseconds,
    );
    await prefs.setInt(_sessionStartedAtKey, now);
  }

  Future<void> pauseSessionTimer() async {
    if (!state.sessionRunning) return;
    _timer?.cancel();
    _timer = null;
    final elapsed = _currentSessionDuration();
    _sessionBaseDuration = elapsed;
    _sessionStartedAtMillis = null;
    state = state.copyWith(sessionDuration: elapsed, sessionRunning: false);

    final prefs = ref.read(sharedPreferencesProvider);
    await prefs.setInt(_sessionDurationKey, elapsed.inMilliseconds);
    await prefs.remove(_sessionStartedAtKey);
  }

  Future<void> resetSessionTimer() async {
    _timer?.cancel();
    _timer = null;
    _sessionStartedAtMillis = null;
    _sessionBaseDuration = Duration.zero;
    state = state.copyWith(
      sessionDuration: Duration.zero,
      sessionRunning: false,
    );

    final prefs = ref.read(sharedPreferencesProvider);
    await prefs.setInt(_sessionDurationKey, 0);
    await prefs.remove(_sessionStartedAtKey);
  }

  Future<void> setActiveSafehouse(Safehouse safehouse) async {
    if (state.activeSafehouse == safehouse) return;
    state = state.copyWith(activeSafehouse: safehouse);
    await ref
        .read(sharedPreferencesProvider)
        .setString(_safehouseKey, safehouse.name);
  }

  Future<void> setFieldNotes(String notes) async {
    state = state.copyWith(fieldNotes: notes);
    await ref.read(sharedPreferencesProvider).setString(_fieldNotesKey, notes);
  }

  Future<void> setCardPinChecked(String pinId, bool checked) async {
    final normalized = pinId.trim();
    if (normalized.isEmpty ||
        state.checkedCardPins.contains(normalized) == checked) {
      return;
    }

    final pins = Set<String>.from(state.checkedCardPins);
    if (checked) {
      pins.add(normalized);
    } else {
      pins.remove(normalized);
    }
    final immutablePins = Set<String>.unmodifiable(pins);
    state = state.copyWith(checkedCardPins: immutablePins);
    await ref
        .read(sharedPreferencesProvider)
        .setStringList(_checkedPinsKey, immutablePins.toList()..sort());
    await setRecentPin(normalized, checked);
  }

  Future<void> mergeCheckedPins(Iterable<String> pinIds) async {
    final pins = Set<String>.from(state.checkedCardPins);
    for (final pinId in pinIds) {
      final normalized = pinId.trim();
      if (normalized.isNotEmpty) pins.add(normalized);
    }
    if (pins.length == state.checkedCardPins.length) return;

    final immutablePins = Set<String>.unmodifiable(pins);
    state = state.copyWith(checkedCardPins: immutablePins);
    await ref.read(sharedPreferencesProvider).setStringList(
          _checkedPinsKey,
          immutablePins.toList()..sort(),
        );
  }

  Future<void> setRecentPin(String pinId, bool checked) async {
    final normalized = pinId.trim();
    if (normalized.isEmpty) return;
    final pins = List<String>.from(state.recentPinIds)
      ..remove(normalized);
    if (checked) pins.insert(0, normalized);
    if (pins.length > 10) pins.removeRange(10, pins.length);
    final immutablePins = List<String>.unmodifiable(pins);
    state = state.copyWith(recentPinIds: immutablePins);
    await ref
        .read(sharedPreferencesProvider)
        .setStringList(_recentPinsKey, immutablePins);
  }

  Future<void> toggleCardPin(String pinId) =>
      setCardPinChecked(pinId, !state.checkedCardPins.contains(pinId.trim()));

  Duration _currentSessionDuration() {
    final startedAt = _sessionStartedAtMillis;
    if (startedAt == null) return _sessionBaseDuration;
    return _sessionBaseDuration + _elapsedSince(startedAt);
  }

  Duration _elapsedSince(int timestampMillis) {
    final difference = DateTime.now().millisecondsSinceEpoch - timestampMillis;
    return Duration(milliseconds: difference > 0 ? difference : 0);
  }

  void _startTicker() {
    _timer?.cancel();
    _timer = Timer.periodic(const Duration(seconds: 1), (_) {
      state = state.copyWith(sessionDuration: _currentSessionDuration());
    });
  }
}

final sessionProfileProvider =
    NotifierProvider<SessionProfileNotifier, SessionProfileState>(
  SessionProfileNotifier.new,
);
