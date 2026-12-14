import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../providers/session_profile_provider.dart';
import '../providers/vice_cash_provider.dart';
import '../services/ifruit_feedback_service.dart';

/// „Daily Leonida Contracts“: 3 automatisch erkannte Tagesaufträge mit
/// 1-Tap-Claim für Vice-Cash.
class DailyContractsCard extends ConsumerStatefulWidget {
  const DailyContractsCard({this.collapsible = false, super.key});

  /// Einklappbare, kompakte Variante (startet eingeklappt).
  final bool collapsible;

  @override
  ConsumerState<DailyContractsCard> createState() => _DailyContractsCardState();
}

class _DailyContractsCardState extends ConsumerState<DailyContractsCard> {
  Timer? _midnightWatch;
  late bool _expanded;

  @override
  void initState() {
    super.initState();
    _expanded = !widget.collapsible;
    _midnightWatch = Timer.periodic(const Duration(minutes: 1), (_) {
      ref.read(dailyContractsProvider.notifier).refreshDay();
    });
  }

  @override
  void dispose() {
    _midnightWatch?.cancel();
    super.dispose();
  }

  IconData _icon(ContractKind kind) => switch (kind) {
        ContractKind.vaultCrack => Icons.lock_open_rounded,
        ContractKind.raceWin => Icons.flag_rounded,
        ContractKind.pinCheck => Icons.pin_drop_rounded,
      };

  Future<void> _claim(DailyContract contract) async {
    final feedback = ref.read(iFruitFeedbackProvider);
    final messenger = ScaffoldMessenger.of(context);
    final ok =
        await ref.read(dailyContractsProvider.notifier).claim(contract.kind);
    if (!mounted) return;
    if (ok) {
      feedback.success();
      messenger.showSnackBar(
        SnackBar(
          content: Text('Auftrag erfüllt: +${formatViceCash(contract.reward)}'),
        ),
      );
    } else {
      feedback.failure();
    }
  }

  @override
  Widget build(BuildContext context) {
    final contracts = ref.watch(dailyContractsProvider);
    final accent = Color(
      ref.watch(sessionProfileProvider).hubAccentTheme.colorValue,
    );
    final doneCount = contracts.where((c) => c.claimed).length;
    return Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: widget.collapsible
            ? const EdgeInsets.symmetric(horizontal: 12, vertical: 4)
            : const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            InkWell(
              onTap: widget.collapsible
                  ? () => setState(() => _expanded = !_expanded)
                  : null,
              child: Padding(
                padding: widget.collapsible
                    ? const EdgeInsets.symmetric(vertical: 8)
                    : EdgeInsets.zero,
                child: Row(
              children: [
                Icon(Icons.assignment_turned_in_outlined,
                    size: 18, color: accent),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Daily Leonida Contracts',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: accent,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                ),
                Text(
                  '$doneCount/${contracts.length}',
                  style: const TextStyle(fontWeight: FontWeight.w800),
                ),
                if (widget.collapsible)
                  Icon(
                    _expanded ? Icons.expand_less : Icons.expand_more,
                    color: accent,
                  ),
              ],
                ),
              ),
            ),
            if (_expanded) ...[
              const SizedBox(height: 8),
              for (final contract in contracts) ...[
                _ContractRow(
                  contract: contract,
                  icon: _icon(contract.kind),
                  accent: accent,
                  onClaim: () => _claim(contract),
                ),
                if (contract != contracts.last) const SizedBox(height: 8),
              ],
              if (widget.collapsible) const SizedBox(height: 8),
            ],
          ],
        ),
      ),
    );
  }
}

class _ContractRow extends StatelessWidget {
  const _ContractRow({
    required this.contract,
    required this.icon,
    required this.accent,
    required this.onClaim,
  });

  final DailyContract contract;
  final IconData icon;
  final Color accent;
  final VoidCallback onClaim;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Row(
      children: [
        Icon(
          contract.claimed ? Icons.check_circle : icon,
          size: 20,
          color: contract.claimed ? const Color(0xFF6BFF9E) : accent,
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                contract.title,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: theme.textTheme.bodyMedium?.copyWith(
                  fontWeight: FontWeight.w700,
                  decoration:
                      contract.claimed ? TextDecoration.lineThrough : null,
                ),
              ),
              const SizedBox(height: 4),
              ClipRRect(
                borderRadius: BorderRadius.circular(4),
                child: LinearProgressIndicator(
                  value: contract.progress / contract.target,
                  minHeight: 5,
                  color: accent,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                '${contract.progress}/${contract.target} · '
                '${formatViceCash(contract.reward)}',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: theme.textTheme.bodySmall,
              ),
            ],
          ),
        ),
        const SizedBox(width: 8),
        if (contract.claimed)
          const Text('Erledigt', style: TextStyle(fontSize: 12))
        else
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: accent,
              foregroundColor: Colors.black,
              visualDensity: VisualDensity.compact,
            ),
            onPressed: contract.claimable ? onClaim : null,
            child: const Text('Abholen'),
          ),
      ],
    );
  }
}
