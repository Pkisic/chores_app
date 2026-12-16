import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:chores/app/theme.dart';
import 'package:chores/features/points/state/balances.dart';
import 'package:chores/features/points/widgets/section_card.dart';
import 'package:chores/providers/providers.dart';
import 'package:chores/shared/format.dart';

/// My points balance, in my colour. Can be negative after an undo.
class BalanceCard extends ConsumerWidget {
  const BalanceCard({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final me = ref.watch(currentMemberIdProvider);
    final balance = ref.watch(balancesProvider).valueOrNull?[me] ?? 0;
    final color = ref.watch(memberColorsProvider)[me] ?? AppColors.primary;
    return SectionCard(
      title: 'Your points',
      children: [
        const SizedBox(height: 4),
        Row(
          crossAxisAlignment: CrossAxisAlignment.baseline,
          textBaseline: TextBaseline.alphabetic,
          children: [
            Text(
              balance < 0 ? '−${-balance}' : '$balance',
              style: TextStyle(
                  fontSize: 44, fontWeight: FontWeight.w800, color: color),
            ),
            const SizedBox(width: 8),
            Text(pointWord(balance),
                style: sectionHintStyle.copyWith(fontSize: 15)),
          ],
        ),
      ],
    );
  }
}
