import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'database_providers.dart';

/// Persistierter Zustand des globalen Story-Shields (Kapitel- & Spoiler-Filter).
@immutable
class StoryShieldState {
  const StoryShieldState({
    required this.maxStoryChapter,
    required this.maxSpoilerTier,
    this.mysteryMode = false,
  });

  /// Aktuell freigeschaltetes Story-Kapitel (`1..5`).
  final int maxStoryChapter;

  /// Maximal sichtbare Spoiler-Stufe (`0..3`).
  final int maxSpoilerTier;

  /// Optionaler Mystery-Modus für gesperrte Karten-Pins.
  final bool mysteryMode;

  /// Prüft, ob ein Inhalt bei aktuellem Story-Shield-Stand sichtbar ist.
  bool isVisible({
    required int storyChapter,
    int spoilerTier = 0,
  }) {
    if (storyChapter > maxStoryChapter) return false;
    if (spoilerTier > 0 && spoilerTier > maxSpoilerTier) return false;
    return true;
  }

  /// Standard-Spoiler-Stufe passend zum gewählten Story-Kapitel (`1..5`).
  static int defaultSpoilerTierForChapter(int chapter) {
    final clamped = chapter.clamp(1, 5);
    if (clamped <= 1) return 1;
    if (clamped <= 3) return 2;
    return 3;
  }

  StoryShieldState copyWith({
    int? maxStoryChapter,
    int? maxSpoilerTier,
    bool? mysteryMode,
  }) {
    return StoryShieldState(
      maxStoryChapter: (maxStoryChapter ?? this.maxStoryChapter).clamp(1, 5),
      maxSpoilerTier: (maxSpoilerTier ?? this.maxSpoilerTier).clamp(0, 3),
      mysteryMode: mysteryMode ?? this.mysteryMode,
    );
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is StoryShieldState &&
        other.maxStoryChapter == maxStoryChapter &&
        other.maxSpoilerTier == maxSpoilerTier &&
        other.mysteryMode == mysteryMode;
  }

  @override
  int get hashCode =>
      Object.hash(maxStoryChapter, maxSpoilerTier, mysteryMode);
}

/// Steuert den globalen Story-Shield und persistiert ihn in `SharedPreferencesWithCache`.
class StoryShieldNotifier extends Notifier<StoryShieldState> {
  static const String _chapterKey = 'story_shield_max_chapter';
  static const String _spoilerTierKey = 'story_shield_max_spoiler_tier';
  static const String _mysteryModeKey = 'story_shield_mystery_mode';

  @override
  StoryShieldState build() {
    final prefs = ref.watch(sharedPreferencesProvider);
    final savedChapter = (prefs.getInt(_chapterKey) ?? 1).clamp(1, 5);
    final savedTier = (prefs.getInt(_spoilerTierKey) ??
            StoryShieldState.defaultSpoilerTierForChapter(savedChapter))
        .clamp(0, 3);
    final savedMystery = prefs.getBool(_mysteryModeKey) ?? false;

    return StoryShieldState(
      maxStoryChapter: savedChapter,
      maxSpoilerTier: savedTier,
      mysteryMode: savedMystery,
    );
  }

  Future<void> setChapter(int chapter) async {
    final clamped = chapter.clamp(1, 5);
    final nextTier = StoryShieldState.defaultSpoilerTierForChapter(clamped);
    state = state.copyWith(
      maxStoryChapter: clamped,
      maxSpoilerTier: nextTier,
    );
    final prefs = ref.read(sharedPreferencesProvider);
    await prefs.setInt(_chapterKey, clamped);
    await prefs.setInt(_spoilerTierKey, nextTier);
  }

  Future<void> setMaxSpoilerTier(int tier) async {
    final clamped = tier.clamp(0, 3);
    state = state.copyWith(maxSpoilerTier: clamped);
    await ref.read(sharedPreferencesProvider).setInt(_spoilerTierKey, clamped);
  }

  Future<void> setMysteryMode(bool enabled) async {
    state = state.copyWith(mysteryMode: enabled);
    await ref.read(sharedPreferencesProvider).setBool(_mysteryModeKey, enabled);
  }

  Future<void> resetToChapterOne() => setChapter(1);
}

final storyShieldProvider =
    NotifierProvider<StoryShieldNotifier, StoryShieldState>(
  StoryShieldNotifier.new,
);

/// Temporäre Einzel-Spoiler-Freigaben per „Tap & Hold“ (nur für die laufende Sitzung).
class SessionSpoilerUnlocksNotifier extends Notifier<Set<String>> {
  @override
  Set<String> build() => const <String>{};

  void unlockItem(String itemId) {
    final normalized = itemId.trim();
    if (normalized.isEmpty || state.contains(normalized)) return;
    state = Set<String>.unmodifiable(<String>{...state, normalized});
  }

  void lockItem(String itemId) {
    if (!state.contains(itemId)) return;
    final next = Set<String>.from(state)..remove(itemId);
    state = Set<String>.unmodifiable(next);
  }

  void clearAll() {
    if (state.isEmpty) return;
    state = const <String>{};
  }
}

final sessionSpoilerUnlocksProvider =
    NotifierProvider<SessionSpoilerUnlocksNotifier, Set<String>>(
  SessionSpoilerUnlocksNotifier.new,
);
