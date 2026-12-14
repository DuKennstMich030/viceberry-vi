import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../app.dart';
import '../models/bug_workaround_model.dart';
import '../models/cheat_model.dart';
import '../models/checklist_item_model.dart';
import '../providers/database_providers.dart';
import '../providers/story_shield_provider.dart';

/// Reaktiver Stream aller 100-%-Checklisten-Zählerstände.
final checklistCountsProvider = StreamProvider((ref) {
  return ref.watch(userProgressDbProvider).watchChecklistCounts();
});

/// Reaktiver Stream aller freigeschalteten Trophäen-IDs.
final unlockedTrophyIdsProvider = StreamProvider<Set<String>>((ref) {
  return ref.watch(userProgressDbProvider).watchUnlockedTrophyIds();
});

enum ProgressGuideSegment { checklist, trophies, cheats, bugs }

/// Tab 4: Offizielle 100-%-Checkliste (inkl. 15/18-Sammelkarten-Optimierer),
/// Platin-Trophäen, Singleplayer-Cheats und Patch-1.003.001-Bug-Workarounds.
class ProgressGuidesScreen extends ConsumerStatefulWidget {
  const ProgressGuidesScreen({
    super.key,
    this.initialSegment = ProgressGuideSegment.checklist,
  });

  final ProgressGuideSegment initialSegment;

  @override
  ConsumerState<ProgressGuidesScreen> createState() =>
      _ProgressGuidesScreenState();
}

class _ProgressGuidesScreenState extends ConsumerState<ProgressGuidesScreen> {
  late ProgressGuideSegment _segment;
  final TextEditingController _searchController = TextEditingController();
  String _searchQuery = '';
  CheatCategory? _selectedCheatCategory;
  bool _onlyActiveBugs = true;
  _TrophyStatusFilter _trophyFilter = _TrophyStatusFilter.all;

  @override
  void initState() {
    super.initState();
    _segment = widget.initialSegment;
  }

  @override
  void didUpdateWidget(covariant ProgressGuidesScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.initialSegment != widget.initialSegment) {
      _segment = widget.initialSegment;
      _searchController.clear();
      _searchQuery = '';
    }
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final String lang = ref.watch(appLocaleProvider).languageCode;
    final bool isGerman = lang == 'de';

