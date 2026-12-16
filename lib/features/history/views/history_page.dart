import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:chores/app/theme.dart';
import 'package:chores/models/models.dart';
import 'package:chores/providers/providers.dart';
import 'package:chores/shared/format.dart';
import 'package:chores/shared/week.dart';
import 'package:chores/shared/widgets.dart';
import 'package:chores/features/history/state/history_groups.dart';
import 'package:chores/features/schedule/state/week_providers.dart';
import 'package:chores/features/schedule/views/widgets/session_editing.dart';

class HistoryPage extends ConsumerWidget {
  const HistoryPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final logsAsync = ref.watch(completedLogsProvider);
    final choresAsync = ref.watch(choresProvider);
    final membersAsync = ref.watch(membersProvider);

    return Scaffold(
      body: Column(
        children: [
          const GradientHeader(
            title: 'History',
            bottom: Padding(
              padding: EdgeInsets.only(top: 6),
              child: Text(
                'Tap a time to fix or delete it.',
                style: TextStyle(fontSize: 13, color: AppColors.textSecondary),
              ),
            ),
          ),
          Expanded(
            child: logsAsync.when(
              data: (logs) => choresAsync.when(
                data: (chores) => membersAsync.when(
                  data: (members) =>
                      _buildHistory(ref, logs, chores, members),
                  loading: () => const LoadingIndicator(),
                  error: (e, _) => ErrorDisplay(message: e.toString()),
                ),
                loading: () => const LoadingIndicator(),
                error: (e, _) => ErrorDisplay(message: e.toString()),
              ),
              loading: () => const LoadingIndicator(),
              error: (e, _) => ErrorDisplay(message: e.toString()),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildHistory(
    WidgetRef ref,
    List<TimeLog> logs,
    List<Chore> chores,
    List<Member> members,
  ) {
    final choreMap = {for (final c in chores) c.id: c};
    final days = [
      for (final day in groupHistory(logs))
        (day.date, [
          for (final e in day.entries)
            if (choreMap[e.choreId] != null) e,
        ]),
    ].where((d) => d.$2.isNotEmpty).toList();
    if (days.isEmpty) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.history,
                size: 64, color: AppColors.textHint.withAlpha(100)),
            const SizedBox(height: 16),
            const Text(
              'No completed chores yet.\nStart a timer to log your first!',
              textAlign: TextAlign.center,
              style: TextStyle(color: AppColors.textSecondary, fontSize: 16),
            ),
          ],
        ),
      );
    }

    final memberMap = {for (final m in members) m.id: m};
    final today = ref.watch(todayProvider);
    final lastWeek = WeekId.shift(ref.watch(currentWeekIdProvider), -1);
    final dateFmt = DateFormat('EEEE, MMM d');

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
      children: [
        for (final (i, (date, entries)) in days.indexed) ...[
          Padding(
            padding: EdgeInsets.fromLTRB(4, i == 0 ? 6 : 18, 4, 10),
            child: Text(
              date == today ? 'Today' : dateFmt.format(date),
              style: const TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w700,
                color: AppColors.textPrimary,
              ),
            ),
          ),
          Material(
            color: AppColors.card,
            borderRadius: BorderRadius.circular(18),
            clipBehavior: Clip.antiAlias,
            child: Column(
              children: [
                for (final (j, entry) in entries.indexed)
                  _HistoryRow(
                    entry: entry,
                    chore: choreMap[entry.choreId]!,
                    memberMap: memberMap,
                    divider: j < entries.length - 1,
                  ),
              ],
            ),
          ),
        ],
        const SizedBox(height: 16),
        _LastWeekCard(totals: weekTotals(logs, members, lastWeek)),
      ],
    );
  }
}

/// One item: who did it, how, and its total time. The time opens the
/// sessions sheet to fix or delete sessions.
class _HistoryRow extends ConsumerWidget {
  final HistoryEntry entry;
  final Chore chore;
  final Map<String, Member> memberMap;
  final bool divider;

