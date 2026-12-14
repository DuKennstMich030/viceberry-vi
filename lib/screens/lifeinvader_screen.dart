import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../app.dart';
import '../config/app_config.dart';
import '../providers/heist_events_provider.dart';
import '../providers/ingame_apps_provider.dart';
import '../providers/session_profile_provider.dart';
import '../services/ifruit_feedback_service.dart';

class _FeedPost {
  const _FeedPost(
    this.id,
    this.source,
    this.handle,
    this.text,
    this.icon, {
    this.verified = false,
  });

  final String id;
  final String source;
  final String handle;
  final String text;
  final IconData icon;
  final bool verified;
}

const List<_FeedPost> _feed = [
  _FeedPost(
    'vip_creator',
    'VIP-Insider',
    AppConfig.creatorHandle,
    'Exklusiver Insider-Tipp: Kauf Ammu-Nation (AMMU) im BAWSAQ vor dem nächsten Heist – die Crews decken sich ein, der Kurs zieht an. Und in Vice Customs: Neon-Kennzeichen + Midnight-Cyan-Preset, damit dein Wagen bei Nacht am hellsten leuchtet. Du hast es nicht von mir.',
    Icons.workspace_premium,
    verified: true,
  ),
  _FeedPost(
    'weazel_1',
    'Weazel News',
    '@WeazelBreaking',
    'EILMELDUNG: Alligator parkt Jetski auf Strandpromenade. Besitzer unbekannt, Versicherung "überfragt".',
    Icons.newspaper,
  ),
  _FeedPost(
    'customs_1',
    'Vice Customs',
    '@ViceCustoms',
    'Neon-Unterboden zum Aktionspreis! Dein Auto leuchtet, die Cops blinzeln. Nur diese Woche.',
    Icons.directions_car_filled_outlined,
  ),
  _FeedPost(
    'ammu_1',
    'Ammu-Nation',
    '@AmmuNationLeonida',
    'Dein Nachbar hat schon eins. Kauf zwei, bekomm ein Vorhängeschloss gratis. Sicher ist sicher!',
    Icons.shield_outlined,
  ),
  _FeedPost(
    'gossip_1',
    'Leonida-Klatsch',
    '@LeonidaTea',
    'Wer fährt nachts im Bikini Bulldozer durch Ocean Beach? Wir wissen es. Wir sagen es nicht. Noch nicht.',
    Icons.local_cafe_outlined,
  ),
  _FeedPost(
    'weazel_2',
    'Weazel News',
    '@WeazelBreaking',
    'Live vom Flughafen: Koffer, der nach Sonnencreme riecht, wird als "höchst verdächtig" eingestuft.',
    Icons.newspaper,
  ),
  _FeedPost(
    'gossip_2',
    'Leonida-Klatsch',
    '@LeonidaTea',
    'Gerücht des Tages: Jemand hat die Flamingos in Vice Beach umbenannt. Neuer Name: "Kevin". Alle.',
    Icons.local_cafe_outlined,
  ),
  _FeedPost(
    'customs_2',
    'Vice Customs',
    '@ViceCustoms',
    'Kennzeichen "SUNSET" ist leider vergeben. Kennzeichen "SUNSET2" auch. Wir arbeiten an "SUNSET3".',
    Icons.directions_car_filled_outlined,
  ),
  _FeedPost(
    'ammu_2',
    'Ammu-Nation',
    '@AmmuNationLeonida',
    'Kundenfeedback: "Gute Beratung, nette Verkäufer, Explosion war nicht geplant." – 5 Sterne.',
    Icons.shield_outlined,
  ),
  _FeedPost(
    'sprunk_1',
    'Sprunk',
    '@SprunkLeonida',
    'Neu: Sprunk Zero Gravity! Null Zucker, null Schwerkraft, hundert Prozent Sodbrennen. Jetzt an jeder Tankstelle.',
    Icons.local_drink_outlined,
  ),
  _FeedPost(
    'pisswasser_1',
    'Pisswasser',
    '@PisswasserBeer',
    'Pisswasser: Schmeckt wie der Name, wirkt wie ein Plan. Bitte trinke verantwortungsvoll – und fahre niemals Jetski dazu.',
    Icons.sports_bar_outlined,
  ),
  _FeedPost(
    'weazel_3',
    'Weazel News',
    '@WeazelBreaking',
    'Verkehrsmeldung: Highway-Stau durch Entenfamilie. Polizei verhandelt, Enten fordern Brotkrumen und einen Anwalt.',
    Icons.newspaper,
  ),
  _FeedPost(
    'customs_3',
    'Vice Customs',
    '@ViceCustoms',
    'Kunde fragt: "Kann man den Turbo auch am Fahrrad montieren?" Antwort: Ja. Wir haben es getan. Es war ein Fehler.',
    Icons.directions_car_filled_outlined,
  ),
  _FeedPost(
    'ammu_3',
    'Ammu-Nation',
    '@AmmuNationLeonida',
    'Treuekarte voll? Dann ist dein nächster Einkauf gratis. Unsere Versicherung bittet dich, trotzdem draußen zu bleiben.',
    Icons.shield_outlined,
  ),
  _FeedPost(
    'vip_creator_2',
    'VIP-Insider',
    AppConfig.creatorHandle,
    'Autohaus-Geheimtipp: Spar dir den Muscle-Wagen, hol zuerst den Pegassi Reef Rider – billig, wendig, und die Tresor-Gewinne reichen locker. Garage voll, Konto leer, Grinsen breit.',
    Icons.workspace_premium,
    verified: true,
  ),
];

