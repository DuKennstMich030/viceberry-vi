import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../app.dart';
import '../models/safe_code_model.dart';
import '../providers/database_providers.dart';
import '../providers/map_filter_provider.dart';
import '../providers/story_shield_provider.dart';

/// Reaktiver Stream aller 1-Tap-Stern-Favoriten aus `user_progress.sqlite`.
final favoriteCodeIdsProvider = StreamProvider<Set<String>>((Ref ref) {
  return ref.watch(userProgressDbProvider).watchFavoriteCodeIds();
});

/// 1-Tap Safe-, Tür-, Garagen- & Bunker-Code-Tresor mit Sofort-Suche,
/// Stern-Favoriten, Story-Shield-Schutz und direktem Karten-Sprung.
class CodeVaultScreen extends ConsumerStatefulWidget {
  const CodeVaultScreen({
    super.key,
    this.initialSearchQuery = '',
  });

  final String initialSearchQuery;

  @override
  ConsumerState<CodeVaultScreen> createState() => _CodeVaultScreenState();
}

class _CodeVaultScreenState extends ConsumerState<CodeVaultScreen> {
  final TextEditingController _searchController = TextEditingController();
  String _searchQuery = '';
  bool _favoritesOnly = false;
  SafeTargetType? _selectedTarget;

  @override
  void initState() {
    super.initState();
    _searchQuery = widget.initialSearchQuery;
    _searchController.text = widget.initialSearchQuery;
  }

  @override
  void didUpdateWidget(covariant CodeVaultScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.initialSearchQuery != widget.initialSearchQuery) {
      _searchQuery = widget.initialSearchQuery;
      _searchController.text = widget.initialSearchQuery;
    }
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final lang = ref.watch(appLocaleProvider).languageCode;
    final isGerman = lang == 'de';
    final allCodes = ref.watch(safeCodesCatalogProvider);
    final favoriteIds =
        ref.watch(favoriteCodeIdsProvider).valueOrNull ?? const <String>{};
    final shield = ref.watch(storyShieldProvider);
    final sessionUnlocks = ref.watch(sessionSpoilerUnlocksProvider);

    final filtered = allCodes.where((SafeCodeModel item) {
      if (_favoritesOnly && !favoriteIds.contains(item.id)) return false;
      if (_selectedTarget != null && item.targetType != _selectedTarget) {
        return false;
      }
      if (_searchQuery.isNotEmpty && !item.matchesSearch(_searchQuery)) {
        return false;
      }
      return true;
    }).toList(growable: false)
      ..sort((SafeCodeModel a, SafeCodeModel b) {
        final aFav = favoriteIds.contains(a.id) ? 0 : 1;
        final bFav = favoriteIds.contains(b.id) ? 0 : 1;
        if (aFav != bFav) return aFav.compareTo(bFav);
        return a.title.resolve(lang).compareTo(b.title.resolve(lang));
      });

