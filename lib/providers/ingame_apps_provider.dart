import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../services/syndicate_engine.dart';
import 'database_providers.dart';

/// Rang-Leiter des „Neon Vault Cracker“ (nach geknackten Tresoren).
const List<({String title, int minCracks})> vaultRanks = [
  (title: 'Taschendieb', minCracks: 0),
  (title: 'Schlossknacker', minCracks: 3),
  (title: 'Safe-Flüsterer', minCracks: 8),
  (title: 'Tresor-Profi', minCracks: 15),
  (title: 'Neon-Ganove', minCracks: 30),
  (title: 'Leonida-Mastermind', minCracks: 50),
];

@immutable
class VaultStats {
  const VaultStats({
    required this.highscore,
    required this.totalCracks,
    required this.bestStreak,
  });

  final int highscore;
  final int totalCracks;
  final int bestStreak;

  int get rankIndex {
    var index = 0;
    for (var i = 0; i < vaultRanks.length; i++) {
      if (totalCracks >= vaultRanks[i].minCracks) index = i;
    }
    return index;
  }

  String get rankTitle => vaultRanks[rankIndex].title;

  /// Tresore bis zum nächsten Rang, `null` beim Höchstrang.
  int? get cracksToNextRank => rankIndex + 1 >= vaultRanks.length
      ? null
      : vaultRanks[rankIndex + 1].minCracks - totalCracks;
}

class VaultStatsNotifier extends Notifier<VaultStats> {
  static const String _highscoreKey = 'vault_highscore';
  static const String _cracksKey = 'vault_total_cracks';
  static const String _streakKey = 'vault_best_streak';

  @override
  VaultStats build() {
    final prefs = ref.watch(sharedPreferencesProvider);
    return VaultStats(
      highscore: prefs.getInt(_highscoreKey) ?? 0,
      totalCracks: prefs.getInt(_cracksKey) ?? 0,
      bestStreak: prefs.getInt(_streakKey) ?? 0,
    );
  }

  /// Verbucht eine abgeschlossene Runde (auch bei Fehlschlag: Score/Streak).
  Future<void> recordRound({
    required int score,
    required int streak,
    required bool cracked,
  }) async {
    final next = VaultStats(
      highscore: score > state.highscore ? score : state.highscore,
      totalCracks: state.totalCracks + (cracked ? 1 : 0),
      bestStreak: streak > state.bestStreak ? streak : state.bestStreak,
    );
    state = next;
    final prefs = ref.read(sharedPreferencesProvider);
    await prefs.setInt(_highscoreKey, next.highscore);
    await prefs.setInt(_cracksKey, next.totalCracks);
    await prefs.setInt(_streakKey, next.bestStreak);
  }
}

final vaultStatsProvider =
    NotifierProvider<VaultStatsNotifier, VaultStats>(VaultStatsNotifier.new);

@immutable
class LifeInvaderUserPost {
  const LifeInvaderUserPost({
    required this.author,
    required this.text,
    required this.timestampMillis,
  });

  final String author;
  final String text;
  final int timestampMillis;

  Map<String, Object> toJson() => {
        'author': author,
        'text': text,
        'ts': timestampMillis,
      };

  static LifeInvaderUserPost? tryParse(Object? raw) {
    if (raw is! Map) return null;
    final author = raw['author'];
    final text = raw['text'];
    final ts = raw['ts'];
    if (author is! String || text is! String || ts is! int) return null;
    return LifeInvaderUserPost(author: author, text: text, timestampMillis: ts);
  }
}

@immutable
class LifeInvaderState {
  const LifeInvaderState({required this.stalkedIds, required this.userPosts});

  final Set<String> stalkedIds;
  final List<LifeInvaderUserPost> userPosts;
}

class LifeInvaderNotifier extends Notifier<LifeInvaderState> {
  static const String _stalkedKey = 'lifeinvader_stalked_ids';
  static const String _postsKey = 'lifeinvader_user_posts';
  static const int maxPosts = SyndicateEngine.maxTickerEntries;

  Future<void> _pendingWrite = Future<void>.value();

  @override
  LifeInvaderState build() {
    final prefs = ref.watch(sharedPreferencesProvider);
    final posts = <LifeInvaderUserPost>[];
    final rawPosts = prefs.getString(_postsKey);
    if (rawPosts != null && rawPosts.isNotEmpty) {
      try {
        final decoded = jsonDecode(rawPosts);
        if (decoded is List) {
          for (final entry in decoded) {
            final post = LifeInvaderUserPost.tryParse(entry);
            if (post != null) posts.add(post);
          }
        }
      } on FormatException {
        // Beschädigte Daten werden verworfen.
      }
    }
    final cappedPosts = SyndicateEngine.trimTicker(posts);
    if (cappedPosts.length != posts.length) {
      unawaited(_persistPosts(cappedPosts).catchError((Object error, StackTrace stack) {
        FlutterError.reportError(FlutterErrorDetails(
          exception: error,
          stack: stack,
          library: 'Einsatz-Ticker',
        ));
      }));
    }
    return LifeInvaderState(
      stalkedIds: Set<String>.unmodifiable(
        prefs.getStringList(_stalkedKey) ?? const <String>[],
      ),
      userPosts: List<LifeInvaderUserPost>.unmodifiable(cappedPosts),
    );
  }

  Future<void> _persistPosts(List<LifeInvaderUserPost> posts) {
    final prefs = ref.read(sharedPreferencesProvider);
    final data = jsonEncode(
      SyndicateEngine.trimTicker(posts).map((post) => post.toJson()).toList(),
    );
    final write = _pendingWrite.then((_) => prefs.setString(_postsKey, data));
    _pendingWrite = write.then<void>((_) {}, onError: (Object _, StackTrace __) {});
    return write;
  }

  Future<void> toggleStalk(String postId) async {
    final next = <String>{...state.stalkedIds};
    if (!next.add(postId)) next.remove(postId);
    state = LifeInvaderState(
      stalkedIds: Set<String>.unmodifiable(next),
      userPosts: state.userPosts,
    );
    await ref
        .read(sharedPreferencesProvider)
        .setStringList(_stalkedKey, next.toList()..sort());
  }

  Future<void> publish({required String author, required String text}) async {
    final trimmed = text.trim();
    if (trimmed.isEmpty) return;
    final posts = <LifeInvaderUserPost>[
      LifeInvaderUserPost(
        author: author,
        text: trimmed,
        timestampMillis: DateTime.now().millisecondsSinceEpoch,
      ),
      ...state.userPosts,
    ];
    final cappedPosts = SyndicateEngine.trimTicker(posts);
    state = LifeInvaderState(
      stalkedIds: state.stalkedIds,
      userPosts: List<LifeInvaderUserPost>.unmodifiable(cappedPosts),
    );
    await _persistPosts(cappedPosts);
  }

  Future<void> deletePost(LifeInvaderUserPost post) async {
    final posts = state.userPosts
        .where((entry) => entry.timestampMillis != post.timestampMillis)
        .toList(growable: false);
    state = LifeInvaderState(
      stalkedIds: state.stalkedIds,
      userPosts: List<LifeInvaderUserPost>.unmodifiable(posts),
    );
    await _persistPosts(posts);
  }
}

final lifeInvaderProvider =
    NotifierProvider<LifeInvaderNotifier, LifeInvaderState>(
  LifeInvaderNotifier.new,
);
