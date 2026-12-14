import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../app.dart';
import '../models/mission_model.dart';
import '../models/save_slot_model.dart';
import '../providers/database_providers.dart';
import '../providers/map_filter_provider.dart';
import '../providers/story_shield_provider.dart';

/// Reaktiver Stream aller 15 gespiegelten Konsolen-Speicherplätze.
final saveSlotsProvider = StreamProvider((ref) {
  return ref.watch(userProgressDbProvider).watchSaveSlots();
});

/// Reaktiver Stream aller abgehakten Missions-IDs.
enum _SavesStorySegment { saves, story }

/// Tab 3: 15-Slot Save-Manager (10+5-System) & Story-Missions-Wächter (K1–K5).
class SavesStoryScreen extends ConsumerStatefulWidget {
  const SavesStoryScreen({super.key});

  @override
  ConsumerState<SavesStoryScreen> createState() => _SavesStoryScreenState();
}

class _SavesStoryScreenState extends ConsumerState<SavesStoryScreen> {
  _SavesStorySegment _segment = _SavesStorySegment.saves;
  int? _selectedChapterFilter;
  bool _missableOnly = false;
  String _missionQuery = '';
  final TextEditingController _searchController = TextEditingController();

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  void _openSlotEditor(SaveSlotModel slot) {
    HapticFeedback.selectionClick();
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: PalmGridTheme.surfaceBg,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
      ),
      builder: (sheetContext) {
        return _SaveSlotEditorSheet(slot: slot);
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final lang = ref.watch(appLocaleProvider).languageCode;
    final isGerman = lang == 'de';
    final shield = ref.watch(storyShieldProvider);

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 12, 12, 8),
          child: SizedBox(
            width: double.infinity,
            child: SegmentedButton<_SavesStorySegment>(
              showSelectedIcon: false,
              segments: [
                ButtonSegment(
                  value: _SavesStorySegment.saves,
                  icon: const Icon(Icons.save_outlined, size: 16),
                  label: Text(
                    isGerman ? '15 Save-Slots (10+5)' : '15 Save Slots (10+5)',
                  ),
                ),
                ButtonSegment(
                  value: _SavesStorySegment.story,
                  icon: const Icon(Icons.auto_stories_outlined, size: 16),
                  label: Text(
                    isGerman ? 'Story & Missionen' : 'Story & Missions',
                  ),
                ),
              ],
              selected: {_segment},
              onSelectionChanged: (next) {
                HapticFeedback.selectionClick();
                setState(() => _segment = next.first);
              },
            ),
          ),
        ),
        Expanded(
          child: _segment == _SavesStorySegment.saves
              ? _buildSaveSlotsView(
                  context: context,
                  lang: lang,
                  isGerman: isGerman,
                  currentChapter: shield.maxStoryChapter,
                )
              : _buildMissionsView(
                  context: context,
                  lang: lang,
                  isGerman: isGerman,
                ),
        ),
      ],
    );
  }

  Widget _buildSaveSlotsView({
    required BuildContext context,
    required String lang,
    required bool isGerman,
    required int currentChapter,
  }) {
    final slotsAsync = ref.watch(saveSlotsProvider);
    final slots = slotsAsync.valueOrNull ?? SaveSlotModel.defaultSlots();
    final occupiedCount = slots.where((s) => s.isOccupied).length;
    final lockedCount = slots.where((s) => s.isLocked).length;

    return ListView(
      padding: const EdgeInsets.fromLTRB(12, 4, 12, 20),
      children: [
        _ChapterAlertBanner(
          chapter: currentChapter,
          isGerman: isGerman,
        ),
        const SizedBox(height: 10),
        Row(
          children: [
            Expanded(
              child: _StatPill(
                label: isGerman ? 'Belegt' : 'Occupied',
                value: '$occupiedCount / 15',
                color: PalmGridTheme.oceanAccent,
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: _StatPill(
                label: isGerman ? 'Geschützt' : 'Locked',
                value: '$lockedCount',
                color: PalmGridTheme.coralAccent,
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        ...slots.map((slot) {
          return Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: _SaveSlotCard(
              slot: slot,
              lang: lang,
              isGerman: isGerman,
              onTap: () => _openSlotEditor(slot),
              onToggleLock: () async {
                HapticFeedback.selectionClick();
                await ref.read(userProgressDbProvider).upsertSaveSlot(
                      slot.copyWith(isLocked: !slot.isLocked),
                    );
              },
            ),
          );
        }),
      ],
    );
  }

  Widget _buildMissionsView({
    required BuildContext context,
    required String lang,
    required bool isGerman,
  }) {
    final missions = ref.watch(missionsCatalogProvider);
    final completedIds =
        ref.watch(completedMissionIdsProvider).valueOrNull ?? <String>{};
    final shield = ref.watch(storyShieldProvider);
    final sessionUnlocks = ref.watch(sessionSpoilerUnlocksProvider);

    final filtered = missions.where((m) {
      if (_selectedChapterFilter != null &&
          m.chapter != _selectedChapterFilter) {
        return false;
      }
      if (_missableOnly && !m.isPointOfNoReturn && !m.hasMissables) {
        return false;
      }
      if (_missionQuery.isNotEmpty && !m.matchesSearch(_missionQuery)) {
        return false;
      }
      return true;
    }).toList(growable: false);

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 0, 12, 8),
          child: TextField(
            controller: _searchController,
            onChanged: (value) {
              setState(() => _missionQuery = value.trim());
            },
            decoration: InputDecoration(
              isDense: true,
              prefixIcon: const Icon(Icons.search, size: 20),
              hintText: isGerman
                  ? 'Mission, Warnung oder Protagonist (DE / EN)...'
                  : 'Search mission, warning or protagonist (DE / EN)...',
              suffixIcon: _missionQuery.isNotEmpty
                  ? IconButton(
                      icon: const Icon(Icons.close, size: 18),
                      onPressed: () {
                        _searchController.clear();
                        setState(() => _missionQuery = '');
                      },
                    )
                  : null,
            ),
          ),
        ),
        SizedBox(
          height: 38,
          child: ListView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 12),
            children: [
              FilterChip(
                label: Text(
                  isGerman
                      ? 'Alle (${completedIds.length}/${missions.length})'
                      : 'All (${completedIds.length}/${missions.length})',
                ),
                selected: _selectedChapterFilter == null,
                onSelected: (_) {
                  HapticFeedback.selectionClick();
                  setState(() => _selectedChapterFilter = null);
                },
              ),
              const SizedBox(width: 8),
              FilterChip(
                avatar: const Icon(Icons.warning_amber_rounded, size: 16),
                label: Text(isGerman ? 'Verpassbar' : 'Missable'),
                selected: _missableOnly,
                onSelected: (selected) {
                  HapticFeedback.selectionClick();
                  setState(() => _missableOnly = selected);
                },
              ),
              const SizedBox(width: 8),
              for (int ch = 1; ch <= 5; ch++)
                Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: FilterChip(
                    label: Text(isGerman ? 'Kap. $ch' : 'Ch. $ch'),
                    selected: _selectedChapterFilter == ch,
                    onSelected: (selected) {
                      HapticFeedback.selectionClick();
                      setState(() {
                        _selectedChapterFilter = selected ? ch : null;
                      });
                    },
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(height: 6),
        Expanded(
          child: filtered.isEmpty
              ? Center(
                  child: Text(
                    isGerman
                        ? 'Keine passenden Missionen gefunden.'
                        : 'No matching missions found.',
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                )
              : ListView.separated(
                  padding: const EdgeInsets.fromLTRB(12, 4, 12, 20),
                  itemCount: filtered.length,
                  separatorBuilder: (_, __) => const SizedBox(height: 8),
                  itemBuilder: (context, index) {
                    final mission = filtered[index];
                    final isLocked = !shield.isVisible(
                          storyChapter: mission.chapter,
                          spoilerTier: mission.spoilerTier,
                        ) &&
                        !sessionUnlocks.contains(mission.id);

                    if (isLocked) {
                      return _LockedMissionCard(
                        mission: mission,
                        isGerman: isGerman,
                        onUnlock: () {
                          HapticFeedback.mediumImpact();
                          ref
                              .read(sessionSpoilerUnlocksProvider.notifier)
                              .unlockItem(mission.id);
                        },
                      );
                    }

                    final isCompleted = completedIds.contains(mission.id);
                    return _MissionCard(
                      mission: mission,
                      lang: lang,
                      isGerman: isGerman,
                      isCompleted: isCompleted,
                      onToggleCompleted: () async {
                        HapticFeedback.selectionClick();
                        await ref
                            .read(userProgressDbProvider)
                            .setMissionCompleted(
                              missionId: mission.id,
                              isCompleted: !isCompleted,
                            );
                      },
                      onJumpToMap: mission.linkedPoiId != null &&
                              mission.linkedPoiId!.isNotEmpty
                          ? () {
                              HapticFeedback.selectionClick();
                              ref
                                  .read(mapFocusRequestProvider.notifier)
                                  .focusPoi(mission.linkedPoiId!);
                            }
                          : null,
                    );
                  },
                ),
        ),
      ],
    );
  }
}

class _ChapterAlertBanner extends StatelessWidget {
  const _ChapterAlertBanner({
    required this.chapter,
    required this.isGerman,
  });

  final int chapter;
  final bool isGerman;

  String _alertText() {
    switch (chapter) {
      case 1:
        return isGerman
            ? 'Kapitel 1 PONR (Touristenfalle): Vor Kapitelende exakt 5.000 \$ in Family Savings parken (überlebt Wipe +2.000 \$ Zins) und Rest ausgeben. Slot 2 anlegen!'
            : 'Chapter 1 PONR (Tourist Trap): Put exactly \$5,000 into Family Savings before chapter end (survives wipe +\$2k interest) and spend the rest. Save Slot 2!';
      case 2:
        return isGerman
            ? 'Kapitel 2 PONR (Check-out): 15.000 \$ im BuckMe Checking sowie 900 \$ bar für Linda bereithalten. Slot 4 vor Check-out anlegen!'
            : 'Chapter 2 PONR (Checking Out): Keep \$15,000 in BuckMe Checking plus \$900 cash for Linda. Save Slot 4 before Checking Out!';
      case 3:
        return isGerman
            ? 'Kapitel 3 PONR (Kartellüberfall): LaPerle-Garage (92665 / Vanessa) und zeitkritische K3-Funde vor Kapitel 4 abschließen. Slot 6 sichern!'
            : 'Chapter 3 PONR (Cartel Heist): Finish LaPerle Garage (92665 / Vanessa) and K3 missables before Chapter 4. Lock Slot 6!';
      case 4:
        return isGerman
            ? 'Kapitel 4 PONR (Sunset): 75.000 \$ im BuckMe Checking bereithalten, Bad Driver! vor Power Play erledigen. Slot 8 vor Sunset sichern!'
            : 'Chapter 4 PONR (Sunset): Keep \$75,000 in BuckMe Checking and finish Bad Driver! before Power Play. Lock Slot 8 before Sunset!';
      default:
        return isGerman
            ? 'Kapitel 5 Finale: Vor Honest Abe Checking leeren; 150.000 \$ Fee bereithalten; vor Schutzhaft „Hot Together“ prüfen (friert ein!). Slot 10 & 15 sichern!'
            : 'Chapter 5 Finale: Empty Checking before Honest Abe; keep \$150,000 fee ready; verify "Hot Together" before Protective Custody (freezes!). Lock Slots 10 & 15!';
    }
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: PalmGridTheme.coralAccent.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: PalmGridTheme.coralAccent.withValues(alpha: 0.45),
        ),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Icon(
            Icons.warning_amber_rounded,
            size: 20,
            color: PalmGridTheme.coralAccent,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              _alertText(),
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: PalmGridTheme.textPrimary,
                  ),
            ),
          ),
        ],
      ),
    );
  }
}

