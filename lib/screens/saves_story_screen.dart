import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../app.dart';
import '../models/mission_model.dart';
import '../models/save_slot_model.dart';
import '../providers/database_providers.dart';
import '../providers/map_filter_provider.dart';
import '../providers/story_shield_provider.dart';

/// Reaktiver Stream aller 15 gespiegelten Konsolen-Speicherplätze.
final saveSlotsProvider = StreamProvider<List<SaveSlotModel>>((Ref ref) {
  return ref.watch(userProgressDbProvider).watchSaveSlots();
});

/// Reaktiver Stream aller abgehakten Missions-IDs.
final completedMissionIdsProvider = StreamProvider<Set<String>>((Ref ref) {
  return ref.watch(userProgressDbProvider).watchCompletedMissionIds();
});

enum _SavesStorySegment { saves, story }

/// Tab 3: 15-Slot Save-Manager (10+5-System) & Story-Missions-Wächter (K1–K5)
/// inkl. PONR-, Finanz- und Verpassbar-Warnungen.
class SavesStoryScreen extends ConsumerStatefulWidget {
  const SavesStoryScreen({super.key});

  @override
  ConsumerState<SavesStoryScreen> createState() => _SavesStoryScreenState();
}

class _SavesStoryScreenState extends ConsumerState<SavesStoryScreen> {
  _SavesStorySegment _segment = _SavesStorySegment.saves;
  int? _selectedChapterFilter;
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
      builder: (BuildContext sheetContext) {
        return _SaveSlotEditorSheet(slot: slot);
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final String lang = ref.watch(appLocaleProvider).languageCode;
    final bool isGerman = lang == 'de';
    final shield = ref.watch(storyShieldProvider);

    return Column(
      children: <Widget>[
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 12, 12, 8),
          child: SizedBox(
            width: double.infinity,
            child: SegmentedButton<_SavesStorySegment>(
              showSelectedIcon: false,
              segments: <ButtonSegment<_SavesStorySegment>>[
                ButtonSegment<_SavesStorySegment>(
                  value: _SavesStorySegment.saves,
                  icon: const Icon(Icons.save_outlined, size: 16),
                  label: Text(
                    isGerman ? '15 Save-Slots (10+5)' : '15 Save Slots (10+5)',
                  ),
                ),
                ButtonSegment<_SavesStorySegment>(
                  value: _SavesStorySegment.story,
                  icon: const Icon(Icons.auto_stories_outlined, size: 16),
                  label: Text(
                    isGerman ? 'Story & Missionen' : 'Story & Missions',
                  ),
                ),
              ],
              selected: <_SavesStorySegment>{_segment},
              onSelectionChanged: (Set<_SavesStorySegment> next) {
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
                  widgetRef: ref,
                  lang: lang,
                  isGerman: isGerman,
                  currentChapter: shield.maxStoryChapter,
                )
              : _buildMissionsView(
                  context: context,
                  widgetRef: ref,
                  lang: lang,
                  isGerman: isGerman,
                ),
        ),
      ],
    );
  }

