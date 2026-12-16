import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:chores/app/theme.dart';
import 'package:chores/shared/month.dart';

/// Prev / next month switcher with a "back to this month" shortcut and a
/// "still open" badge for past months with unpaid bills.
class MonthNavigator extends StatelessWidget {
  final String monthId;
  final String currentMonthId;
  final bool stillOpen;
  final VoidCallback onPrevious;
  final VoidCallback onNext;
  final VoidCallback onToday;

  const MonthNavigator({
    super.key,
    required this.monthId,
    required this.currentMonthId,
    required this.stillOpen,
    required this.onPrevious,
    required this.onNext,
    required this.onToday,
  });

  @override
  Widget build(BuildContext context) {
    final isCurrent = monthId == currentMonthId;
    return Container(
      color: AppColors.surface,
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      child: Row(
        children: [
          IconButton(
            icon: const Icon(Icons.chevron_left, color: AppColors.textPrimary),
            tooltip: 'Previous month',
            onPressed: () {
              HapticFeedback.selectionClick();
              onPrevious();
            },
          ),
          Expanded(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text(
                      monthLabel(monthId),
                      style: const TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w600,
                        color: AppColors.textPrimary,
                      ),
                    ),
                    if (stillOpen) ...[
                      const SizedBox(width: 8),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 2,
                        ),
                        decoration: BoxDecoration(
                          color: AppColors.warning.withAlpha(40),
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: const Text(
                          'still open',
                          style: TextStyle(
                            fontSize: 11,
                            color: AppColors.warning,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
                const SizedBox(height: 2),
                isCurrent
                    ? const Text(
                        'This month',
                        style: TextStyle(
                          fontSize: 12,
                          color: AppColors.primary,
                          fontWeight: FontWeight.w600,
                        ),
                      )
                    : TextButton(
                        onPressed: onToday,
                        style: TextButton.styleFrom(
                          minimumSize: const Size(44, 44),
                          foregroundColor: AppColors.accent,
                        ),
                        child: const Text(
                          'Back to this month',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            decoration: TextDecoration.underline,
                            decorationColor: AppColors.accent,
                          ),
                        ),
                      ),
              ],
            ),
          ),
          IconButton(
            icon: const Icon(Icons.chevron_right, color: AppColors.textPrimary),
            tooltip: 'Next month',
            onPressed: () {
              HapticFeedback.selectionClick();
              onNext();
            },
          ),
        ],
      ),
    );
  }
}

/// e.g. `December 2026`.
String monthLabel(String monthId) =>
    DateFormat('MMMM y').format(MonthId.startOf(monthId));