    return Column(
      children: <Widget>[
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 12, 12, 8),
          child: SizedBox(
            width: double.infinity,
            child: SegmentedButton<ProgressGuideSegment>(
              showSelectedIcon: false,
              segments: <ButtonSegment<ProgressGuideSegment>>[
                const ButtonSegment<ProgressGuideSegment>(
                  value: ProgressGuideSegment.checklist,
                  label: Text('100 %'),
                ),
                ButtonSegment<ProgressGuideSegment>(
                  value: ProgressGuideSegment.trophies,
                  label: Text(isGerman ? 'Trophäen' : 'Trophies'),
                ),
                const ButtonSegment<ProgressGuideSegment>(
                  value: ProgressGuideSegment.cheats,
                  label: Text('Cheats'),
                ),
                const ButtonSegment<ProgressGuideSegment>(
                  value: ProgressGuideSegment.bugs,
                  label: Text('Bugs'),
                ),
              ],
              selected: <ProgressGuideSegment>{_segment},
              onSelectionChanged: (Set<ProgressGuideSegment> next) {
                HapticFeedback.selectionClick();
                _searchController.clear();
                setState(() {
                  _segment = next.first;
                  _searchQuery = '';
                });
              },
            ),
          ),
        ),
        Expanded(
          child: switch (_segment) {
            ProgressGuideSegment.checklist => _buildChecklistView(lang, isGerman),
            ProgressGuideSegment.trophies => _buildTrophiesView(lang, isGerman),
            ProgressGuideSegment.cheats => _buildCheatsView(lang, isGerman),
            ProgressGuideSegment.bugs => _buildBugsView(lang, isGerman),
          },
        ),
      ],
    );
  }

  // ---------------------------------------------------------------------------
  // 1. Offizielle 100-%-Checkliste & 15/18-Sammelkarten-Optimierer
  // ---------------------------------------------------------------------------

  Widget _buildChecklistView(String lang, bool isGerman) {
    final catalog = ref.watch(checklistCatalogProvider);
    final Map<String, int> counts =
        ref.watch(checklistCountsProvider).valueOrNull ?? const <String, int>{};

    final int totalTasks = catalog.items.length;
    int fulfilledTasks = 0;
    for (final ChecklistItemModel item in catalog.items) {
      if (item.isFulfilled(counts[item.id] ?? 0)) {
        fulfilledTasks++;
      }
    }
    final double overallRatio =
        totalTasks > 0 ? fulfilledTasks / totalTasks : 0.0;

    return ListView(
      padding: const EdgeInsets.fromLTRB(12, 4, 12, 24),
      children: <Widget>[
        Card(
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: <Widget>[
                    Text(
                      isGerman
                          ? '100-%-Gesamtfortschritt'
                          : '100% Completion Progress',
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                    Text(
                      '${(overallRatio * 100).toStringAsFixed(1)} % ($fulfilledTasks/$totalTasks)',
                      style: const TextStyle(
                        fontFamily: 'Inter',
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                        color: PalmGridTheme.oceanAccent,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                ClipRRect(
                  borderRadius: BorderRadius.circular(6),
                  child: LinearProgressIndicator(
                    value: overallRatio,
                    minHeight: 8,
                    backgroundColor: PalmGridTheme.surfaceElevated,
                    color: PalmGridTheme.oceanAccent,
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),
        for (final ChecklistGroup group in ChecklistGroup.values) ...<Widget>[
          ..._buildChecklistGroupSection(
            group: group,
            items: catalog.items
                .where((ChecklistItemModel i) => i.group == group)
                .toList(growable: false),
            counts: counts,
            lang: lang,
            isGerman: isGerman,
          ),
        ],
        if (catalog.cardSets.isNotEmpty) ...<Widget>[
          const SizedBox(height: 12),
          Text(
            isGerman
                ? '15/18 Sammelkarten-Optimierer (spart 108 Karten)'
                : '15/18 Collectible Cards Optimizer (saves 108 cards)',
            style: Theme.of(context).textTheme.titleMedium,
          ),
          const SizedBox(height: 6),
          ...catalog.cardSets.map((CollectibleCardSetModel setModel) {
            return Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Card(
                color: setModel.recommendedToSkip
                    ? PalmGridTheme.coralAccent.withValues(alpha: 0.1)
                    : PalmGridTheme.surfaceBg,
                child: ListTile(
                  dense: true,
                  title: Text(
                    '${setModel.title.resolve(lang)} (${setModel.cardCount})',
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                  subtitle: setModel.skipReason.isNotEmpty
                      ? Text(
                          setModel.skipReason.resolve(lang),
                          style: Theme.of(context).textTheme.bodySmall,
                        )
                      : null,
                  trailing: setModel.recommendedToSkip
                      ? _SmallBadge(
                          label: isGerman ? 'Überspringen' : 'Skip',
                          color: PalmGridTheme.coralAccent,
                        )
                      : const _SmallBadge(
                          label: '15/18',
                          color: PalmGridTheme.oceanAccent,
                        ),
                ),
              ),
            );
          }),
        ],
      ],
    );
  }

  List<Widget> _buildChecklistGroupSection({
    required ChecklistGroup group,
    required List<ChecklistItemModel> items,
    required Map<String, int> counts,
    required String lang,
    required bool isGerman,
  }) {
    if (items.isEmpty) return const <Widget>[];
    return <Widget>[
      Padding(
        padding: const EdgeInsets.only(top: 6, bottom: 6),
        child: Text(
          group.label.resolve(lang),
          style: Theme.of(context).textTheme.titleMedium?.copyWith(
                color: PalmGridTheme.oceanAccent,
              ),
        ),
      ),
      ...items.map((ChecklistItemModel item) {
        final int current = counts[item.id] ?? 0;
        final bool fulfilled = item.isFulfilled(current);
        final int step =
            item.unit == ChecklistMetricUnit.currencyUsd ? 10000 : 1;

        return Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: Card(
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: <Widget>[
                            Text(
                              item.title.resolve(lang),
                              style: Theme.of(context)
                                  .textTheme
                                  .titleMedium
                                  ?.copyWith(
                                    color: fulfilled
                                        ? PalmGridTheme.oceanAccent
                                        : PalmGridTheme.textPrimary,
                                  ),
                            ),
                            if (item.note.isNotEmpty) ...<Widget>[
                              const SizedBox(height: 2),
                              Text(
                                item.note.resolve(lang),
                                style: Theme.of(context).textTheme.bodySmall,
                              ),
                            ],
                          ],
                        ),
                      ),
                      if (item.isStrict100Percent)
                        _SmallBadge(
                          label: isGerman ? 'Pflicht' : 'Strict',
                          color: PalmGridTheme.coralAccent,
                        )
                      else
                        _SmallBadge(
                          label: isGerman
                              ? '+${item.skipBuffer} Puffer'
                              : '+${item.skipBuffer} Buffer',
                          color: PalmGridTheme.textSecondary,
                        ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: <Widget>[
                      Expanded(
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(4),
                          child: LinearProgressIndicator(
                            value: item.progressRatio(current),
                            minHeight: 6,
                            backgroundColor: PalmGridTheme.surfaceElevated,
                            color: fulfilled
                                ? PalmGridTheme.oceanAccent
                                : PalmGridTheme.coralAccent,
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Text(
                        '$current / ${item.requiredCount}',
                        style: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(width: 6),
                      IconButton(
                        visualDensity: VisualDensity.compact,
                        icon: const Icon(Icons.remove_circle_outline, size: 20),
                        onPressed: current <= 0
                            ? null
                            : () async {
                                HapticFeedback.selectionClick();
                                await ref
                                    .read(userProgressDbProvider)
                                    .setChecklistCount(
                                      itemId: item.id,
                                      count: (current - step).clamp(
                                        0,
                                        item.totalAvailable,
                                      ),
                                    );
                              },
                      ),
                      IconButton(
                        visualDensity: VisualDensity.compact,
                        icon: const Icon(Icons.add_circle_outline, size: 20),
                        onPressed: current >= item.totalAvailable
                            ? null
                            : () async {
                                HapticFeedback.selectionClick();
                                await ref
                                    .read(userProgressDbProvider)
                                    .setChecklistCount(
                                      itemId: item.id,
                                      count: (current + step).clamp(
                                        0,
                                        item.totalAvailable,
                                      ),
                                    );
                              },
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        );
      }),
    ];
  }

  // ---------------------------------------------------------------------------
  // 2. Trophäen (Platin, Gold, Silber, Bronze – 0 verpassbar)
  // ---------------------------------------------------------------------------

  Widget _buildTrophiesView(String lang, bool isGerman) {
    final List<TrophyModel> trophies =
        ref.watch(checklistCatalogProvider).trophies;
    final Set<String> unlockedIds =
        ref.watch(unlockedTrophyIdsProvider).valueOrNull ?? const <String>{};
    final shield = ref.watch(storyShieldProvider);
    final Set<String> sessionUnlocks = ref.watch(sessionSpoilerUnlocksProvider);

    if (trophies.isEmpty) {
      return Center(
        child: Text(
          isGerman ? 'Keine Trophäen geladen.' : 'No trophies loaded.',
          style: Theme.of(context).textTheme.bodySmall,
        ),
      );
    }

    final String query = _searchQuery.toLowerCase();
    final List<TrophyModel> visible = trophies.where((TrophyModel t) {
      final bool done = unlockedIds.contains(t.id);
      if (_trophyFilter == _TrophyStatusFilter.open && done) return false;
      if (_trophyFilter == _TrophyStatusFilter.done && !done) return false;
      if (query.isEmpty) return true;
      final bool hidden = t.isSecret &&
          !t.isVisibleForChapter(shield.maxStoryChapter) &&
          !sessionUnlocks.contains(t.id);
      if (hidden) return false;
      return t.title.resolve(lang).toLowerCase().contains(query) ||
          t.description.resolve(lang).toLowerCase().contains(query);
    }).toList(growable: false);

    final Widget list = visible.isEmpty
        ? Center(
            child: Text(
              isGerman ? 'Keine passenden Trophäen.' : 'No matching trophies.',
              style: Theme.of(context).textTheme.bodySmall,
            ),
          )
        : _buildTrophyList(visible, lang, isGerman, unlockedIds, shield,
            sessionUnlocks);

    return Column(
      children: <Widget>[
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 0, 12, 8),
          child: TextField(
            controller: _searchController,
            onChanged: (String value) =>
                setState(() => _searchQuery = value.trim()),
            decoration: InputDecoration(
              isDense: true,
              prefixIcon: const Icon(Icons.search, size: 20),
              hintText:
                  isGerman ? 'Trophäen suchen...' : 'Search trophies...',
              suffixIcon: _searchQuery.isNotEmpty
                  ? IconButton(
                      icon: const Icon(Icons.close, size: 18),
                      onPressed: () {
                        _searchController.clear();
                        setState(() => _searchQuery = '');
                      },
                    )
                  : null,
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 0, 12, 8),
          child: Wrap(
            spacing: 8,
            children: <Widget>[
              for (final _TrophyStatusFilter f in _TrophyStatusFilter.values)
                ChoiceChip(
                  label: Text(f.label(isGerman)),
                  selected: _trophyFilter == f,
                  onSelected: (_) => setState(() => _trophyFilter = f),
                ),
            ],
          ),
        ),
        Expanded(child: list),
      ],
    );
  }

  Widget _buildTrophyList(
    List<TrophyModel> trophies,
    String lang,
    bool isGerman,
    Set<String> unlockedIds,
    StoryShieldState shield,
    Set<String> sessionUnlocks,
  ) {
    return ListView.separated(
      padding: const EdgeInsets.fromLTRB(12, 4, 12, 24),
      itemCount: trophies.length,
      separatorBuilder: (BuildContext _, int __) => const SizedBox(height: 8),
      itemBuilder: (BuildContext context, int index) {
        final TrophyModel trophy = trophies[index];
        final bool isLocked = trophy.isSecret &&
            !trophy.isVisibleForChapter(shield.maxStoryChapter) &&
            !sessionUnlocks.contains(trophy.id);

        if (isLocked) {
          return GestureDetector(
            onLongPress: () {
              HapticFeedback.mediumImpact();
              ref
                  .read(sessionSpoilerUnlocksProvider.notifier)
                  .unlockItem(trophy.id);
            },
            child: Card(
              color: PalmGridTheme.surfaceElevated,
              child: ListTile(
                leading: const Icon(
                  Icons.shield_outlined,
                  color: PalmGridTheme.oceanAccent,
                ),
                title: Text(
                  isGerman
                      ? 'Geheime Trophäe (Ab Kapitel ${trophy.storyChapter})'
                      : 'Secret Trophy (Chapter ${trophy.storyChapter}+)',
                ),
                subtitle: Text(
                  isGerman
                      ? 'Gedrückt halten (Tap & Hold) zum Aufdecken.'
                      : 'Tap & hold to reveal.',
                ),
              ),
            ),
          );
        }

        final bool isUnlocked = unlockedIds.contains(trophy.id);
        final Color tierColor = _trophyTierColor(trophy.tier);

        return Card(
          child: ExpansionTile(
            leading: Checkbox(
              value: isUnlocked,
              activeColor: PalmGridTheme.oceanAccent,
              onChanged: (_) async {
                HapticFeedback.selectionClick();
                await ref.read(userProgressDbProvider).setTrophyUnlocked(
                      trophyId: trophy.id,
                      isUnlocked: !isUnlocked,
                    );
              },
            ),
            title: Row(
              children: [
                Expanded(
                  child: Text(
                    trophy.title.resolve(lang),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                ),
                const SizedBox(width: 6),
                _SmallBadge(
                  label: trophy.tier.label.resolve(lang),
                  color: tierColor,
                ),
              ],
            ),
            subtitle: Text(
              trophy.description.resolve(lang),
              style: Theme.of(context).textTheme.bodySmall,
            ),
            childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 14),
            expandedCrossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Lösungstipp',
                style: Theme.of(context).textTheme.titleSmall,
              ),
              const SizedBox(height: 4),
              Text(trophy.description.de),
              const SizedBox(height: 10),
              Text(
                'Ortshinweis',
                style: Theme.of(context).textTheme.titleSmall,
              ),
              const SizedBox(height: 4),
              Text(
                'Ortsbezug aus dem Katalogtext: ${trophy.description.de}',
              ),
            ],
          ),
        );
      },
    );
  }

  Color _trophyTierColor(TrophyTier tier) {
    switch (tier) {
      case TrophyTier.platinum:
        return const Color(0xFF80DEEA);
      case TrophyTier.gold:
        return const Color(0xFFFFD54F);
      case TrophyTier.silver:
        return const Color(0xFFCFD8DC);
      case TrophyTier.bronze:
        return const Color(0xFFFFAB91);
    }
  }

  // ---------------------------------------------------------------------------
  // 3. Singleplayer-Cheats (*-Badge für Unbestätigt)
  // ---------------------------------------------------------------------------

  Widget _buildCheatsView(String lang, bool isGerman) {
    final List<CheatModel> cheats = ref.watch(cheatsCatalogProvider);
    final List<CheatModel> filtered = cheats.where((CheatModel c) {
      if (_selectedCheatCategory != null &&
          c.category != _selectedCheatCategory) {
        return false;
      }
      if (_searchQuery.isNotEmpty && !c.matchesSearch(_searchQuery)) {
        return false;
      }
      return true;
    }).toList(growable: false);

    return Column(
      children: <Widget>[
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 0, 12, 8),
          child: Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: PalmGridTheme.coralAccent.withValues(alpha: 0.14),
              borderRadius: BorderRadius.circular(10),
              border: Border.all(
                color: PalmGridTheme.coralAccent.withValues(alpha: 0.45),
              ),
            ),
            child: Text(
              isGerman
                  ? 'Achtung: Cheats (Smartphone + L1/LB + R1/RB + D-Pad) sperren Speichern & Trophäen für die Sitzung. Vorher Slot 15 sichern! * = Unbestätigt.'
                  : 'Warning: Cheats (Phone + L1/LB + R1/RB + D-Pad) disable saving & trophies for the session. Lock Slot 15 first! * = Unverified.',
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: PalmGridTheme.textPrimary,
                  ),
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 0, 12, 8),
          child: TextField(
            controller: _searchController,
            onChanged: (String value) {
              setState(() => _searchQuery = value.trim());
            },
            decoration: InputDecoration(
              isDense: true,
              prefixIcon: const Icon(Icons.search, size: 18),
              hintText: isGerman ? 'Cheat suchen...' : 'Search cheats...',
            ),
          ),
        ),
        SizedBox(
          height: 38,
          child: ListView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 12),
            children: <Widget>[
              FilterChip(
                label: Text(isGerman ? 'Alle' : 'All'),
                selected: _selectedCheatCategory == null,
                onSelected: (bool _) {
                  HapticFeedback.selectionClick();
                  setState(() => _selectedCheatCategory = null);
                },
              ),
              const SizedBox(width: 8),
              ...CheatCategory.values.map((CheatCategory cat) {
                return Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: FilterChip(
                    label: Text(cat.label.resolve(lang)),
                    selected: _selectedCheatCategory == cat,
                    onSelected: (bool selected) {
                      HapticFeedback.selectionClick();
                      setState(() {
                        _selectedCheatCategory = selected ? cat : null;
                      });
                    },
                  ),
                );
              }),
            ],
          ),
        ),
        const SizedBox(height: 6),
        Expanded(
          child: ListView.separated(
            padding: const EdgeInsets.fromLTRB(12, 4, 12, 24),
            itemCount: filtered.length,
            separatorBuilder: (BuildContext _, int __) =>
                const SizedBox(height: 8),
            itemBuilder: (BuildContext context, int index) {
              final CheatModel cheat = filtered[index];
              return Card(
                child: Padding(
                  padding: const EdgeInsets.all(12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: <Widget>[
                      Row(
                        children: <Widget>[
                          Expanded(
                            child: Text(
                              cheat.displayTitleWithBadge(lang),
                              style: Theme.of(context).textTheme.titleMedium,
                            ),
                          ),
                          _SmallBadge(
                            label: cheat.isVerified
                                ? (isGerman ? 'Bestätigt' : 'Verified')
                                : (isGerman ? 'Unbestätigt *' : 'Unverified *'),
                            color: cheat.isVerified
                                ? PalmGridTheme.oceanAccent
                                : const Color(0xFFFFD54F),
                          ),
                        ],
                      ),
                      if (cheat.effect.isNotEmpty) ...<Widget>[
                        const SizedBox(height: 4),
                        Text(
                          cheat.effect.resolve(lang),
                          style: Theme.of(context).textTheme.bodySmall,
                        ),
                      ],
                      if (cheat.hasSequence) ...<Widget>[
                        const SizedBox(height: 8),
                        Wrap(
                          spacing: 6,
                          runSpacing: 6,
                          children: cheat.sequence.map((CheatDirection dir) {
                            return Container(
                              width: 28,
                              height: 28,
                              alignment: Alignment.center,
                              decoration: BoxDecoration(
                                color: PalmGridTheme.scaffoldBg,
                                borderRadius: BorderRadius.circular(6),
                                border: Border.all(
                                  color: PalmGridTheme.borderSubtle,
                                ),
                              ),
                              child: Text(
                                dir.glyph,
                                style: const TextStyle(
                                  fontSize: 15,
                                  fontWeight: FontWeight.w700,
                                  color: PalmGridTheme.oceanAccent,
                                ),
                              ),
                            );
                          }).toList(growable: false),
                        ),
                      ],
                    ],
                  ),
                ),
              );
            },
          ),
        ),
      ],
    );
  }

  // ---------------------------------------------------------------------------
  // 4. Patch-1.003.001-Bug-Workarounds
  // ---------------------------------------------------------------------------

  Widget _buildBugsView(String lang, bool isGerman) {
    final List<BugWorkaroundModel> allBugs =
        ref.watch(bugWorkaroundsCatalogProvider);
    final shield = ref.watch(storyShieldProvider);

    final List<BugWorkaroundModel> filtered =
        allBugs.where((BugWorkaroundModel bug) {
      if (_onlyActiveBugs && !bug.isActive) return false;
      if (!bug.isVisibleForChapter(shield.maxStoryChapter)) return false;
      if (_searchQuery.isNotEmpty && !bug.matchesSearch(_searchQuery)) {
        return false;
      }
      return true;
    }).toList(growable: false);

    return Column(
      children: <Widget>[
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 0, 12, 8),
          child: Row(
            children: <Widget>[
              Expanded(
                child: TextField(
                  controller: _searchController,
                  onChanged: (String value) {
                    setState(() => _searchQuery = value.trim());
                  },
                  decoration: InputDecoration(
                    isDense: true,
                    prefixIcon: const Icon(Icons.search, size: 18),
                    hintText: isGerman
                        ? 'Fehlercode (z. B. CE-108255-1)...'
                        : 'Error code (e.g. CE-108255-1)...',
                  ),
                ),
              ),
              const SizedBox(width: 8),
              FilterChip(
                label: Text(isGerman ? 'Nur aktiv' : 'Active only'),
                selected: _onlyActiveBugs,
                onSelected: (bool selected) {
                  HapticFeedback.selectionClick();
                  setState(() => _onlyActiveBugs = selected);
                },
              ),
            ],
          ),
        ),
        Expanded(
          child: ListView.separated(
            padding: const EdgeInsets.fromLTRB(12, 4, 12, 24),
            itemCount: filtered.length,
            separatorBuilder: (BuildContext _, int __) =>
                const SizedBox(height: 10),
            itemBuilder: (BuildContext context, int index) {
              final BugWorkaroundModel bug = filtered[index];
              final Color severityColor = switch (bug.severity) {
                BugSeverity.criticalCrash => const Color(0xFFFF5252),
                BugSeverity.softlock => PalmGridTheme.coralAccent,
                BugSeverity.gameplayBug => const Color(0xFFFFD54F),
                _ => PalmGridTheme.textSecondary,
              };

              return Card(
                child: Padding(
                  padding: const EdgeInsets.all(14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: <Widget>[
                      Wrap(
                        spacing: 6,
                        runSpacing: 6,
                        children: <Widget>[
                          _SmallBadge(
                            label: bug.severity.label.resolve(lang),
                            color: severityColor,
                          ),
                          _SmallBadge(
                            label: bug.platform.label.resolve(lang),
                            color: PalmGridTheme.oceanAccent,
                          ),
                          if (bug.hasErrorCode)
                            _SmallBadge(
                              label: bug.errorCode!,
                              color: const Color(0xFFFF8A80),
                            ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      Text(
                        bug.title.resolve(lang),
                        style: Theme.of(context).textTheme.titleMedium,
                      ),
                      const SizedBox(height: 4),
                      Text(
                        bug.symptom.resolve(lang),
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                      if (bug.hasDangerWarning) ...<Widget>[
                        const SizedBox(height: 8),
                        Container(
                          padding: const EdgeInsets.all(8),
                          decoration: BoxDecoration(
                            color:
                                const Color(0xFFFF5252).withValues(alpha: 0.14),
                            borderRadius: BorderRadius.circular(8),
                            border: Border.all(
                              color: const Color(0xFFFF5252)
                                  .withValues(alpha: 0.5),
                            ),
                          ),
                          child: Text(
                            bug.dangerWarning.resolve(lang),
                            style: const TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                              color: Color(0xFFFF8A80),
                            ),
                          ),
                        ),
                      ],
                      for (final BugSolutionOption option in bug.solutions) ...[
                        const SizedBox(height: 10),
                        Text(
                          option.title.resolve(lang),
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                            color: option.isEmergencyBypass
                                ? PalmGridTheme.coralAccent
                                : PalmGridTheme.oceanAccent,
                          ),
                        ),
                        const SizedBox(height: 4),
                        for (int i = 0; i < option.steps.length; i++)
                          Padding(
                            padding: const EdgeInsets.only(bottom: 3),
                            child: Text(
                              '${i + 1}. ${option.steps[i].resolve(lang)}',
                              style: Theme.of(context).textTheme.bodySmall,
                            ),
                          ),
                      ],
                    ],
                  ),
                ),
              );
            },
          ),
        ),
      ],
    );
  }
}

enum _TrophyStatusFilter {
  all('Alle', 'All'),
  open('Offen', 'Open'),
  done('Erledigt', 'Done');

  const _TrophyStatusFilter(this.de, this.en);
  final String de;
  final String en;

  String label(bool isGerman) => isGerman ? de : en;
}

class _SmallBadge extends StatelessWidget {
  const _SmallBadge({
    required this.label,
    required this.color,
  });

  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.16),
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: color.withValues(alpha: 0.45)),
      ),
      child: Text(
        label,
        style: TextStyle(
          fontSize: 11,
          fontWeight: FontWeight.w700,
          color: color,
        ),
      ),
    );
  }
}
