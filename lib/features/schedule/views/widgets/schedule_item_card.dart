import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:chores/app/theme.dart';
import 'package:chores/models/models.dart';
import 'package:chores/providers/providers.dart';
import 'package:chores/shared/constants.dart';
import 'package:chores/shared/format.dart';
import 'package:chores/shared/member_colors.dart';
import 'package:chores/features/schedule/state/timer_controller.dart';
import 'package:chores/features/schedule/state/week_board.dart';
import 'package:chores/features/schedule/views/widgets/add_time_dialog.dart';
import 'package:chores/features/schedule/views/widgets/elapsed_text.dart';
import 'package:chores/features/schedule/views/widgets/session_editing.dart';

/// One scheduled item (chore × day × week) with its timer and done state.
///
/// Running: filled with the runner's colour, big timer, Pause/Start + Done.
/// Done: quiet card, check and name in the completer's colour.
/// Open (or paused): quiet card, play button in the assignee's colour.
/// Tapping the card starts/pauses my timer; the menu holds the rest.
class ScheduleItemCard extends ConsumerWidget {
  final ScheduleItemView view;
  final WeekBoard board;
  final VoidCallback onEdit;
  final VoidCallback onDelete;

  const ScheduleItemCard({
    super.key,
    required this.view,
    required this.board,
    required this.onEdit,
    required this.onDelete,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final me = ref.watch(currentMemberIdProvider);
    final colors = ref.watch(memberColorsProvider);
    final controller = ref.read(timerControllerProvider);
    final mineRunning = view.isRunningFor(me);

    String nameOf(String? id) =>
        id != null && id == me ? 'You' : board.nameOf(id) ?? '—';

    Future<void> run(Future<void> Function() action) async {
      HapticFeedback.lightImpact();
      try {
        await action();
      } catch (e) {
        if (context.mounted) {
          ScaffoldMessenger.of(
            context,
          ).showSnackBar(SnackBar(content: Text('Something went wrong: $e')));
        }
      }
    }

    Future<void> addTime() async {
      final members = board.members.values.where((m) => !m.hasLeft).toList();
      final entry = await AddTimeDialog.show(
        context,
        chore: view.chore,
        members: members,
        initialPersonId: me ?? view.slot.assignedPersonId,
      );
      if (entry == null) return;
      await run(
        () => controller.addManual(
          view.slot,
          personId: entry.personId,
          seconds: entry.seconds,
        ),
      );
    }

    void start() => run(() => controller.start(view.slot));
    // Stops every running session on the item too (see TimerController).
    void complete() => run(() => controller.complete(view.slot));

    // A repeatable chore can be done again: its timer starts like before.
    final canStart = !view.isDone || view.chore.repeatable;

    void onTap() {
      if (!canStart) return;
      if (mineRunning) {
        run(() => controller.pause(view.slot));
      } else {
        start();
      }
    }

    Widget menu(Color color) => PopupMenuButton<VoidCallback>(
      tooltip: 'More',
      icon: Icon(Icons.more_vert, color: color),
      color: AppColors.surface,
      onSelected: (action) => action(),
      itemBuilder: (_) => [
        PopupMenuItem(value: addTime, child: const Text('Add time')),
        if (view.logs.isNotEmpty)
          PopupMenuItem(
            value: () => SessionsSheet.show(context, view),
            child: const Text('Sessions'),
          ),
        PopupMenuItem(value: onEdit, child: const Text('Edit schedule')),
        if (!view.isDone)
          PopupMenuItem(value: complete, child: const Text('Complete')),
        if (view.isDone)
          PopupMenuItem(
            value: () => run(() => controller.reopen(view.slot)),
            child: const Text('Reopen'),
          ),
      ],
    );

    final assignee = view.slot.assignedPersonId;
    final assigneeLeft = board.members[assignee]?.hasLeft ?? false;
    final estimate =
        '${nameOf(assignee)}, est. ${view.chore.durationEstimate} min';

    final Widget card;
    if (view.isRunning) {
      final runner = mineRunning ? me! : view.runningLogs.first.personId;
      final fill = colors[runner] ?? AppColors.textSecondary;
      final fillDark = Color.lerp(fill, Colors.black, 0.12)!;
      final fg = onMemberColor(fillDark);
      final runners = view.runningLogs.map((l) => nameOf(l.personId)).toSet();
      card = Container(
        key: const Key('running-card'),
        margin: const EdgeInsets.symmetric(vertical: 5),
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [fill, fillDark],
          ),
          borderRadius: BorderRadius.circular(20),
        ),
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            borderRadius: BorderRadius.circular(20),
            onTap: onTap,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 16, 4, 16),
              child: Column(
                children: [
                  Row(
                    children: [
                      _IconBox(
                        background: fg.withAlpha(46),
                        child: Icon(
                          ChoreIcons.fromKey(view.chore.icon),
                          color: fg,
                          size: 22,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: _Titles(
                          title: view.chore.name,
                          titleStyle: TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.w700,
                            color: fg,
                          ),
                          subtitle: estimate,
                          subtitleColor: fg,
                          tag: assigneeLeft ? 'Left' : null,
                        ),
                      ),
                      Flexible(
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            color: fg.withAlpha(36),
                            borderRadius: BorderRadius.circular(999),
                          ),
                          child: Text(
                            mineRunning
                                ? 'Running'
                                : '${runners.join(', ')} running',
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                              color: fg,
                            ),
                          ),
                        ),
                      ),
                      menu(fg),
                    ],
                  ),
                  const SizedBox(height: 14),
                  Row(
                    children: [
                      // Tap the time to see, edit or delete sessions.
                      Expanded(
                        child: Align(
                          alignment: Alignment.centerLeft,
                          child: InkWell(
                            borderRadius: BorderRadius.circular(8),
                            onTap: () => SessionsSheet.show(context, view),
                            child: FittedBox(
                              fit: BoxFit.scaleDown,
                              child: ElapsedText(
                                view: view,
                                format: DurationFormat.clock,
                                style: TextStyle(
                                  fontSize: 40,
                                  fontWeight: FontWeight.w800,
                                  letterSpacing: -0.8,
                                  color: fg,
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      IconButton(
                        tooltip: mineRunning ? 'Pause' : 'Start my timer',
                        onPressed: mineRunning
                            ? () => run(() => controller.pause(view.slot))
                            : start,
                        style: IconButton.styleFrom(
                          backgroundColor: fg.withAlpha(36),
                          foregroundColor: fg,
                          fixedSize: const Size(48, 48),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(14),
                          ),
                        ),
                        icon: Icon(
                          mineRunning
                              ? Icons.pause_rounded
                              : Icons.play_arrow_rounded,
                        ),
                      ),
                      const SizedBox(width: 8),
                      FilledButton(
                        onPressed: complete,
                        style: FilledButton.styleFrom(
                          backgroundColor: Colors.white,
                          foregroundColor: AppColors.background,
                          minimumSize: const Size(0, 48),
                          padding: const EdgeInsets.symmetric(horizontal: 18),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(14),
                          ),
                          textStyle: const TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        child: const Text('Done'),
                      ),
                      const SizedBox(width: 12),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
      );
    } else {
      final String subtitle;
      final Color subtitleColor;
      TextSpan? points;
      final Widget leading;
      if (view.isDone) {
        final doneColor = colors[view.completedBy] ?? AppColors.textSecondary;
        final entryId = PointEntry.itemDocId(view.slot.itemId);
        // The item entry plus its repeats. A record, so select compares by
        // value and skips unrelated entries.
        final earned = ref.watch(
          pointEntriesProvider.select((a) {
            final all = a.value ?? const <PointEntry>[];
            final e = all.where((e) => e.id == entryId).firstOrNull;
            if (e == null) return null;
            final total = all
                .where((x) => x.itemId == view.slot.itemId)
                .fold(0, (sum, x) => sum + x.points);
            return (e.personId, total);
          }),
        );
        subtitle = [
          view.completedBy == null ? 'Done' : nameOf(view.completedBy),
          if (view.loggedSeconds > 0) DurationFormat.short(view.loggedSeconds),
        ].join(', ');
        subtitleColor = doneColor;
        // The earner, not the completer: Add time can change completed_by.
        if (earned != null) {
          points = TextSpan(
            text: ' · +${earned.$2}',
            style: TextStyle(
              color: colors[earned.$1] ?? AppColors.textSecondary,
            ),
          );
        }
        leading = _IconBox(
          background: doneColor.withAlpha(41),
          child: Icon(Icons.check_rounded, color: doneColor, size: 22),
        );
      } else {
        subtitle = view.loggedSeconds > 0
            ? '$estimate · ${DurationFormat.short(view.loggedSeconds)} so far'
            : estimate;
        subtitleColor = AppColors.textSecondary;
        leading = _IconBox(
          background: AppColors.surfaceLight,
          child: Icon(
            ChoreIcons.fromKey(view.chore.icon),
            color: AppColors.textSecondary,
            size: 22,
          ),
        );
      }
      final playColor = colors[assignee] ?? AppColors.textSecondary;
      card = Container(
        margin: const EdgeInsets.symmetric(vertical: 5),
        decoration: BoxDecoration(
          color: AppColors.card,
          borderRadius: BorderRadius.circular(20),
        ),
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            borderRadius: BorderRadius.circular(20),
            onTap: onTap,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 14, 4, 14),
              child: Row(
                children: [
                  leading,
                  const SizedBox(width: 12),
                  Expanded(
                    child: _Titles(
                      title: view.chore.name,
                      titleStyle: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w600,
                        color: view.isDone
                            ? AppColors.textSecondary
                            : AppColors.textPrimary,
                        decoration: view.isDone
                            ? TextDecoration.lineThrough
                            : null,
                        decorationColor: AppColors.textSecondary,
                      ),
                      subtitle: subtitle,
                      subtitleColor: subtitleColor,
                      points: points,
                      tag: assigneeLeft
                          ? 'Left'
                          : view.schedule.recurring
                          ? null
                          : 'once',
                    ),
                  ),
                  if (canStart)
                    IconButton(
                      tooltip: view.isDone
                          ? 'Start ${view.chore.name} again'
                          : 'Start timer for ${view.chore.name}',
                      onPressed: start,
                      style: IconButton.styleFrom(
                        foregroundColor: playColor,
                        fixedSize: const Size(44, 44),
                        side: BorderSide(color: playColor, width: 1.5),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                      ),
                      icon: const Icon(Icons.play_arrow_rounded, size: 20),
                    ),
                  // Paused or hand-logged: finish without starting a timer.
                  if (!view.isDone && view.loggedSeconds > 0) ...[
                    const SizedBox(width: 6),
                    IconButton(
                      tooltip: 'Done',
                      onPressed: complete,
                      style: IconButton.styleFrom(
                        backgroundColor: AppColors.surfaceLight,
                        foregroundColor: AppColors.textPrimary,
                        fixedSize: const Size(44, 44),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                      ),
                      icon: const Icon(Icons.check_rounded, size: 20),
                    ),
                  ],
                  menu(AppColors.textSecondary),
                ],
              ),
            ),
          ),
        ),
      );
    }

