import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:chores/app/theme.dart';
import 'package:chores/models/models.dart';
import 'package:chores/shared/format.dart';
import 'package:chores/shared/widgets.dart';
import 'package:chores/features/budget/views/widgets/month_navigator.dart';

/// One expense row. [onPay] set = overdue style (coral, Pay button).
class ExpenseTile extends StatelessWidget {
  final Expense expense;
  final String currency;
  final VoidCallback onTap;
  final VoidCallback? onPay;

  const ExpenseTile({
    super.key,
    required this.expense,
    required this.currency,
    required this.onTap,
    this.onPay,
  });

  @override
  Widget build(BuildContext context) {
    final e = expense;
    final overdue = onPay != null;
    final kind = e.templateId != null ? 'monthly' : 'one-off';
    final day = DateFormat('MMM d');
    final when = overdue
        ? 'For ${monthLabel(e.monthId)}, was due ${day.format(e.dueDate.toDate())}'
        : e.isPaid && e.paidDate != null
        ? 'Paid ${day.format(e.paidDate!.toDate())}, $kind'
        : 'Due ${day.format(e.dueDate.toDate())}, $kind';
    // An unpaid recurring amount is the template's estimate.
    final estimate = e.isUnpaid && e.templateId != null;
    // Paid: what was projected, and how far the payment was from it.
    final diff = e.isPaid ? e.amountCents - e.projectedCents : 0;
    final String? projected = e.isPaid
        ? [
            'Projected ${formatMoney(e.projectedCents, currency)}',
            if (diff > 0) '+${formatMoney(diff, currency)}',
            if (diff < 0) '−${formatMoney(-diff, currency)}',
          ].join(' · ')
        : null;

    return GlassCard(
      onTap: onTap,
      borderColor: overdue ? AppColors.primary.withAlpha(120) : null,
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  e.title,
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w600,
                    color: AppColors.textPrimary,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  when,
                  style: TextStyle(
                    fontSize: 13,
                    color: overdue
                        ? AppColors.primaryLight
                        : AppColors.textSecondary,
                  ),
                ),
                if (projected != null) ...[
                  const SizedBox(height: 2),
                  Text(
                    projected,
                    style: TextStyle(
                      fontSize: 13,
                      color: diff > 0
                          ? AppColors.primary
                          : diff < 0
                          ? AppColors.accent
                          : AppColors.textHint,
                    ),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(width: 8),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(
                '${estimate ? '~' : ''}${formatMoney(e.amountCents, currency)}',
                style: const TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w700,
                  color: AppColors.textPrimary,
                ),
              ),
              const SizedBox(height: 6),
              overdue
                  ? FilledButton(
                      onPressed: onPay,
                      style: FilledButton.styleFrom(
                        backgroundColor: AppColors.primary,
                        foregroundColor: Colors.white,
                        minimumSize: const Size(64, 44),
                      ),
                      child: const Text('Pay'),
                    )
                  : _StatusChip(paid: e.isPaid),
            ],
          ),
        ],
      ),
    );
  }
}

class _StatusChip extends StatelessWidget {
  final bool paid;
  const _StatusChip({required this.paid});

  @override
  Widget build(BuildContext context) {
    final color = paid ? AppColors.accent : AppColors.textSecondary;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
      decoration: BoxDecoration(
        color: color.withAlpha(35),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Text(
        paid ? 'Paid' : 'Unpaid',
        style: TextStyle(
          color: color,
          fontSize: 12,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }
}
