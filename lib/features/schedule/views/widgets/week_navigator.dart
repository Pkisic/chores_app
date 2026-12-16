import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:chores/app/theme.dart';
import 'package:chores/shared/week.dart';
import 'package:chores/shared/widgets.dart';

/// Schedule header: prev / next week, the week's name and dates, a "back to
/// this week" shortcut, and an optional [footer] (the fairness bar).
class WeekNavigator extends StatelessWidget {
  final String weekId;
  final String currentWeekId;
  final VoidCallback onPrevious;
  final VoidCallback onNext;
  final VoidCallback onToday;
  final Widget? footer;

  const WeekNavigator({
    super.key,
    required this.weekId,
    required this.currentWeekId,
    required this.onPrevious,
    required this.onNext,
    required this.onToday,
    this.footer,
  });

  @override
  Widget build(BuildContext context) {
    final isCurrent = weekId == currentWeekId;
    // ISO week ids ("2026-W43") sort as strings.
    final title = isCurrent
        ? 'This week'
        : weekId.compareTo(currentWeekId) < 0
        ? 'Past week'
        : 'Upcoming week';
    return HeaderGlow(
      child: Column(
        children: [
          Row(
            children: [
              _NavButton(
                icon: Icons.chevron_left,
                tooltip: 'Previous week',
                onPressed: onPrevious,
              ),
              Expanded(
                child: Column(
                  children: [
                    Text(title, style: headerTitleStyle),
                    const SizedBox(height: 2),
                    Text(
                      weekLabel(weekId, currentWeekId),
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        fontSize: 13,
                        color: AppColors.textSecondary,
                      ),
                    ),
                    if (!isCurrent)
                      TextButton(
                        onPressed: onToday,
                        style: TextButton.styleFrom(
                          foregroundColor: AppColors.accent,
                          minimumSize: const Size(0, 36),
                        ),
                        child: const Text(
                          'Back to this week',
                          style: TextStyle(fontWeight: FontWeight.w600),
                        ),
                      ),
                  ],
                ),
              ),
              _NavButton(
                icon: Icons.chevron_right,
                tooltip: 'Next week',
                onPressed: onNext,
              ),
            ],
          ),
          if (footer != null) ...[const SizedBox(height: 14), footer!],
        ],
      ),
    );
  }
}

class _NavButton extends StatelessWidget {
  final IconData icon;
  final String tooltip;
  final VoidCallback onPressed;

  const _NavButton({
    required this.icon,
    required this.tooltip,
    required this.onPressed,
  });

  @override
  Widget build(BuildContext context) {
    return IconButton(
      icon: Icon(icon),
      tooltip: tooltip,
      onPressed: () {
        HapticFeedback.selectionClick();
        onPressed();
      },
      style: IconButton.styleFrom(
        backgroundColor: AppColors.surface,
        foregroundColor: AppColors.textSecondary,
        fixedSize: const Size(44, 44),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ),
    );
  }
}

/// e.g. `Week 43, Oct 19 to 25`, or `Week 1, Jan 4 to 10, 2027` when the
/// week's Sunday falls in a different year than [currentWeekId].
String weekLabel(String weekId, String currentWeekId) {
  final start = WeekId.startOf(weekId);
  final end = WeekId.dateOf(weekId, 7);
  final startFmt = DateFormat('MMM d').format(start);
  final endFmt = start.month == end.month
      ? DateFormat('d').format(end)
      : DateFormat('MMM d').format(end);
  final year = end.year != WeekId.dateOf(currentWeekId, 7).year
      ? ', ${end.year}'
      : '';
  return 'Week ${WeekId.number(weekId)}, $startFmt to $endFmt$year';
}
