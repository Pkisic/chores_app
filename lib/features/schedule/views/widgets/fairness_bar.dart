import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:chores/app/theme.dart';
import 'package:chores/providers/providers.dart';
import 'package:chores/shared/format.dart';
import 'package:chores/features/schedule/state/week_fairness.dart';

/// Who logged how much this week: one segment per member with time, in their
/// colour, and a legend with every member's name and total.
class FairnessBar extends ConsumerWidget {
  final List<MemberShare> shares;

  const FairnessBar({super.key, required this.shares});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final me = ref.watch(currentMemberIdProvider);
    final colors = ref.watch(memberColorsProvider);
    Color colorOf(MemberShare s) =>
        colors[s.member.id] ?? AppColors.textSecondary;
    final withTime = shares.where((s) => s.seconds > 0).toList();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(5),
          child: Container(
            height: 10,
            color: AppColors.surface,
            child: Row(
              children: [
                for (final (i, s) in withTime.indexed) ...[
                  if (i > 0) const SizedBox(width: 3),
                  Expanded(
                    flex: s.seconds,
                    child: ColoredBox(color: colorOf(s)),
                  ),
                ],
              ],
            ),
          ),
        ),
        const SizedBox(height: 8),
        if (withTime.isEmpty)
          const Text(
            'No time logged yet',
            style: TextStyle(fontSize: 13, color: AppColors.textSecondary),
          ),
        Wrap(
          alignment: WrapAlignment.spaceBetween,
          spacing: 16,
          runSpacing: 4,
          children: [
            for (final s in shares)
              Text(
                '${s.member.id == me ? 'You' : s.member.displayName} '
                '${DurationFormat.format(s.seconds)}',
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: colorOf(s),
                ),
              ),
          ],
        ),
      ],
    );
  }
}
