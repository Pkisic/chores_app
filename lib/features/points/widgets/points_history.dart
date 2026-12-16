import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:chores/app/theme.dart';
import 'package:chores/features/points/widgets/section_card.dart';
import 'package:chores/models/models.dart';
import 'package:chores/providers/providers.dart';
import 'package:chores/shared/format.dart';

/// Everyone's last 30 earnings, newest first, in the earner's colour. I can
/// delete my own Did-it-again entries; item entries only go by reopening.
class PointsHistory extends ConsumerWidget {
  const PointsHistory({super.key});

  static final _date = DateFormat('MMM d');

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final me = ref.watch(currentMemberIdProvider);
    final entries = (ref.watch(pointEntriesProvider).valueOrNull ?? const [])
        .take(30)
        .toList();
    final colors = ref.watch(memberColorsProvider);
    return SectionCard(
      title: 'Points history',
      children: [
        if (entries.isEmpty)
          const Padding(
            padding: EdgeInsets.only(top: 8),
            child: Text('No points yet', style: sectionHintStyle),
          ),
        for (final e in entries)
          ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 44),
            child: Row(
              children: [
                Container(
                  width: 12,
                  height: 12,
                  decoration: BoxDecoration(
                    color: colors[e.personId] ?? AppColors.textHint,
                    shape: BoxShape.circle,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(e.choreName,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                          fontSize: 15, color: AppColors.textPrimary)),
                ),
                Text('+${e.points}',
                    style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                        color: colors[e.personId] ?? AppColors.textHint)),
                const SizedBox(width: 10),
                Text(_date.format(e.at), style: sectionHintStyle),
                if (e.source == PointSource.extra && e.personId == me)
                  IconButton(
                    tooltip: 'Delete entry',
                    onPressed: () => _delete(context, ref, e),
                    icon: const Icon(Icons.delete_outline,
                        size: 20, color: AppColors.textSecondary),
                  ),
              ],
            ),
          ),
      ],
    );
  }

  Future<void> _delete(BuildContext context, WidgetRef ref, PointEntry e) async {
    final ok = await confirmDelete(context,
        title: 'Delete entry?',
        message: 'Remove "${e.choreName}" (+${e.points})? '
            'You lose ${formatPoints(e.points)}.');
    if (!ok || !context.mounted) return;
    final hid = ref.read(householdIdProvider);
    if (hid == null) return;
    writeOrSnack(context, ref.read(pointsRepoProvider).deleteExtra(hid, e.id));
  }
}
