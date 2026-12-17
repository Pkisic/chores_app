import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:chores/app/theme.dart';
import 'package:chores/features/points/widgets/section_card.dart';
import 'package:chores/models/models.dart';
import 'package:chores/providers/providers.dart';

/// Everyone's last 30 earnings and given rewards, newest first, in the
/// earner's or redeemer's colour. Read-only: earnings go by reopening.
class PointsHistory extends ConsumerWidget {
  const PointsHistory({super.key});

  static final _date = DateFormat('MMM d');

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final names = {
      for (final m in ref.watch(membersProvider).valueOrNull ?? const <Member>[])
        m.id: m.displayName
    };
    final rows = <({String person, String label, int points, DateTime at})>[
      for (final e in ref.watch(pointEntriesProvider).valueOrNull ?? const <PointEntry>[])
        (person: e.personId, label: e.choreName, points: e.points, at: e.at),
      for (final r in ref.watch(redemptionsProvider).valueOrNull ?? const <Redemption>[])
        if (r.status == RedemptionStatus.done)
          (
            person: r.by,
            label: '${r.title} (from ${names[r.forId] ?? 'someone'})',
            points: -r.cost,
            at: r.doneAt ?? r.createdAt,
          ),
    ]..sort((a, b) => b.at.compareTo(a.at));
    final colors = ref.watch(memberColorsProvider);
    return SectionCard(
      title: 'Points history',
      children: [
        if (rows.isEmpty)
          const Padding(
            padding: EdgeInsets.only(top: 8),
            child: Text('No points yet', style: sectionHintStyle),
          ),
        for (final e in rows.take(30))
          ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 44),
            child: Row(
              children: [
                Container(
                  width: 12,
                  height: 12,
                  decoration: BoxDecoration(
                    color: colors[e.person] ?? AppColors.textHint,
                    shape: BoxShape.circle,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(e.label,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                          fontSize: 15, color: AppColors.textPrimary)),
                ),
                Text(e.points < 0 ? '−${-e.points}' : '+${e.points}',
                    style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                        color: colors[e.person] ?? AppColors.textHint)),
                const SizedBox(width: 10),
                Text(_date.format(e.at), style: sectionHintStyle),
              ],
            ),
          ),
      ],
    );
  }
}