    return Column(
      children: <Widget>[
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 12, 12, 8),
          child: TextField(
            controller: _searchController,
            onChanged: (String value) {
              setState(() => _searchQuery = value.trim());
            },
            decoration: InputDecoration(
              isDense: true,
              prefixIcon: const Icon(Icons.search, size: 20),
              hintText: isGerman
                  ? 'Ort, Region, Beute oder Ziffern suchen...'
                  : 'Search location, region, loot or digits...',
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
        SizedBox(
          height: 40,
          child: ListView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 12),
            children: <Widget>[
              FilterChip(
                avatar: Icon(
                  _favoritesOnly ? Icons.star : Icons.star_border,
                  size: 16,
                  color: _favoritesOnly
                      ? const Color(0xFFFFD54F)
                      : PalmGridTheme.textSecondary,
                ),
                label: Text(
                  isGerman
                      ? 'Favoriten (${favoriteIds.length})'
                      : 'Starred (${favoriteIds.length})',
                ),
                selected: _favoritesOnly,
                onSelected: (bool selected) {
                  HapticFeedback.selectionClick();
                  setState(() => _favoritesOnly = selected);
                },
              ),
              const SizedBox(width: 8),
              ...SafeTargetType.values.map((SafeTargetType target) {
                final isSelected = _selectedTarget == target;
                return Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: FilterChip(
                    label: Text(target.label.resolve(lang)),
                    selected: isSelected,
                    onSelected: (bool selected) {
                      HapticFeedback.selectionClick();
                      setState(() {
                        _selectedTarget = selected ? target : null;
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
          child: filtered.isEmpty
              ? Center(
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Text(
                      isGerman
                          ? 'Keine passenden Codes gefunden.'
                          : 'No matching codes found.',
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                  ),
                )
              : ListView.separated(
                  padding: const EdgeInsets.fromLTRB(12, 4, 12, 20),
                  itemCount: filtered.length,
                  separatorBuilder: (_, __) => const SizedBox(height: 10),
                  itemBuilder: (BuildContext context, int index) {
                    final item = filtered[index];
                    final isLocked = !shield.isVisible(
                          storyChapter: item.storyChapter,
                          spoilerTier: item.spoilerTier,
                        ) &&
                        !sessionUnlocks.contains(item.id);

                    if (isLocked) {
                      return _LockedCodeCard(
                        item: item,
                        isGerman: isGerman,
                        onUnlock: () {
                          HapticFeedback.mediumImpact();
                          ref
                              .read(sessionSpoilerUnlocksProvider.notifier)
                              .unlockItem(item.id);
                        },
                      );
                    }

                    return _SafeCodeCard(
                      item: item,
                      lang: lang,
                      isGerman: isGerman,
                      isFavorite: favoriteIds.contains(item.id),
                      currentChapter: shield.maxStoryChapter,
                      onShowDetail: () => _showCodeDetail(item, lang, isGerman),
                      onToggleFavorite: () async {
                        HapticFeedback.selectionClick();
                        await ref
                            .read(userProgressDbProvider)
                            .toggleFavoriteCode(
                              codeId: item.id,
                              isFavorite: !favoriteIds.contains(item.id),
                            );
                      },
                      onJumpToMap: item.linkedPoiId != null &&
                              item.linkedPoiId!.isNotEmpty
                          ? () {
                              HapticFeedback.selectionClick();
                              ref
                                  .read(mapFocusRequestProvider.notifier)
                                  .focusPoi(item.linkedPoiId!);
                            }
                          : null,
                    );
                  },
                ),
        ),
      ],
    );
  }

  void _showCodeDetail(
    SafeCodeModel item,
    String lang,
    bool isGerman,
  ) {
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: PalmGridTheme.surfaceBg,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(18)),
      ),
      builder: (sheetContext) => _CodeDetailSheet(
        item: item,
        lang: lang,
        isGerman: isGerman,
        onJumpToMap: item.linkedPoiId == null || item.linkedPoiId!.isEmpty
            ? null
            : () {
                ref
                    .read(mapFocusRequestProvider.notifier)
                    .focusPoi(item.linkedPoiId!);
                Navigator.of(sheetContext).pop();
              },
      ),
    );
  }
}

class _LockedCodeCard extends StatelessWidget {
  const _LockedCodeCard({
    required this.item,
    required this.isGerman,
    required this.onUnlock,
  });

  final SafeCodeModel item;
  final bool isGerman;
  final VoidCallback onUnlock;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onLongPress: onUnlock,
      child: Card(
        color: PalmGridTheme.surfaceElevated,
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Row(
            children: <Widget>[
              const Icon(
                Icons.shield_outlined,
                color: PalmGridTheme.oceanAccent,
                size: 22,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      isGerman
                          ? 'Durch Story-Shield geschützt (Ab Kapitel ${item.storyChapter})'
                          : 'Protected by Story-Shield (Chapter ${item.storyChapter}+)',
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                    const SizedBox(height: 2),
                    Text(
                      isGerman
                          ? 'Gedrückt halten (Tap & Hold), um diesen Code einzeln anzuzeigen.'
                          : 'Tap & hold to reveal this code for the current session.',
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                  ],
                ),
              ),
              const Icon(
                Icons.touch_app_outlined,
                size: 18,
                color: PalmGridTheme.textSecondary,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SafeCodeCard extends StatelessWidget {
  const _SafeCodeCard({
    required this.item,
    required this.lang,
    required this.isGerman,
    required this.isFavorite,
    required this.currentChapter,
    required this.onShowDetail,
    required this.onToggleFavorite,
    this.onJumpToMap,
  });

  final SafeCodeModel item;
  final String lang;
  final bool isGerman;
  final bool isFavorite;
  final int currentChapter;
  final VoidCallback onShowDetail;
  final VoidCallback onToggleFavorite;
  final VoidCallback? onJumpToMap;

  Color _codeTypeColor(SafeCodeType type) {
    switch (type) {
      case SafeCodeType.fixed:
        return PalmGridTheme.oceanAccent;
      case SafeCodeType.firstTimeFixed:
        return const Color(0xFFFFD54F);
      case SafeCodeType.rotatingPool:
      case SafeCodeType.dynamic:
        return PalmGridTheme.coralAccent;
    }
  }

  void _copyCode(BuildContext context, String code) {
    Clipboard.setData(ClipboardData(text: code));
    HapticFeedback.lightImpact();
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          duration: const Duration(seconds: 1),
          behavior: SnackBarBehavior.floating,
          content: Text(
            isGerman ? 'Code $code kopiert' : 'Copied code $code',
          ),
        ),
      );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isExpired = item.isExpiredAt(currentChapter);
    final badgeColor = _codeTypeColor(item.codeType);

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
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
                        item.title.bilingual(lang),
                        style: theme.textTheme.titleMedium?.copyWith(
                          fontSize: 15,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        '${item.region.resolve(lang)} · ${item.targetType.label.resolve(lang)}',
                        style: theme.textTheme.bodySmall,
                      ),
                    ],
                  ),
                ),
                IconButton(
                  tooltip: isGerman ? '1-Tap-Favorit' : '1-Tap Favorite',
                  visualDensity: VisualDensity.compact,
                  icon: Icon(
                    isFavorite ? Icons.star : Icons.star_border,
                    color: isFavorite
                        ? const Color(0xFFFFD54F)
                        : PalmGridTheme.textSecondary,
                  ),
                  onPressed: onToggleFavorite,
                ),
              ],
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: <Widget>[
                _MetaBadge(
                  label: item.codeType.label.resolve(lang),
                  color: badgeColor,
                ),
                if (item.canUseStickyBomb)
                  _MetaBadge(
                    label: isGerman ? 'Sticky Bomb möglich' : 'Sticky Bomb OK',
                    color: PalmGridTheme.textSecondary,
                  ),
                if (isExpired)
                  _MetaBadge(
                    label: isGerman
                        ? 'Verfällt ab K${item.expiresAtChapter}!'
                        : 'Expires at Ch.${item.expiresAtChapter}!',
                    color: const Color(0xFFFF5252),
                  ),
              ],
            ),
            if (item.combinations.isNotEmpty) ...<Widget>[
              const SizedBox(height: 10),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: item.combinations.map((CodeCombination combo) {
                  return InkWell(
                    borderRadius: BorderRadius.circular(10),
                    onTap: () => _copyCode(context, combo.code),
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 8,
                      ),
                      decoration: BoxDecoration(
                        color: PalmGridTheme.scaffoldBg,
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(
                          color: badgeColor.withValues(alpha: 0.55),
                        ),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: <Widget>[
                          if (combo.label.isNotEmpty)
                            Text(
                              combo.label.resolve(lang),
                              style: const TextStyle(
                                fontSize: 10,
                                fontWeight: FontWeight.w600,
                                color: PalmGridTheme.textSecondary,
                              ),
                            ),
                          Text(
                            combo.code,
                            style: const TextStyle(
                              fontFamily: 'Anton',
                              fontSize: 24,
                              letterSpacing: 2.0,
                              color: PalmGridTheme.textPrimary,
                            ),
                          ),
                        ],
                      ),
                    ),
                  );
                }).toList(growable: false),
              ),
            ],
            if (item.focusHint.isNotEmpty) ...<Widget>[
              const SizedBox(height: 10),
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  const Icon(
                    Icons.visibility_outlined,
                    size: 15,
                    color: PalmGridTheme.oceanAccent,
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      '${isGerman ? 'Fokus (L3+R3)' : 'Focus (L3+R3)'}: ${item.focusHint.resolve(lang)}',
                      style: theme.textTheme.bodySmall,
                    ),
                  ),
                ],
              ),
            ],
            if (item.reward.isNotEmpty) ...<Widget>[
              const SizedBox(height: 4),
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  const Icon(
                    Icons.inventory_2_outlined,
                    size: 15,
                    color: PalmGridTheme.coralAccent,
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      item.reward.resolve(lang),
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: PalmGridTheme.textPrimary,
                      ),
                    ),
                  ),
                ],
              ),
            ],
            if (onJumpToMap != null) ...<Widget>[
              const SizedBox(height: 10),
              Align(
                alignment: Alignment.centerRight,
                child: TextButton.icon(
                  onPressed: onJumpToMap,
                  icon: const Icon(Icons.location_on_outlined, size: 16),
                  label: Text(
                    isGerman ? 'Auf Karte zeigen' : 'Show on Map',
                  ),
                ),
              ),
            ],
            const SizedBox(height: 4),
            Align(
              alignment: Alignment.centerRight,
              child: TextButton.icon(
                onPressed: onShowDetail,
                icon: const Icon(Icons.dialpad, size: 16),
                label: Text(isGerman ? 'Code testen' : 'Test code'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _CodeDetailSheet extends StatefulWidget {
  const _CodeDetailSheet({
    required this.item,
    required this.lang,
    required this.isGerman,
    this.onJumpToMap,
  });

  final SafeCodeModel item;
  final String lang;
  final bool isGerman;
  final VoidCallback? onJumpToMap;

  @override
  State<_CodeDetailSheet> createState() => _CodeDetailSheetState();
}

class _CodeDetailSheetState extends State<_CodeDetailSheet> {
  String _entered = '';
  bool? _matches;

  void _pressDigit(String digit) {
    HapticFeedback.lightImpact();
    setState(() {
      if (_entered.length < 12) _entered += digit;
      _matches = null;
    });
  }

  void _clear() {
    HapticFeedback.lightImpact();
    setState(() {
      _entered = '';
      _matches = null;
    });
  }

  void _test() {
    HapticFeedback.lightImpact();
    setState(() {
      _matches = widget.item.combinations.any(
        (combination) => combination.code == _entered,
      );
    });
  }

  void _copyCode(String code) {
    Clipboard.setData(ClipboardData(text: code));
    HapticFeedback.lightImpact();
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        duration: const Duration(seconds: 1),
        content: Text(
          widget.isGerman ? 'Code $code kopiert' : 'Copied code $code',
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final item = widget.item;
    final isGerman = widget.isGerman;

    return SafeArea(
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.sizeOf(context).height * 0.88,
        ),
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(item.title.bilingual(widget.lang),
                  style: theme.textTheme.titleLarge),
              const SizedBox(height: 4),
              Text(
                '${item.region.resolve(widget.lang)} · ${isGerman ? 'Kapitel' : 'Chapter'} ${item.storyChapter}',
                style: theme.textTheme.bodySmall,
              ),
              if (item.focusHint.isNotEmpty) ...[
                const SizedBox(height: 12),
                Text(
                  '${isGerman ? 'Hinweis' : 'Clue'}: ${item.focusHint.resolve(widget.lang)}',
                ),
              ],
              if (item.reward.isNotEmpty) ...[
                const SizedBox(height: 6),
                Text(
                  '${isGerman ? 'Belohnung' : 'Reward'}: ${item.reward.resolve(widget.lang)}',
                ),
              ],
              const SizedBox(height: 16),
              Text(
                isGerman ? 'Kombinationen' : 'Combinations',
                style: theme.textTheme.titleSmall,
              ),
              const SizedBox(height: 6),
              ...item.combinations.map(
                (combo) => Padding(
                  padding: const EdgeInsets.only(bottom: 6),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text(
                        '${combo.label.resolve(widget.lang)}: ${combo.code}',
                        style: const TextStyle(
                          fontFamily: 'Anton',
                          fontSize: 20,
                          letterSpacing: 1.4,
                        ),
                      ),
                      Align(
                        alignment: Alignment.centerRight,
                        child: TextButton.icon(
                          onPressed: () => _copyCode(combo.code),
                          icon: const Icon(Icons.copy, size: 16),
                          label: Text(
                            isGerman ? 'Code kopieren' : 'Copy code',
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const Divider(height: 24),
              Text(
                isGerman ? 'Ziffernblock-Tester' : 'Combination tester',
                style: theme.textTheme.titleMedium,
              ),
              const SizedBox(height: 8),
              Container(
                padding: const EdgeInsets.symmetric(vertical: 12),
                decoration: BoxDecoration(
                  color: PalmGridTheme.scaffoldBg,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Text(
                  _entered.isEmpty ? '—' : _entered,
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    fontFamily: 'Anton',
                    fontSize: 28,
                    letterSpacing: 5,
                  ),
                ),
              ),
              if (_matches != null) ...[
                const SizedBox(height: 6),
                Text(
                  _matches!
                      ? (isGerman ? 'Code korrekt' : 'Code accepted')
                      : (isGerman ? 'Code stimmt nicht' : 'Incorrect code'),
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: _matches!
                        ? PalmGridTheme.oceanAccent
                        : PalmGridTheme.coralAccent,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
              const SizedBox(height: 10),
              for (final row in const ['123', '456', '789'])
                Row(
                  children: [
                    for (final digit in row.split(''))
                      Expanded(
                        child: Padding(
                          padding: const EdgeInsets.all(3),
                          child: OutlinedButton(
                            onPressed: () => _pressDigit(digit),
                            child: Text(digit),
                          ),
                        ),
                      ),
                  ],
                ),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      onPressed: _clear,
                      child: Text(isGerman ? 'Löschen' : 'Clear'),
                    ),
                  ),
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.all(3),
                      child: OutlinedButton(
                        onPressed: () => _pressDigit('0'),
                        child: const Text('0'),
                      ),
                    ),
                  ),
                  Expanded(
                    child: FilledButton(
                      onPressed: _test,
                      child: Text(isGerman ? 'Prüfen' : 'Check'),
                    ),
                  ),
                ],
              ),
              if (widget.onJumpToMap != null) ...[
                const SizedBox(height: 10),
                OutlinedButton.icon(
                  onPressed: widget.onJumpToMap,
                  icon: const Icon(Icons.location_on_outlined),
                  label: Text(isGerman ? 'Auf Karte zeigen' : 'Show on Map'),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _MetaBadge extends StatelessWidget {
  const _MetaBadge({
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
        color: color.withValues(alpha: 0.14),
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