  const _HistoryRow({
    required this.entry,
    required this.chore,
    required this.memberMap,
    required this.divider,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final me = ref.watch(currentMemberIdProvider);
    final colors = ref.watch(memberColorsProvider);
    final byPerson = entry.secondsByPerson;
    final top = byPerson.entries.reduce((a, b) => b.value > a.value ? b : a).key;
    final color = colors[top] ?? AppColors.textSecondary;
    final names = byPerson.keys
        .map((id) => id == me ? 'You' : memberMap[id]?.displayName ?? '?')
        .join(' & ');
    final count = entry.sessions.length;
    final detail = count > 1
        ? '$names, $count sessions'
        : entry.sessions.single.source == TimeLogSource.manual
            ? '$names, added by hand'
            : names;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: divider
          ? const BoxDecoration(
              border: Border(bottom: BorderSide(color: AppColors.divider)))
          : null,
      child: Row(
        children: [
          Container(
            width: 10,
            height: 10,
            decoration: BoxDecoration(color: color, shape: BoxShape.circle),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  chore.name,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w600,
                    color: AppColors.textPrimary,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  detail,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontSize: 12, color: color),
                ),
              ],
            ),
          ),
          const SizedBox(width: 12),
          TextButton(
            onPressed: () => showModalBottomSheet<void>(
              context: context,
              isScrollControlled: true,
              backgroundColor: Colors.transparent,
              builder: (_) =>
                  SessionsSheet(weekId: entry.weekId, itemId: entry.itemId),
            ),
            style: TextButton.styleFrom(
              backgroundColor: AppColors.surfaceLight,
              foregroundColor: AppColors.textPrimary,
              minimumSize: const Size(0, 44),
              padding: const EdgeInsets.symmetric(horizontal: 12),
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12)),
              textStyle: const TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w700,
                fontFeatures: [FontFeature.tabularFigures()],
              ),
            ),
            child: Text(DurationFormat.short(entry.totalSeconds)),
          ),
        ],
      ),
    );
  }
}

/// A bar per member for last week's time; the longest bar is full width.
class _LastWeekCard extends ConsumerWidget {
  final List<(Member, int)> totals;

  const _LastWeekCard({required this.totals});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final me = ref.watch(currentMemberIdProvider);
    final colors = ref.watch(memberColorsProvider);
    // me first, as on Schedule; the rest keep their order
    final ordered = [
      ...totals.where((t) => t.$1.id == me),
      ...totals.where((t) => t.$1.id != me),
    ];
    final most = totals.fold(0, (m, t) => t.$2 > m ? t.$2 : m);

    return Container(
      key: const Key('last-week'),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(18),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Text(
            'Last week, time on chores',
            style: TextStyle(fontSize: 13, color: AppColors.textSecondary),
          ),
          for (final (member, seconds) in ordered) ...[
            const SizedBox(height: 10),
            Row(
              children: [
                SizedBox(
                  width: 64,
                  child: Text(
                    member.id == me ? 'You' : member.displayName,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 13,
                      color: colors[member.id] ?? AppColors.textSecondary,
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Container(
                    height: 10,
                    alignment: Alignment.centerLeft,
                    decoration: BoxDecoration(
                      color: AppColors.surfaceLight,
                      borderRadius: BorderRadius.circular(5),
                    ),
                    child: FractionallySizedBox(
                      widthFactor: most == 0 ? 0 : seconds / most,
                      child: Container(
                        decoration: BoxDecoration(
                          color: colors[member.id] ?? AppColors.textSecondary,
                          borderRadius: BorderRadius.circular(5),
                        ),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                ConstrainedBox(
                  constraints: const BoxConstraints(minWidth: 52),
                  child: Text(
                    DurationFormat.short(seconds),
                    textAlign: TextAlign.right,
                    style: const TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                      color: AppColors.textPrimary,
                      fontFeatures: [FontFeature.tabularFigures()],
                    ),
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}