  Widget _buildSaveSlotsView({
    required BuildContext context,
    required WidgetRef widgetRef,
    required String lang,
    required bool isGerman,
    required int currentChapter,
  }) {
    final AsyncValue<List<SaveSlotModel>> slotsAsync =
        widgetRef.watch(saveSlotsProvider);
    final List<SaveSlotModel> slots =
        slotsAsync.valueOrNull ?? SaveSlotModel.defaultSlots();
    final int occupiedCount =
        slots.where((SaveSlotModel s) => s.isOccupied).length;
    final int lockedCount = slots.where((SaveSlotModel s) => s.isLocked).length;

    return ListView(
      padding: const EdgeInsets.fromLTRB(12, 4, 12, 20),
      children: <Widget>[
        _ChapterAlertBanner(
          chapter: currentChapter,
          isGerman: isGerman,
        ),
        const SizedBox(height: 10),
        Row(
          children: <Widget>[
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
        ...slots.map((SaveSlotModel slot) {
          return Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: _SaveSlotCard(
              slot: slot,
              lang: lang,
              isGerman: isGerman,
              onTap: () => _openSlotEditor(slot),
              onToggleLock: () async {
                HapticFeedback.selectionClick();
                await widgetRef.read(userProgressDbProvider).upsertSaveSlot(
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
    required WidgetRef widgetRef,
    required String lang,
    required bool isGerman,
  }) {
    final List<MissionModel> missions =
        widgetRef.watch(missionsCatalogProvider);
    final Set<String> completedIds =
        widgetRef.watch(completedMissionIdsProvider).valueOrNull ??
            const <String>{};
    final shield = widgetRef.watch(storyShieldProvider);
    final Set<String> sessionUnlocks =
        widgetRef.watch(sessionSpoilerUnlocksProvider);

    final List<MissionModel> filtered = missions.where((MissionModel m) {
      if (_selectedChapterFilter != null &&
          m.chapter != _selectedChapterFilter) {
        return false;
      }
      if (_missionQuery.isNotEmpty && !m.matchesSearch(_missionQuery)) {
        return false;
      }
      return true;
    }).toList(growable: false);

    return Column(
      children: <Widget>[
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 0, 12, 8),
          child: TextField(
            controller: _searchController,
            onChanged: (String value) {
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
            children: <Widget>[
              FilterChip(
                label: Text(
                  isGerman
                      ? 'Alle (${completedIds.length}/${missions.length})'
                      : 'All (${completedIds.length}/${missions.length})',
                ),
                selected: _selectedChapterFilter == null,
                onSelected: (bool _) {
                  HapticFeedback.selectionClick();
                  setState(() => _selectedChapterFilter = null);
                },
              ),
              const SizedBox(width: 8),
              for (int ch = 1; ch <= 5; ch++)
                Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: FilterChip(
                    label: Text(isGerman ? 'Kap. $ch' : 'Ch. $ch'),
                    selected: _selectedChapterFilter == ch,
                    onSelected: (bool selected) {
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
                  separatorBuilder: (BuildContext _, int __) =>
                      const SizedBox(height: 8),
                  itemBuilder: (BuildContext context, int index) {
                    final MissionModel mission = filtered[index];
                    final bool isLocked = !shield.isVisible(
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
                          widgetRef
                              .read(sessionSpoilerUnlocksProvider.notifier)
                              .unlockItem(mission.id);
                        },
                      );
                    }

                    final bool isCompleted = completedIds.contains(mission.id);
                    return _MissionCard(
                      mission: mission,
                      lang: lang,
                      isGerman: isGerman,
                      isCompleted: isCompleted,
                      onToggleCompleted: () async {
                        HapticFeedback.selectionClick();
                        await widgetRef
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
                              widgetRef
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
        children: <Widget>[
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
        children: <Widget>[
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
    final DateTime local = dt.toLocal();
    final String day = local.day.toString().padLeft(2, '0');
    final String month = local.month.toString().padLeft(2, '0');
    final String hour = local.hour.toString().padLeft(2, '0');
    final String minute = local.minute.toString().padLeft(2, '0');
    return '$day.$month. $hour:$minute';
  }

  @override
  Widget build(BuildContext context) {
    final Color roleColor = _roleColor(slot.role);
    final ThemeData theme = Theme.of(context);

    return Card(
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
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
                  children: <Widget>[
                    Row(
                      children: <Widget>[
                        Text(
                          '${slot.role.label.resolve(lang)} · K${slot.chapter}',
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                            color: roleColor,
                          ),
                        ),
                        if (slot.updatedAt != null) ...<Widget>[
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
                    if (slot.note.trim().isNotEmpty) ...<Widget>[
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
    final SaveSlotModel updated = widget.slot.copyWith(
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
    final String lang = ref.watch(appLocaleProvider).languageCode;
    final bool isGerman = lang == 'de';
    final double bottomInset = MediaQuery.of(context).viewInsets.bottom;

    return SafeArea(
      child: Padding(
        padding: EdgeInsets.fromLTRB(20, 14, 20, 20 + bottomInset),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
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
                    : (bool value) => setState(() => _isOccupied = value),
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
                onChanged: (bool value) => setState(() => _isLocked = value),
              ),
              const SizedBox(height: 8),
              SegmentedButton<int>(
                showSelectedIcon: false,
                segments: const <ButtonSegment<int>>[
                  ButtonSegment<int>(value: 1, label: Text('K1')),
                  ButtonSegment<int>(value: 2, label: Text('K2')),
                  ButtonSegment<int>(value: 3, label: Text('K3')),
                  ButtonSegment<int>(value: 4, label: Text('K4')),
                  ButtonSegment<int>(value: 5, label: Text('K5')),
                ],
                selected: <int>{_chapter},
                onSelectionChanged: _isLocked
                    ? null
                    : (Set<int> next) {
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
            children: <Widget>[
              const Icon(
                Icons.shield_outlined,
                color: PalmGridTheme.oceanAccent,
                size: 20,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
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
    final ThemeData theme = Theme.of(context);

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Checkbox(
                  value: isCompleted,
                  activeColor: PalmGridTheme.oceanAccent,
                  onChanged: (bool? _) => onToggleCompleted(),
                ),
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.only(top: 6),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Text(
                          '#${mission.globalOrder} · ${mission.title.bilingual(lang)}',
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
                mission.recommendedSaveSlot != null) ...<Widget>[
              const SizedBox(height: 6),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: <Widget>[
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
            if (mission.ponrWarning.isNotEmpty) ...<Widget>[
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
            if (mission.financialWarning.isNotEmpty) ...<Widget>[
              const SizedBox(height: 4),
              Text(
                'BuckMe: ${mission.financialWarning.resolve(lang)}',
                style: const TextStyle(
                  fontSize: 12,
                  color: Color(0xFFFFD54F),
                ),
              ),
            ],
            if (mission.mechanicsNote.isNotEmpty) ...<Widget>[
              const SizedBox(height: 4),
              Text(
                mission.mechanicsNote.resolve(lang),
                style: theme.textTheme.bodySmall,
              ),
            ],
            if (onJumpToMap != null) ...<Widget>[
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
