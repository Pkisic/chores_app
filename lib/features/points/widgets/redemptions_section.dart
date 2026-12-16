import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:chores/app/theme.dart';
import 'package:chores/features/points/widgets/section_card.dart';
import 'package:chores/models/models.dart';
import 'package:chores/providers/providers.dart';
import 'package:chores/shared/format.dart';

/// "For you": open redemptions where I'm the target, to accept then mark done.
/// Hidden when there are none.
class ForYouSection extends ConsumerWidget {
  const ForYouSection({super.key});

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
      title: 'For you',
      children: [
        for (final r in open)
          _RedemptionRow(
            redemption: r,
            subtitle: 'From ${names[r.by] ?? 'someone'}',
            trailing: OutlinedButton(
              onPressed: () => _advance(context, ref, r),
              style: compactButtonStyle(color),
              child: Text(r.status == RedemptionStatus.requested
                  ? 'Accept'
                  : 'Mark done'),
            ),
          ),
      ],
    );
  }

  void _advance(BuildContext context, WidgetRef ref, Redemption r) {
    final hid = ref.read(householdIdProvider);
    if (hid == null) return;
    final repo = ref.read(rewardRepoProvider);
    final now = ref.read(clockProvider)();
    writeOrSnack(
        context,
        r.status == RedemptionStatus.requested
            ? repo.accept(hid, r.id, now)
            : repo.markDone(hid, r.id, now));
  }
}

/// "Your redemptions": everything I redeemed, with its status. Cancel
/// (a refund) while requested, or at any status once the target has left.
/// Hidden when there are none.
class YourRedemptionsSection extends ConsumerWidget {
  const YourRedemptionsSection({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final me = ref.watch(currentMemberIdProvider);
    final mine = (ref.watch(redemptionsProvider).valueOrNull ?? const [])
        .where((r) => r.by == me)
        .toList();
    if (mine.isEmpty) return const SizedBox.shrink();
    final names = _names(ref);
    final active = {
      for (final m in ref.watch(activeMembersProvider).valueOrNull ?? const [])
        m.id
    };
    return SectionCard(
      title: 'Your redemptions',
      children: [
        for (final r in mine)
          _RedemptionRow(
            redemption: r,
            subtitle: 'For ${names[r.forId] ?? 'someone'}',
            trailing: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                _StatusChip(r.status),
                if (r.status == RedemptionStatus.requested ||
                    !active.contains(r.forId))
                  TextButton(
                    onPressed: () {
                      final hid = ref.read(householdIdProvider);
                      if (hid == null) return;
                      writeOrSnack(context,
                          ref.read(rewardRepoProvider).cancel(hid, r.id));
                    },
                    style: TextButton.styleFrom(
                      minimumSize: const Size(44, 44),
                      foregroundColor: AppColors.primaryLight,
                    ),
                    child: const Text('Cancel'),
                  ),
              ],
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

class _StatusChip extends StatelessWidget {
  final RedemptionStatus status;
  const _StatusChip(this.status);

  @override
  Widget build(BuildContext context) {
    final (label, color) = switch (status) {
      RedemptionStatus.requested => ('Requested', AppColors.warning),
      RedemptionStatus.accepted => ('Accepted', AppColors.accent),
      RedemptionStatus.done => ('Done', AppColors.success),
    };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: color.withAlpha(40),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Text(label,
          style: TextStyle(
              fontSize: 12, fontWeight: FontWeight.w600, color: color)),
    );
  }
}