class _StatPill extends StatelessWidget {
  const _StatPill({
    required this.label,
    required this.value,
    required this.color,
  });

  final String label;
  final String value;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: PalmGridTheme.surfaceBg,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: PalmGridTheme.borderSubtle),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            label,
            style: Theme.of(context).textTheme.bodySmall,
          ),
          Text(
            value,
            style: TextStyle(
              fontFamily: 'Inter',
              fontSize: 13,
              fontWeight: FontWeight.w700,
              color: color,
            ),
          ),
        ],
      ),
    );
  }
}

class _SaveSlotCard extends StatelessWidget {
  const _SaveSlotCard({
    required this.slot,
    required this.lang,
    required this.isGerman,
    required this.onTap,
    required this.onToggleLock,
  });

  final SaveSlotModel slot;
  final String lang;
  final bool isGerman;
  final VoidCallback onTap;
  final VoidCallback onToggleLock;

  Color _roleColor(SaveSlotRole role) {
    switch (role) {
      case SaveSlotRole.chapterStartAnchor:
        return PalmGridTheme.oceanAccent;
      case SaveSlotRole.chapterPonrAnchor:
        return PalmGridTheme.coralAccent;
      case SaveSlotRole.preCheatAnchor:
        return const Color(0xFFFFD54F);
      case SaveSlotRole.rotating:
        return PalmGridTheme.textSecondary;
    }
  }

