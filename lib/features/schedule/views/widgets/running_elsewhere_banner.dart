import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:chores/app/theme.dart';
import 'package:chores/providers/providers.dart';
import 'package:chores/shared/week.dart';
import 'package:chores/features/schedule/state/week_providers.dart';

/// Shown when one of my timers runs in a week other than the one on screen.
class RunningElsewhereBanner extends ConsumerWidget {
  final String selectedWeekId;
  const RunningElsewhereBanner({super.key, required this.selectedWeekId});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final logs = ref.watch(myRunningLogsProvider).value ?? const [];
    final other = logs.where((l) => l.weekId != selectedWeekId);
    if (other.isEmpty) return const SizedBox.shrink();
    final log = other.first;
    final chores = ref.watch(choresProvider).value ?? const [];
    final name = chores
            .where((c) => c.id == log.choreId)
            .map((c) => c.name)
            .firstOrNull ??
        'Chore';

    return Material(
      color: AppColors.primary.withAlpha(30),
      child: ListTile(
        dense: true,
        leading: const Icon(Icons.timer_outlined, color: AppColors.primary),
        title: Text('Timer running: $name · Week ${WeekId.number(log.weekId)}'),
        onTap: () => ref.read(selectedWeekIdProvider.notifier).goTo(log.weekId),
      ),
    );
  }
}