/// IDs aller statischen Feed-Posts (für den Ungelesen-Badge im Launcher).
List<String> get lifeInvaderFeedPostIds =>
    [for (final post in _feed) post.id];

class LifeInvaderScreen extends ConsumerStatefulWidget {
  const LifeInvaderScreen({super.key});

  @override
  ConsumerState<LifeInvaderScreen> createState() => _LifeInvaderScreenState();
}

class _LifeInvaderScreenState extends ConsumerState<LifeInvaderScreen> {
  static const int _maxLength = 140;

  final TextEditingController _controller = TextEditingController();
  String _author = 'Lucia';

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  String _activeAuthor(CharacterFocus focus) => switch (focus) {
        CharacterFocus.lucia => 'Lucia',
        CharacterFocus.jason => 'Jason',
        CharacterFocus.both => _author,
      };

  Future<void> _publish(CharacterFocus focus) async {
    final text = _controller.text;
    if (text.trim().isEmpty) return;
    ref.read(iFruitFeedbackProvider).tap();
    await ref
        .read(lifeInvaderProvider.notifier)
        .publish(author: _activeAuthor(focus), text: text);
    if (!mounted) return;
    _controller.clear();
    FocusScope.of(context).unfocus();
  }

  String _heistNews(HeistEvent heist) {
    final grouped = heist.netProfit.toString().replaceAllMapped(
          RegExp(r'\B(?=(\d{3})+(?!\d))'),
          (match) => '.',
        );
    return heist.executed
        ? 'EILMELDUNG: Dreister Coup bei „${heist.target}“! Die Täter sollen rund $grouped \$ erbeutet haben. Ammu-Nation-Aktien steigen, die Polizei tappt im Dunkeln.'
        : 'EILMELDUNG: Gerüchte über einen geplanten Coup bei „${heist.target}“ – Insider rechnen mit etwa $grouped \$ Beute. Crews decken sich schon bei Ammu-Nation ein.';
  }

  String _formatTime(int millis) {
    final time = DateTime.fromMillisecondsSinceEpoch(millis);
    String two(int v) => v.toString().padLeft(2, '0');
    return '${two(time.day)}.${two(time.month)}. ${two(time.hour)}:${two(time.minute)}';
  }