    return Dismissible(
      key: ValueKey(view.slot.itemId),
      direction: DismissDirection.endToStart,
      background: Container(
        alignment: Alignment.centerRight,
        padding: const EdgeInsets.only(right: 24),
        margin: const EdgeInsets.symmetric(vertical: 5),
        decoration: BoxDecoration(
          color: AppColors.error.withAlpha(60),
          borderRadius: BorderRadius.circular(20),
        ),
        child: const Icon(Icons.delete_outline, color: AppColors.error),
      ),
      // Never dismisses itself: onDelete removes the entry, the stream drops
      // the card (and a failed write brings it back). Awaiting the write here
      // would hang the swipe offline.
      confirmDismiss: (_) async {
        final ok = await showDialog<bool>(
          context: context,
          builder: (ctx) => AlertDialog(
            backgroundColor: AppColors.surface,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(16),
            ),
            title: const Text(
              'Delete schedule?',
              style: TextStyle(color: AppColors.textPrimary),
            ),
            content: Text(
              'Remove "${view.chore.name}" from every week? '
              'Its logged time stays in History.',
              style: const TextStyle(color: AppColors.textSecondary),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx, false),
                child: const Text(
                  'Cancel',
                  style: TextStyle(color: AppColors.textSecondary),
                ),
              ),
              TextButton(
                onPressed: () => Navigator.pop(ctx, true),
                child: const Text(
                  'Delete',
                  style: TextStyle(color: AppColors.error),
                ),
              ),
            ],
          ),
        );
        if (ok == true) onDelete();
        return false;
      },
      child: card,
    );
  }
}