  String _formatDate(DateTime dt) {
    final local = dt.toLocal();
    final day = local.day.toString().padLeft(2, '0');
    final month = local.month.toString().padLeft(2, '0');
    final hour = local.hour.toString().padLeft(2, '0');
    final minute = local.minute.toString().padLeft(2, '0');
    return '$day.$month. $hour:$minute';
  }

  @override
  Widget build(BuildContext context) {
    final roleColor = _roleColor(slot.role);
    final theme = Theme.of(context);

    return Card(
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 40,
                height: 40,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: slot.isOccupied
                      ? roleColor.withValues(alpha: 0.2)
                      : PalmGridTheme.surfaceElevated,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(
                    color: slot.isOccupied
                        ? roleColor
                        : PalmGridTheme.borderSubtle,
                  ),
                ),
                child: Text(
                  slot.slotNumber.toString().padLeft(2, '0'),
                  style: TextStyle(
                    fontFamily: 'Anton',
                    fontSize: 18,
                    color: slot.isOccupied
                        ? roleColor
                        : PalmGridTheme.textSecondary,
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Text(
                          '${slot.role.label.resolve(lang)} · K${slot.chapter}',
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                            color: roleColor,
                          ),
                        ),
                        if (slot.updatedAt != null) ...[
                          const Spacer(),
                          Text(
                            _formatDate(slot.updatedAt!),
                            style: const TextStyle(
                              fontSize: 11,
                              color: PalmGridTheme.textSecondary,
                            ),
                          ),
                        ],
                      ],
                    ),
                    const SizedBox(height: 3),
                    Text(
                      slot.displayTitle(lang),
                      style: theme.textTheme.titleMedium,
                    ),
                    if (slot.note.trim().isNotEmpty) ...[
                      const SizedBox(height: 3),
                      Text(
                        slot.note.trim(),
                        style: theme.textTheme.bodySmall,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                  ],
                ),
              ),
              IconButton(
                tooltip: slot.isLocked
                    ? (isGerman ? 'Schreibschutz aktiv' : 'Write-protected')
                    : (isGerman ? 'Schreibschutz setzen' : 'Lock slot'),
                visualDensity: VisualDensity.compact,
                icon: Icon(
                  slot.isLocked ? Icons.lock : Icons.lock_open_outlined,
                  size: 18,
                  color: slot.isLocked
                      ? PalmGridTheme.coralAccent
                      : PalmGridTheme.textSecondary,
                ),
                onPressed: onToggleLock,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SaveSlotEditorSheet extends ConsumerStatefulWidget {
  const _SaveSlotEditorSheet({required this.slot});

  final SaveSlotModel slot;

  @override
  ConsumerState<_SaveSlotEditorSheet> createState() =>
      _SaveSlotEditorSheetState();
}

class _SaveSlotEditorSheetState extends ConsumerState<_SaveSlotEditorSheet> {
  late final TextEditingController _titleController;
  late final TextEditingController _noteController;
  late int _chapter;
  late bool _isOccupied;
  late bool _isLocked;

  @override
  void initState() {
    super.initState();
    _titleController = TextEditingController(text: widget.slot.customTitle);
    _noteController = TextEditingController(text: widget.slot.note);
    _chapter = widget.slot.chapter;
    _isOccupied = widget.slot.isOccupied;
    _isLocked = widget.slot.isLocked;
  }

  @override
  void dispose() {
    _titleController.dispose();
    _noteController.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    HapticFeedback.mediumImpact();
    final updated = widget.slot.copyWith(
      chapter: _chapter,
      isOccupied: _isOccupied,
      isLocked: _isLocked,
      customTitle: _titleController.text.trim(),
      note: _noteController.text.trim(),
      updatedAt: _isOccupied ? DateTime.now().toUtc() : null,
      clearUpdatedAt: !_isOccupied,
    );
    await ref.read(userProgressDbProvider).upsertSaveSlot(updated);
    if (mounted) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final lang = ref.watch(appLocaleProvider).languageCode;
    final isGerman = lang == 'de';
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;

    return SafeArea(
      child: Padding(
        padding: EdgeInsets.fromLTRB(20, 14, 20, 20 + bottomInset),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Center(
                child: Container(
                  width: 36,
                  height: 4,
                  decoration: BoxDecoration(
                    color: PalmGridTheme.borderSubtle,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              const SizedBox(height: 12),
              Text(
                'Slot ${widget.slot.slotNumber.toString().padLeft(2, '0')} · ${widget.slot.role.label.resolve(lang)}',
                style: Theme.of(context).textTheme.titleLarge,
              ),
              const SizedBox(height: 4),
              Text(
                widget.slot.defaultLabel.resolve(lang),
                style: Theme.of(context).textTheme.bodySmall,
              ),
              const SizedBox(height: 14),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: Text(
                  isGerman
                      ? 'Slot auf Konsole belegt'
                      : 'Slot occupied on console',
                ),
                value: _isOccupied,
                activeThumbColor: PalmGridTheme.oceanAccent,
                onChanged: _isLocked
                    ? null
                    : (value) => setState(() => _isOccupied = value),
              ),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: Text(
                  isGerman
                      ? 'Schreibschutz (gegen Überschreiben)'
                      : 'Write protection (prevent overwrite)',
                ),
                value: _isLocked,
                activeThumbColor: PalmGridTheme.coralAccent,
                onChanged: (value) => setState(() => _isLocked = value),
              ),
              const SizedBox(height: 8),
              SegmentedButton<int>(
                showSelectedIcon: false,
                segments: const [
                  ButtonSegment(value: 1, label: Text('K1')),
                  ButtonSegment(value: 2, label: Text('K2')),
                  ButtonSegment(value: 3, label: Text('K3')),
                  ButtonSegment(value: 4, label: Text('K4')),
                  ButtonSegment(value: 5, label: Text('K5')),
                ],
                selected: {_chapter},
                onSelectionChanged: _isLocked
                    ? null
                    : (next) {
                        setState(() => _chapter = next.first);
                      },
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _titleController,
                enabled: !_isLocked,
                decoration: InputDecoration(
                  labelText: isGerman
                      ? 'Eigener Missions-/Slot-Titel (optional)'
                      : 'Custom mission/slot title (optional)',
                ),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: _noteController,
                enabled: !_isLocked,
                maxLines: 3,
                decoration: InputDecoration(
                  labelText: isGerman
                      ? 'Notiz (Kontostand, Family Savings, Missables)'
                      : 'Note (cash, Family Savings, missables)',
                ),
              ),
              const SizedBox(height: 16),
              FilledButton.icon(
                onPressed: _save,
                icon: const Icon(Icons.check, size: 18),
                label: Text(isGerman ? 'Speichern' : 'Save'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _LockedMissionCard extends StatelessWidget {
  const _LockedMissionCard({
    required this.mission,
    required this.isGerman,
    required this.onUnlock,
  });

  final MissionModel mission;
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
            children: [
              const Icon(
                Icons.shield_outlined,
                color: PalmGridTheme.oceanAccent,
                size: 20,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      isGerman
                          ? 'Mission #${mission.globalOrder} · Ab Kapitel ${mission.chapter}'
                          : 'Mission #${mission.globalOrder} · Chapter ${mission.chapter}+',
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                    const SizedBox(height: 2),
                    Text(
                      isGerman
                          ? 'Gedrückt halten (Tap & Hold), um Spoiler einzeln anzuzeigen.'
                          : 'Tap & hold to reveal this mission for this session.',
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

class _MissionCard extends StatelessWidget {
  const _MissionCard({
    required this.mission,
    required this.lang,
    required this.isGerman,
    required this.isCompleted,
    required this.onToggleCompleted,
    this.onJumpToMap,
  });

  final MissionModel mission;
  final String lang;
  final bool isGerman;
  final bool isCompleted;
  final VoidCallback onToggleCompleted;
  final VoidCallback? onJumpToMap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Checkbox(
                  value: isCompleted,
                  activeColor: PalmGridTheme.oceanAccent,
                  onChanged: (_) => onToggleCompleted(),
                ),
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.only(top: 6),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          '#${mission.globalOrder} · ${mission.title.resolve(lang)}',
                          style: theme.textTheme.titleMedium?.copyWith(
                            decoration: isCompleted
                                ? TextDecoration.lineThrough
                                : null,
                            color: isCompleted
                                ? PalmGridTheme.textSecondary
                                : PalmGridTheme.textPrimary,
                          ),
                        ),
                        const SizedBox(height: 3),
                        Text(
                          'K${mission.chapter} · ${mission.protagonist.label.resolve(lang)} · ${mission.type.label.resolve(lang)}',
                          style: theme.textTheme.bodySmall,
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
            if (mission.isPointOfNoReturn ||
                mission.hasMissables ||
                mission.hasBugWorkaround ||
                mission.recommendedSaveSlot != null) ...[
              const SizedBox(height: 6),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [
                  if (mission.isPointOfNoReturn)
                    const _InlineTag(
                      label: 'PONR',
                      color: Color(0xFFFF5252),
                    ),
                  if (mission.hasMissables)
                    _InlineTag(
                      label: isGerman
                          ? '${mission.missableItemIds.length} Verpassbar'
                          : '${mission.missableItemIds.length} Missable',
                      color: PalmGridTheme.coralAccent,
                    ),
                  if (mission.hasBugWorkaround)
                    _InlineTag(
                      label: isGerman ? 'Bug-Hinweis' : 'Bug Fix',
                      color: const Color(0xFFFFD54F),
                    ),
                  if (mission.recommendedSaveSlot != null)
                    _InlineTag(
                      label: 'Slot ${mission.recommendedSaveSlot}',
                      color: PalmGridTheme.oceanAccent,
                    ),
                ],
              ),
            ],
            if (mission.ponrWarning.isNotEmpty) ...[
              const SizedBox(height: 8),
              Text(
                'PONR: ${mission.ponrWarning.resolve(lang)}',
                style: const TextStyle(
                  fontSize: 12,
                  color: Color(0xFFFF8A80),
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
            if (mission.financialWarning.isNotEmpty) ...[
              const SizedBox(height: 4),
              Text(
                'BuckMe: ${mission.financialWarning.resolve(lang)}',
                style: const TextStyle(
                  fontSize: 12,
                  color: Color(0xFFFFD54F),
                ),
              ),
            ],
            if (mission.mechanicsNote.isNotEmpty) ...[
              const SizedBox(height: 4),
              Text(
                mission.mechanicsNote.resolve(lang),
                style: theme.textTheme.bodySmall,
              ),
            ],
            const SizedBox(height: 4),
            _GoldMedalChecklist(missionId: mission.id, isGerman: isGerman),
            if (onJumpToMap != null) ...[
              const SizedBox(height: 6),
              Align(
                alignment: Alignment.centerRight,
                child: TextButton.icon(
                  onPressed: onJumpToMap,
                  icon: const Icon(Icons.location_on_outlined, size: 16),
                  label: Text(isGerman ? 'Auf Karte zeigen' : 'Show on Map'),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _InlineTag extends StatelessWidget {
  const _InlineTag({
    required this.label,
    required this.color,
  });

  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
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


/// Aufklappbare Gold-Medaillen-Bedingungen & Taktik-Schritte (lokal gespeichert).
class _GoldMedalChecklist extends StatefulWidget {
  const _GoldMedalChecklist({required this.missionId, required this.isGerman});

  final String missionId;
  final bool isGerman;

  @override
  State<_GoldMedalChecklist> createState() => _GoldMedalChecklistState();
}

class _GoldMedalChecklistState extends State<_GoldMedalChecklist> {
  static const List<(String, String)> _steps = [
    ('Zeitlimit einhalten', 'Beat the time limit'),
    ('Genug Kopfschüsse landen', 'Land the required headshots'),
    ('Keinen Schaden nehmen', 'Take no damage'),
    ('Vorher speichern & Ausrüstung auffüllen', 'Save first & restock gear'),
    ('Route/Deckung vorab festlegen', 'Plan route and cover beforehand'),
  ];

  String get _key => 'gold_medal_${widget.missionId}';
  Set<int> _done = <int>{};

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final prefs = await SharedPreferences.getInstance();
    final saved = prefs.getStringList(_key) ?? const <String>[];
    if (!mounted) return;
    setState(() => _done = saved.map(int.tryParse).whereType<int>().toSet());
  }

  Future<void> _toggle(int index, bool value) async {
    setState(() => value ? _done.add(index) : _done.remove(index));
    final prefs = await SharedPreferences.getInstance();
    await prefs.setStringList(
      _key,
      _done.map((i) => i.toString()).toList(growable: false),
    );
  }

  @override
  Widget build(BuildContext context) {
    final de = widget.isGerman;
    return Theme(
      data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
      child: ExpansionTile(
        tilePadding: EdgeInsets.zero,
        childrenPadding: EdgeInsets.zero,
        dense: true,
        leading: const Icon(Icons.emoji_events_outlined, size: 18),
        title: Text(
          de
              ? 'Gold-Medaillen-Bedingungen & Taktik-Schritte (${_done.length}/${_steps.length})'
              : 'Gold medal conditions & tactics (${_done.length}/${_steps.length})',
          style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
        ),
        children: [
          for (var i = 0; i < _steps.length; i++)
            CheckboxListTile(
              dense: true,
              contentPadding: EdgeInsets.zero,
              controlAffinity: ListTileControlAffinity.leading,
              value: _done.contains(i),
              onChanged: (v) => _toggle(i, v ?? false),
              title: Text(
                de ? _steps[i].$1 : _steps[i].$2,
                style: const TextStyle(fontSize: 12),
              ),
            ),
        ],
      ),
    );
  }
}