  @override
  Widget build(BuildContext context) {
    final profile = ref.watch(sessionProfileProvider);
    final state = ref.watch(lifeInvaderProvider);
    final accent = Color(profile.hubAccentTheme.colorValue);
    final heist = ref.watch(heistEventProvider);

    return SafeArea(
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 28),
        children: [
          Wrap(
            spacing: 14,
            runSpacing: 6,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.dynamic_feed, color: accent),
                  const SizedBox(width: 8),
                  Text(
                    'LifeInvader Leonida',
                    style: Theme.of(context).textTheme.titleLarge?.copyWith(
                          color: accent,
                          fontWeight: FontWeight.w900,
                        ),
                  ),
                ],
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: accent.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Text(
                  'Stalk-Counter: ${state.stalkedIds.length} gestalkt',
                  style: Theme.of(context).textTheme.bodySmall,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          if (heist != null) ...[
            _FeedCard(
              post: _FeedPost(
                'weazel_heist',
                'Weazel News',
                '@WeazelBreaking',
                _heistNews(heist),
                Icons.campaign_outlined,
                verified: true,
              ),
              accent: const Color(0xFFFF6B6B),
              stalked: state.stalkedIds.contains('weazel_heist'),
              onStalk: () {
                ref.read(iFruitFeedbackProvider).tap();
                ref
                    .read(lifeInvaderProvider.notifier)
                    .toggleStalk('weazel_heist');
              },
              breaking: true,
            ),
            const SizedBox(height: 4),
          ],
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: PalmGridTheme.surfaceElevated,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: accent.withValues(alpha: 0.5)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (profile.characterFocus == CharacterFocus.both)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: SegmentedButton<String>(
                      segments: const [
                        ButtonSegment(value: 'Lucia', label: Text('Lucia')),
                        ButtonSegment(value: 'Jason', label: Text('Jason')),
                      ],
                      selected: {_author},
                      onSelectionChanged: (value) =>
                          setState(() => _author = value.first),
                    ),
                  )
                else
                  Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: Text(
                      'Poste als ${_activeAuthor(profile.characterFocus)}',
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                  ),
                TextField(
                  controller: _controller,
                  maxLength: _maxLength,
                  minLines: 1,
                  maxLines: 3,
                  decoration: const InputDecoration(
                    hintText: 'Was geht gerade in Leonida?',
                  ),
                ),
                Align(
                  alignment: Alignment.centerRight,
                  child: FilledButton.icon(
                    style: FilledButton.styleFrom(
                      backgroundColor: accent,
                      foregroundColor: Colors.black,
                    ),
                    onPressed: () => _publish(profile.characterFocus),
                    icon: const Icon(Icons.send, size: 18),
                    label: const Text('Posten'),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          for (final post in state.userPosts)
            Card(
              color: PalmGridTheme.surfaceBg,
              child: ListTile(
                leading: CircleAvatar(
                  backgroundColor: accent.withValues(alpha: 0.2),
                  child: Text(
                    post.author.substring(0, 1),
                    style: TextStyle(color: accent),
                  ),
                ),
                title: Text('${post.author} · ${_formatTime(post.timestampMillis)}'),
                subtitle: Text(post.text),
                trailing: IconButton(
                  tooltip: 'Löschen',
                  icon: const Icon(Icons.delete_outline),
                  onPressed: () => ref
                      .read(lifeInvaderProvider.notifier)
                      .deletePost(post),
                ),
              ),
            ),
          for (final post in _feed)
            _FeedCard(
              post: post,
              accent: accent,
              stalked: state.stalkedIds.contains(post.id),
              onStalk: () {
                ref.read(iFruitFeedbackProvider).tap();
                ref.read(lifeInvaderProvider.notifier).toggleStalk(post.id);
              },
            ),
        ],
      ),
    );
  }
}

class _FeedCard extends StatelessWidget {
  const _FeedCard({
    required this.post,
    required this.accent,
    required this.stalked,
    required this.onStalk,
    this.breaking = false,
  });

  final _FeedPost post;
  final Color accent;
  final bool stalked;
  final VoidCallback onStalk;
  final bool breaking;

  @override
  Widget build(BuildContext context) {
    return Card(
      color: PalmGridTheme.surfaceBg,
      shape: breaking
          ? RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
              side: BorderSide(color: accent.withValues(alpha: 0.7)),
            )
          : null,
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                _PostAvatar(source: post.source, icon: post.icon, accent: accent),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    '${post.source} · ${post.handle}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                ),
                if (post.verified)
                  const Tooltip(
                    message: 'Verifiziert',
                    child: Icon(
                      Icons.verified,
                      size: 18,
                      color: Color(0xFF53E5F2),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 8),
            Text(post.text),
            const SizedBox(height: 6),
            Align(
              alignment: Alignment.centerRight,
              child: TextButton.icon(
                onPressed: onStalk,
                icon: Icon(
                  stalked ? Icons.visibility : Icons.visibility_outlined,
                  size: 18,
                  color: stalked ? accent : null,
                ),
                label: Text(
                  stalked ? 'Gestalkt' : 'Stalk',
                  style: TextStyle(color: stalked ? accent : null),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Farbenfroher In-Game-Avatar je Account.
class _PostAvatar extends StatelessWidget {
  const _PostAvatar({
    required this.source,
    required this.icon,
    required this.accent,
  });

  final String source;
  final IconData icon;
  final Color accent;

  List<Color> get _colors => switch (source) {
        'VIP-Insider' => const [Color(0xFFFFD34D), Color(0xFFFF3D9A)],
        'Weazel News' => const [Color(0xFFFF4B4B), Color(0xFFB3001B)],
        'Sprunk' => const [Color(0xFF7CFF4D), Color(0xFF00A650)],
        'Pisswasser' => const [Color(0xFFFFC21A), Color(0xFFE56B00)],
        'Ammu-Nation' => const [Color(0xFFFF9A3D), Color(0xFF9E2A00)],
        'Vice Customs' => const [Color(0xFF38F2FF), Color(0xFF8A3DFF)],
        'Leonida-Klatsch' => const [Color(0xFFFF7AD9), Color(0xFF7A3DFF)],
        _ => [accent, accent.withValues(alpha: 0.5)],
      };

  @override
  Widget build(BuildContext context) {
    final colors = _colors;
    return Container(
      width: 40,
      height: 40,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: colors,
        ),
        border: Border.all(color: Colors.white.withValues(alpha: 0.6), width: 1.5),
        boxShadow: [
          BoxShadow(color: colors.first.withValues(alpha: 0.45), blurRadius: 8),
        ],
      ),
      child: Icon(icon, size: 20, color: Colors.white),
    );
  }
}
