import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

class HubTab {
  const HubTab({required this.label, required this.icon, required this.child});

  final String label;
  final IconData icon;
  final Widget child;
}

/// Segment-Leiste über mehreren Unter-Apps; alle Tabs bleiben im Speicher.
class HubTabbedHost extends StatelessWidget {
  const HubTabbedHost({
    required this.tabs,
    required this.selected,
    required this.onChanged,
    super.key,
  });

  final List<HubTab> tabs;
  final int selected;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 10, 12, 0),
          child: SizedBox(
            width: double.infinity,
            child: SegmentedButton<int>(
              showSelectedIcon: false,
              segments: [
                for (var i = 0; i < tabs.length; i++)
                  ButtonSegment(
                    value: i,
                    icon: Icon(tabs[i].icon, size: 16),
                    label: Text(
                      tabs[i].label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
              ],
              selected: {selected},
              onSelectionChanged: (next) {
                HapticFeedback.selectionClick();
                onChanged(next.first);
              },
            ),
          ),
        ),
        Expanded(
          child: IndexedStack(
            index: selected,
            children: [
              for (var index = 0; index < tabs.length; index++)
                TickerMode(
                  enabled: index == selected,
                  child: tabs[index].child,
                ),
            ],
          ),
        ),
      ],
    );
  }
}
