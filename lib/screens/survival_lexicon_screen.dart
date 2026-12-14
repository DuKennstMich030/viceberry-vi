import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../app.dart';

class _LexiconTopic {
  const _LexiconTopic(this.title, this.icon, this.color, this.tips);

  final String title;
  final IconData icon;
  final Color color;
  final List<String> tips;
}

const List<_LexiconTopic> _topics = [
  _LexiconTopic(
    'Geld-Farming',
    Icons.attach_money,
    Color(0xFF00E676),
    [
      'Geldtransporter und Banken in Downtown sind die schnellsten Quellen.',
      'Verkaufe gestohlene Fahrzeuge bei Vice Customs statt sie zu horten.',
      'Handle auf der Leonida Exchange (BAWSAQ) nach Story-Ereignissen: '
          'Kurse reagieren auf Nachrichten.',
      'Spiele den Neon Vault Cracker täglich – Gewinne landen direkt auf '
          'deinem Vice-Cash-Konto.',
      'Gib erst Geld für Garage und Arsenal aus, wenn der Heist-Puffer steht.',
    ],
  ),
  _LexiconTopic(
    'Fahndungslevel-Tricks',
    Icons.local_police_outlined,
    Color(0xFFFF5252),
    [
      'Wechsle früh das Fahrzeug: Ein neuer Wagen macht dich schwerer '
          'erkennbar.',
      'Sumpf in Grassrivers und die Keys-Brücke bieten gute Verstecke.',
      'Fahre durch Tunnel oder unter Brücken, um Hubschrauber abzuschütteln.',
      'Boote und Jetskis sind auf dem offenen Meer fast nicht zu verfolgen.',
      'Nicht kämpfen, wenn es nicht nötig ist – jeder Schuss erhöht die '
          'Sterne.',
    ],
  ),
  _LexiconTopic(
    'Heist-Vorbereitung',
    Icons.account_balance,
    Color(0xFFFFB300),
    [
      'Plane im Heist-Planer erst die Fluchtroute, dann die Crew.',
      'Kundschafte jeden Tresor vorab aus; Wachwechsel sind meist '
          'planbar.',
      'Halte ein gepanzertes Fluchtfahrzeug in der Garage bereit.',
      'Nimm Schalldämpfer mit, wenn der Plan leise sein soll.',
      'Teile die Beute immer fest ein – Gier bringt Fahndungssterne.',
    ],
  ),
  _LexiconTopic(
    'Safe-Knacker-Profi-Tipps',
    Icons.lock_open,
    Color(0xFF40C4FF),
    [
      'Prüfe zuerst im Codex, ob ein Code bereits bekannt ist.',
      'Achte auf Hinweise in der Umgebung: Poster, Notizen, Kalenderdaten.',
      'Im Vault Cracker immer langsam drehen und auf das Klicken achten.',
      'Notiere dir Fehlversuche, damit du keine Kombination doppelt testest.',
      'Spoiler-Schutz aktiv lassen, wenn du ohne Hinweise spielen willst.',
    ],
  ),
  _LexiconTopic(
    '100-%-Checklisten-Strategie',
    Icons.checklist,
    Color(0xFFE040FB),
    [
      'Arbeite nach Region: Ein Bezirk komplett, dann der nächste.',
      'Nutze die Karten-Filter, um nur offene Pins anzuzeigen.',
      'Sammle Fahrzeuge und Waffen parallel, nicht am Ende.',
      'Speichere vor riskanten Aktionen – Rückschritte kosten Zeit.',
      'Gehe am Schluss alle Story-Missionen gegen die Checkliste durch.',
    ],
  ),
];

/// Kompaktes Survival- & Taktik-Lexikon (Offline-Wissensdatenbank).
class SurvivalLexiconScreen extends ConsumerStatefulWidget {
  const SurvivalLexiconScreen({super.key});

  @override
  ConsumerState<SurvivalLexiconScreen> createState() =>
      _SurvivalLexiconScreenState();
}

class _SurvivalLexiconScreenState extends ConsumerState<SurvivalLexiconScreen> {
  String _query = '';

  bool _matches(_LexiconTopic topic) {
    if (_query.isEmpty) return true;
    final q = _query.toLowerCase();
    return topic.title.toLowerCase().contains(q) ||
        topic.tips.any((tip) => tip.toLowerCase().contains(q));
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final topics = _topics.where(_matches).toList();
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 28),
      children: [
        Text(
          'Leonida Survival & Taktik-Lexikon',
          style: theme.textTheme.titleLarge?.copyWith(
            fontWeight: FontWeight.w800,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          'Kompakte Profi-Tipps für Geld, Polizei, Heists, Tresore und 100 %.',
          style: theme.textTheme.bodySmall?.copyWith(color: Colors.white60),
        ),
        const SizedBox(height: 12),
        TextField(
          onChanged: (value) => setState(() => _query = value.trim()),
          decoration: const InputDecoration(
            prefixIcon: Icon(Icons.search),
            hintText: 'Lexikon durchsuchen …',
            border: OutlineInputBorder(),
            isDense: true,
          ),
        ),
        const SizedBox(height: 12),
        if (topics.isEmpty)
          const Padding(
            padding: EdgeInsets.all(24),
            child: Center(child: Text('Keine Treffer.')),
          ),
        for (final topic in topics)
          Card(
            margin: const EdgeInsets.only(bottom: 10),
            clipBehavior: Clip.antiAlias,
            child: ExpansionTile(
              initiallyExpanded: _query.isNotEmpty,
              leading: Container(
                width: 38,
                height: 38,
                decoration: BoxDecoration(
                  color: topic.color.withValues(alpha: 0.2),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: topic.color),
                ),
                child: Icon(topic.icon, color: topic.color, size: 20),
              ),
              title: Text(
                topic.title,
                style: const TextStyle(fontWeight: FontWeight.w700),
              ),
              subtitle: Text('${topic.tips.length} Tipps'),
              childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 14),
              expandedCrossAxisAlignment: CrossAxisAlignment.start,
              children: [
                for (final tip in topic.tips)
                  Padding(
                    padding: const EdgeInsets.only(top: 6),
                    child: Text('• $tip', style: theme.textTheme.bodyMedium),
                  ),
              ],
            ),
          ),
      ],
    );
  }
}
