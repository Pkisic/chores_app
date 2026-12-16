import 'package:flutter/material.dart';
import 'package:chores/app/theme.dart';
import 'package:chores/shared/constants.dart';

/// Weekday name with a progress line, highlighted for today.
class DayHeader extends StatelessWidget {
  final int day; // 1=Mon … 7=Sun
  final bool isToday;
  final int done;
  final int total;

  const DayHeader({
    super.key,
    required this.day,
    required this.isToday,
    required this.done,
    required this.total,
  });

  @override
  Widget build(BuildContext context) {
    final progress = total == 0
        ? 'nothing planned'
        : done > 0 || isToday
        ? '$done of $total done'
        : '$total planned';
    final label = isToday
        ? 'Today, $progress'
        : progress[0].toUpperCase() + progress.substring(1);
    return Padding(
      padding: const EdgeInsets.fromLTRB(4, 14, 4, 4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.baseline,
        textBaseline: TextBaseline.alphabetic,
        children: [
          Text(
            Weekdays.fullName(day),
            style: TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w700,
              color: isToday ? AppColors.primary : AppColors.textPrimary,
            ),
          ),
          const SizedBox(width: 10),
          Flexible(
            child: Text(
              label,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                fontSize: 13,
                color: AppColors.textSecondary,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
