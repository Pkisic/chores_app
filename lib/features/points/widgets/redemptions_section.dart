import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:chores/app/theme.dart';
import 'package:chores/features/points/widgets/section_card.dart';
import 'package:chores/models/models.dart';
import 'package:chores/providers/providers.dart';
import 'package:chores/shared/format.dart';

/// "To give": redemptions others made that I owe, with a Given button.
/// Hidden when there are none.
class ToGiveSection extends ConsumerWidget {
  const ToGiveSection({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final me = ref.watch(currentMemberIdProvider);
    final open = (ref.watch(redemptionsProvider).valueOrNull ?? const [])
        .where((r) => r.forId == me && r.status != RedemptionStatus.done)
        .toList();
    if (open.isEmpty) return const SizedBox.shrink();
    final names = _names(ref);
    final color = ref.watch(memberColorsProvider)[me] ?? AppColors.primary;
    return SectionCard(
      title: 'To give',
      children: [
        for (final r in open)
          _RedemptionRow(
            redemption: r,
            subtitle: 'For ${names[r.by] ?? 'someone'}',
            trailing: OutlinedButton(
              onPressed: () => _give(context, ref, r),
              style: compactButtonStyle(color),
              child: const Text('Given'),
            ),
          ),
      ],
    );
  }

  void _give(BuildContext context, WidgetRef ref, Redemption r) {
    final hid = ref.read(householdIdProvider);
    if (hid == null) return;
    writeOrSnack(context,
        ref.read(rewardRepoProvider).markDone(hid, r.id, ref.read(clockProvider)()));
  }
}

/// "Your redemptions": what I redeemed and haven't got yet, with Cancel (a
/// refund). Given ones move to Points history. Hidden when there are none.
class YourRedemptionsSection extends ConsumerWidget {
  const YourRedemptionsSection({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final me = ref.watch(currentMemberIdProvider);
    final mine = (ref.watch(redemptionsProvider).valueOrNull ?? const [])
        .where((r) => r.by == me && r.status != RedemptionStatus.done)
        .toList();
    if (mine.isEmpty) return const SizedBox.shrink();
    final names = _names(ref);
    return SectionCard(
      title: 'Your redemptions',
      children: [
        for (final r in mine)
          _RedemptionRow(
            redemption: r,
            subtitle: 'From ${names[r.forId] ?? 'someone'}',
            trailing: TextButton(
              onPressed: () {
                final hid = ref.read(householdIdProvider);
                if (hid == null) return;
                writeOrSnack(
                    context, ref.read(rewardRepoProvider).cancel(hid, r.id));
              },
              style: TextButton.styleFrom(
                minimumSize: const Size(44, 44),
                foregroundColor: AppColors.primaryLight,
              ),
              child: const Text('Cancel'),
            ),
          ),
      ],
    );
  }
}

/// Names of everyone, including members who left.
Map<String, String> _names(WidgetRef ref) => {
      for (final m in ref.watch(membersProvider).valueOrNull ?? const <Member>[])
        m.id: m.displayName
    };

class _RedemptionRow extends StatelessWidget {
  final Redemption redemption;
  final String subtitle;
  final Widget trailing;

  const _RedemptionRow(
      {required this.redemption,
      required this.subtitle,
      required this.trailing});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 12),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(redemption.title,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                        fontSize: 15, color: AppColors.textPrimary)),
                Text('$subtitle · ${formatPts(redemption.cost)}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: sectionHintStyle),
              ],
            ),
          ),
          const SizedBox(width: 8),
          trailing,
        ],
      ),
    );
  }
}
