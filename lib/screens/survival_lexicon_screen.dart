import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../models/lexicon_catalog.dart';

/// Kompaktes Survival- & Taktik-Lexikon (Offline-Wissensdatenbank).
class SurvivalLexiconScreen extends ConsumerStatefulWidget {
  const SurvivalLexiconScreen({super.key});

  @override
  ConsumerState<SurvivalLexiconScreen> createState() =>
      _SurvivalLexiconScreenState();
}

class _SurvivalLexiconScreenState extends ConsumerState<SurvivalLexiconScreen> {
  String _query = '';

  bool _matches(LexiconTopic topic) {
    if (_query.isEmpty) return true;
    final q = _query.toLowerCase();
    return topic.title.toLowerCase().contains(q) ||
        topic.tips.any((tip) => tip.toLowerCase().contains(q));
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final topics = lexiconTopics.where(_matches).toList();
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 28),
      children: [
        Text(
          'Überlebens- und Taktik-Lexikon',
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
