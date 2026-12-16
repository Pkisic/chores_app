import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:chores/app/theme.dart';
import 'package:chores/features/points/state/balances.dart';
import 'package:chores/features/points/widgets/reward_form_sheet.dart';
import 'package:chores/features/points/widgets/section_card.dart';
import 'package:chores/models/models.dart';
import 'package:chores/providers/providers.dart';
import 'package:chores/shared/format.dart';
import 'package:chores/shared/member_colors.dart';

/// The household's rewards: add, edit, delete, and redeem for someone else.
class RewardsSection extends ConsumerWidget {
  const RewardsSection({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final me = ref.watch(currentMemberIdProvider);
    final rewards = [...?ref.watch(rewardsProvider).valueOrNull]
      ..sort((a, b) => a.cost.compareTo(b.cost)); // cheapest first
    final balance = ref.watch(balancesProvider).valueOrNull?[me] ?? 0;
    final others = (ref.watch(activeMembersProvider).valueOrNull ?? const [])
        .where((m) => m.id != me)
        .toList();
    final color = ref.watch(memberColorsProvider)[me] ?? AppColors.primary;

    return SectionCard(
      title: 'Rewards',
      action: TextButton.icon(
        onPressed: () => _openForm(context),
        style: TextButton.styleFrom(
            minimumSize: const Size(0, 44), foregroundColor: color),
        icon: const Icon(Icons.add, size: 20),
        label: const Text('Add reward'),
      ),
      children: [
        if (rewards.isEmpty)
          const Padding(
            padding: EdgeInsets.only(top: 8),
            child: Text('No rewards yet', style: sectionHintStyle),
          ),
        for (final r in rewards)
          Padding(
            padding: const EdgeInsets.only(top: 12),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(r.title,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                              fontSize: 15, color: AppColors.textPrimary)),
                      Text(formatPts(r.cost),
                          style: const TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                              color: AppColors.accent)),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                ElevatedButton(
                  onPressed: others.isEmpty || balance < r.cost
                      ? null
                      : () => _redeem(context, ref, r, others),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: color,
                    foregroundColor: onMemberColor(color),
                    minimumSize: const Size(0, 44),
                    padding: const EdgeInsets.symmetric(horizontal: 14),
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12)),
                  ),
                  child: const Text('Redeem'),
                ),
                PopupMenuButton<bool>(
                  tooltip: 'Reward actions',
                  color: AppColors.surface,
                  icon: const Icon(Icons.more_vert,
                      color: AppColors.textSecondary),
                  onSelected: (edit) => edit
                      ? _openForm(context, reward: r)
                      : _delete(context, ref, r),
                  itemBuilder: (_) => const [
                    PopupMenuItem(value: true, child: Text('Edit')),
                    PopupMenuItem(value: false, child: Text('Delete')),
                  ],
                ),
              ],
            ),
          ),
        if (rewards.isNotEmpty && others.isEmpty)
          const Padding(
            padding: EdgeInsets.only(top: 10),
            child: Text('Nobody else to redeem for yet', style: sectionHintStyle),
          ),
      ],
    );
  }

  void _openForm(BuildContext context, {Reward? reward}) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => RewardFormSheet(reward: reward),
    );
  }

  Future<void> _delete(BuildContext context, WidgetRef ref, Reward r) async {
    final ok = await confirmDelete(context,
        title: 'Delete reward?',
        message: 'Remove "${r.title}"? Open redemptions keep it.');
    if (!ok || !context.mounted) return;
    final hid = ref.read(householdIdProvider);
    if (hid == null) return;
    writeOrSnack(context, ref.read(rewardRepoProvider).deleteReward(hid, r.id));
  }

  /// The target is the only other active member, or picked from a sheet.
  Future<void> _redeem(BuildContext context, WidgetRef ref, Reward reward,
      List<Member> others) async {
    final colors = ref.read(memberColorsProvider);
    final forId = others.length == 1
        ? others.single.id
        : await showModalBottomSheet<String>(
            context: context,
            backgroundColor: AppColors.surface,
            builder: (sheet) => SafeArea(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const ListTile(
                      title: Text('Who is it for?', style: sectionTitleStyle)),
                  for (final m in others)
                    ListTile(
                      leading: CircleAvatar(
                          radius: 6, backgroundColor: colors[m.id]),
                      title: Text(m.displayName,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(color: AppColors.textPrimary)),
                      onTap: () => Navigator.pop(sheet, m.id),
                    ),
                ],
              ),
            ),
          );
    if (forId == null || !context.mounted) return;
    final hid = ref.read(householdIdProvider);
    final me = ref.read(currentMemberIdProvider);
    if (hid == null || me == null) return;
    writeOrSnack(
      context,
      ref.read(rewardRepoProvider).redeem(hid,
          reward: reward, by: me, forId: forId, at: ref.read(clockProvider)()),
      // The rules deny a redeem whose title or cost is no longer current.
      message: (e) => e is FirebaseException && e.code == 'permission-denied'
          ? 'This reward just changed, try again'
          : 'Could not save: $e',
    );
  }
}
