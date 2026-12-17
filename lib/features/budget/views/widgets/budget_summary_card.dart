import 'package:flutter/material.dart';
import 'package:chores/app/theme.dart';
import 'package:chores/shared/format.dart';
import 'package:chores/shared/widgets.dart';
import 'package:chores/features/budget/state/budget_month.dart';

/// Available amount, a paid / projected / budget bar, carry-over and each
/// member's share. With no budget yet ([onSetBudget] set) it shows the
/// month's expenses instead, so the budget can be based on them.
class BudgetSummaryCard extends StatelessWidget {
  final BudgetMonth month;
  final String currency;
  final VoidCallback? onSetBudget;

  const BudgetSummaryCard({
    super.key,
    required this.month,
    required this.currency,
    this.onSetBudget,
  });

  String _money(int cents) => formatMoney(cents, currency);

  @override
  Widget build(BuildContext context) {
    final m = month;
    final total = [
      m.budgetCents,
      m.projectedCents,
      m.paidCents,
      1,
    ].reduce((a, b) => a > b ? a : b); // bar scale; 1 avoids dividing by zero
    final over = m.savedCents < 0;
    final paidColor = over ? AppColors.primary : AppColors.accent;
    final carry = m.carryOverCents;
    final noBudget = onSetBudget != null;

    return Column(
      children: [
        GlassCard(
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                noBudget ? 'Paid this month' : 'Left to spend this month',
                style: TextStyle(color: AppColors.textSecondary, fontSize: 13),
              ),
              const SizedBox(height: 4),
              Text(
                _money(noBudget ? m.paidCents : m.availableCents),
                style: TextStyle(
                  fontSize: 32,
                  fontWeight: FontWeight.w700,
                  color: !noBudget && m.availableCents < 0
                      ? AppColors.primary
                      : AppColors.accent,
                ),
              ),
              const SizedBox(height: 16),
              ClipRRect(
                borderRadius: BorderRadius.circular(4),
                child: SizedBox(
                  height: 8,
                  child: Stack(
                    children: [
                      Container(color: AppColors.surfaceLight),
                      FractionallySizedBox(
                        alignment: Alignment.centerLeft,
                        widthFactor: m.projectedCents / total,
                        child: Container(color: AppColors.accent.withAlpha(90)),
                      ),
                      FractionallySizedBox(
                        alignment: Alignment.centerLeft,
                        widthFactor: m.paidCents / total,
                        child: Container(color: paidColor),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 10),
              Wrap(
                spacing: 16,
                runSpacing: 4,
                children: [
                  _Legend('Paid', _money(m.paidCents)),
                  _Legend('Projected', _money(m.projectedCents)),
                  if (!noBudget) _Legend('Budget', _money(m.budgetCents)),
                ],
              ),
              if (m.savedCents != 0) ...[
                const SizedBox(height: 8),
                Text(
                  over
                      ? 'Paid bills: +${_money(-m.savedCents)} over projected'
                      : 'Paid bills: ${_money(m.savedCents)} under projected',
                  style: TextStyle(
                    color: paidColor,
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 10),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (noBudget)
                Expanded(
                  child: GlassCard(
                    margin: const EdgeInsets.all(6),
                    padding: const EdgeInsets.all(8),
                    child: SizedBox(
                      height: 44,
                      child: TextButton(
                        onPressed: onSetBudget,
                        child: const Text('Set monthly budget'),
                      ),
                    ),
                  ),
                )
              else
                Expanded(
                  child: _SmallCard(
                    label: 'From last months',
                    value: carry >= 0 ? '+${_money(carry)}' : _money(carry),
                    color: carry >= 0 ? AppColors.accent : AppColors.primary,
                  ),
                ),
              Expanded(
                child: _SmallCard(
                  label: 'Each of you',
                  value:
                      '${_money(m.shareProjectedCents)} · '
                      'paid ${_money(m.sharePaidCents)}',
                  color: AppColors.textPrimary,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _Legend extends StatelessWidget {
  final String label;
  final String value;
  const _Legend(this.label, this.value);

  @override
  Widget build(BuildContext context) {
    return Text.rich(
      TextSpan(
        children: [
          TextSpan(
            text: '$label ',
            style: const TextStyle(color: AppColors.textHint, fontSize: 12),
          ),
          TextSpan(
            text: value,
            style: const TextStyle(
              color: AppColors.textSecondary,
              fontSize: 12,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }
}

class _SmallCard extends StatelessWidget {
  final String label;
  final String value;
  final Color color;
  const _SmallCard({
    required this.label,
    required this.value,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return GlassCard(
      margin: const EdgeInsets.all(6),
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: const TextStyle(
              color: AppColors.textSecondary,
              fontSize: 12,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            value,
            style: TextStyle(
              color: color,
              fontSize: 15,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }
}
