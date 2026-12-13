import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../app.dart';
import '../config/app_config.dart';
import '../providers/map_filter_provider.dart';
import '../providers/story_shield_provider.dart';
import 'code_vault_screen.dart';
import 'device_legal_screen.dart';
import 'map_screen.dart';
import 'progress_guides_screen.dart';
import 'saves_story_screen.dart';

typedef IntSegment = ButtonSegment<int>;

class ShellScreen extends ConsumerStatefulWidget {
  const ShellScreen({super.key});

  @override
  ConsumerState<ShellScreen> createState() => _ShellScreenState();
}

class _ShellScreenState extends ConsumerState<ShellScreen> {
  int _selectedIndex = 0;

  static const List<Widget> _tabs = [
    MapScreen(),
    CodeVaultScreen(),
    SavesStoryScreen(),
    ProgressGuidesScreen(),
    DeviceLegalScreen(),
  ];

  void _openStoryShieldSheet(BuildContext context) {
    HapticFeedback.selectionClick();
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: PalmGridTheme.surfaceBg,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
      ),
      builder: (sheetContext) {
        return const _StoryShieldBottomSheet();
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final isGerman = ref.watch(appLocaleProvider).languageCode == 'de';
    final shield = ref.watch(storyShieldProvider);

    ref.listen<String?>(mapFocusRequestProvider, (prev, next) {
      if (next != null && next.isNotEmpty && _selectedIndex != 0) {
        setState(() => _selectedIndex = 0);
      }
    });

    return Scaffold(
      appBar: AppBar(
        title: const Text(AppConfig.appNameUpper),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 12),
            child: ActionChip(
              avatar: Icon(
                Icons.shield_outlined,
                size: 16,
                color: shield.maxStoryChapter < 5
                    ? PalmGridTheme.oceanAccent
                    : PalmGridTheme.coralAccent,
              ),
              label: Text(
                isGerman
                    ? 'Kap. ${shield.maxStoryChapter} · T${shield.maxSpoilerTier}'
                    : 'Ch. ${shield.maxStoryChapter} · T${shield.maxSpoilerTier}',
              ),
              onPressed: () => _openStoryShieldSheet(context),
            ),
          ),
        ],
      ),
      body: IndexedStack(
        index: _selectedIndex,
        children: _tabs,
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _selectedIndex,
        onDestinationSelected: (index) {
          if (index == _selectedIndex) return;
          HapticFeedback.selectionClick();
          setState(() => _selectedIndex = index);
        },
        destinations: [
          NavigationDestination(
            icon: const Icon(Icons.map_outlined),
            selectedIcon: const Icon(Icons.map),
            label: isGerman ? 'Karte' : 'Map',
          ),
          NavigationDestination(
            icon: const Icon(Icons.dialpad_outlined),
            selectedIcon: const Icon(Icons.dialpad),
            label: isGerman ? 'Codes' : 'Vault',
          ),
          NavigationDestination(
            icon: const Icon(Icons.save_outlined),
            selectedIcon: const Icon(Icons.save),
            label: isGerman ? 'Saves' : 'Saves',
          ),
          NavigationDestination(
            icon: const Icon(Icons.checklist_outlined),
            selectedIcon: const Icon(Icons.checklist),
            label: isGerman ? '100 %' : 'Guides',
          ),
          NavigationDestination(
            icon: const Icon(Icons.tune_outlined),
            selectedIcon: const Icon(Icons.tune),
            label: isGerman ? 'Gerät' : 'Device',
          ),
        ],
      ),
    );
  }
}

class _StoryShieldBottomSheet extends ConsumerStatefulWidget {
  const _StoryShieldBottomSheet();

  @override
  ConsumerState<_StoryShieldBottomSheet> createState() =>
      _StoryShieldBottomSheetState();
}

class _StoryShieldBottomSheetState
    extends ConsumerState<_StoryShieldBottomSheet> {
  static const List<IntSegment> _chapterSegments = [
    IntSegment(value: 1, label: Text('K1')),
    IntSegment(value: 2, label: Text('K2')),
    IntSegment(value: 3, label: Text('K3')),
    IntSegment(value: 4, label: Text('K4')),
    IntSegment(value: 5, label: Text('K5')),
  ];

  @override
  Widget build(BuildContext context) {
    final isGerman = ref.watch(appLocaleProvider).languageCode == 'de';
    final shield = ref.watch(storyShieldProvider);
    final theme = Theme.of(context);

    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 14, 20, 22),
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
            const SizedBox(height: 14),
            Row(
              children: [
                const Icon(
                  Icons.shield,
                  size: 20,
                  color: PalmGridTheme.oceanAccent,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    isGerman
                        ? 'Globaler Story-Shield (Spoiler-Filter)'
                        : 'Global Story-Shield (Spoiler Filter)',
                    style: theme.textTheme.titleLarge,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 6),
            Text(
              isGerman
                  ? 'Steuert gleichzeitig Karte, Code-Tresor, Missionen, Trophäen und Bug-Hinweise.'
                  : 'Simultaneously filters Map, Code Vault, Missions, Trophies and Bug Fixes.',
              style: theme.textTheme.bodySmall,
            ),
            const SizedBox(height: 16),
            Text(
              isGerman
                  ? 'Aktuelles Story-Kapitel (1–5)'
                  : 'Current Story Chapter (1–5)',
              style: theme.textTheme.titleMedium,
            ),
            const SizedBox(height: 8),
            SegmentedButton<int>(
              showSelectedIcon: false,
              segments: _chapterSegments,
              selected: {shield.maxStoryChapter},
              onSelectionChanged: (selection) {
                HapticFeedback.selectionClick();
                ref.read(storyShieldProvider.notifier).setChapter(
                      selection.first,
                    );
              },
            ),
            const SizedBox(height: 16),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: Text(
                isGerman
                    ? 'Mystery-Modus auf der Karte'
                    : 'Mystery Mode on Map',
                style: theme.textTheme.titleMedium,
              ),
              subtitle: Text(
                isGerman
                    ? 'Zeigt gesperrte Pins neutral statt komplett ausgeblendet.'
                    : 'Displays locked pins neutrally instead of hiding them.',
                style: theme.textTheme.bodySmall,
              ),
              value: shield.mysteryMode,
              activeThumbColor: PalmGridTheme.oceanAccent,
              onChanged: (enabled) {
                HapticFeedback.selectionClick();
                ref.read(storyShieldProvider.notifier).setMysteryMode(enabled);
              },
            ),
          ],
        ),
      ),
    );
  }
}