class _IconBox extends StatelessWidget {
  final Color background;
  final Widget child;

  const _IconBox({required this.background, required this.child});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 44,
      height: 44,
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Center(child: child),
    );
  }
}

/// Chore name over a one-line subtitle, with an optional small tag.
class _Titles extends StatelessWidget {
  final String title;
  final TextStyle titleStyle;
  final String subtitle;
  final Color subtitleColor;
  final TextSpan? points; // " · +N", after the subtitle
  final String? tag;

  const _Titles({
    required this.title,
    required this.titleStyle,
    required this.subtitle,
    required this.subtitleColor,
    this.points,
    this.tag,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(title, overflow: TextOverflow.ellipsis, style: titleStyle),
        const SizedBox(height: 2),
        Row(
          children: [
            Flexible(
              child: Text.rich(
                TextSpan(text: subtitle, children: [?points]),
                overflow: TextOverflow.ellipsis,
                style: TextStyle(fontSize: 13, color: subtitleColor),
              ),
            ),
            if (tag != null) ...[
              const SizedBox(width: 6),
              Flexible(
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 6,
                    vertical: 2,
                  ),
                  decoration: BoxDecoration(
                    color: subtitleColor.withAlpha(30),
                    borderRadius: BorderRadius.circular(6),
                  ),
                  child: Text(
                    tag!,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(color: subtitleColor, fontSize: 11),
                  ),
                ),
              ),
            ],
          ],
        ),
      ],
    );
  }
}
