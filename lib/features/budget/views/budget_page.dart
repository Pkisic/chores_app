import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:chores/app/theme.dart';
import 'package:chores/models/models.dart';
import 'package:chores/providers/providers.dart';
import 'package:chores/shared/widgets.dart';
import 'package:chores/features/budget/state/budget_month.dart';
import 'package:chores/features/budget/state/budget_providers.dart';
import 'package:chores/features/budget/views/budget_settings_sheet.dart';
import 'package:chores/features/budget/views/expense_actions.dart';
import 'package:chores/features/budget/views/expense_form_sheet.dart';
import 'package:chores/features/budget/views/widgets/budget_summary_card.dart';
import 'package:chores/features/budget/views/widgets/expense_tile.dart';
import 'package:chores/features/budget/views/widgets/month_navigator.dart';

class BudgetPage extends ConsumerWidget {
  const BudgetPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final householdAsync = ref.watch(householdProvider);
    final household = householdAsync.value;
    final hasBudget = household?.budgetMonthlyCents != null;

    return Scaffold(
      body: Column(
        children: [
          GradientHeader(
            title: 'Budget',
            accent: AppColors.accent,
            glowFrom: Alignment.topRight,
            actions: [
              if (hasBudget)
                IconButton(
                  icon: const Icon(Icons.tune),
                  tooltip: 'Monthly budget',
                  onPressed: () => _openSettings(context, household),
                  style: IconButton.styleFrom(
                    backgroundColor: AppColors.surface,
                    foregroundColor: AppColors.textSecondary,
                    fixedSize: const Size(44, 44),
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12)),
                  ),
                ),
            ],
          ),
          Expanded(
            child: householdAsync.hasError
                ? ErrorDisplay(message: householdAsync.error.toString())
                : household == null
                    ? const LoadingIndicator()
                    : hasBudget
                        ? _MonthView(currency: household.currency ?? 'RSD')
                        : _EmptyState(
                            onSetUp: () => _openSettings(context, household)),
          ),
        ],
      ),
      floatingActionButton: hasBudget
          ? FloatingActionButton(
              heroTag: 'add_expense',
              tooltip: 'Add expense',
              onPressed: () => showModalBottomSheet<void>(
                context: context,
                isScrollControlled: true,
                backgroundColor: Colors.transparent,
                builder: (_) => const ExpenseFormSheet(),
              ),
              child: const Icon(Icons.add),
            )
          : null,
    );
  }

  void _openSettings(BuildContext context, Household? household) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => BudgetSettingsSheet(household: household),
    );
  }
}

class _EmptyState extends StatelessWidget {
  final VoidCallback onSetUp;
  const _EmptyState({required this.onSetUp});

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.account_balance_wallet_outlined,
              size: 64, color: AppColors.textHint.withAlpha(100)),
          const SizedBox(height: 16),
          const Text(
            'Track the joint account:\nbills, what is paid, and each share.',
            textAlign: TextAlign.center,
            style: TextStyle(color: AppColors.textSecondary, fontSize: 16),
          ),
          const SizedBox(height: 20),
          ElevatedButton(
            onPressed: onSetUp,
            style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.primary),
            child: const Text('Set monthly budget'),
          ),
        ],
      ),
    );
  }
}

class _MonthView extends ConsumerWidget {
  final String currency;
  const _MonthView({required this.currency});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final monthId = ref.watch(selectedMonthIdProvider);
    final currentMonthId = ref.watch(currentMonthIdProvider);
    final notifier = ref.read(selectedMonthIdProvider.notifier);

    return ref.watch(budgetMonthProvider(monthId)).when(
          loading: () => const LoadingIndicator(),
          error: (e, _) => ErrorDisplay(message: e.toString()),
          data: (month) => Column(
            children: [
              MonthNavigator(
                monthId: monthId,
                currentMonthId: currentMonthId,
                stillOpen: month.stillOpen,
                onPrevious: notifier.previous,
                onNext: notifier.next,
                onToday: notifier.goToCurrent,
              ),
              Expanded(child: _MonthList(month: month, currency: currency)),
            ],
          ),
        );
  }
}

class _MonthList extends ConsumerWidget {
  final BudgetMonth month;
  final String currency;
  const _MonthList({required this.month, required this.currency});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isCurrent = month.monthId == ref.watch(currentMonthIdProvider);
    void actions(Expense e) => showExpenseActions(context, ref, e, currency);

    return ListView(
      padding: const EdgeInsets.only(top: 8, bottom: 88),
      children: [
        BudgetSummaryCard(month: month, currency: currency),
        if (month.overdue.isNotEmpty) ...[
          const _SectionTitle('Overdue', color: AppColors.primary),
          for (final e in month.overdue)
            ExpenseTile(
              expense: e,
              currency: currency,
              onTap: () => actions(e),
              onPay: () => showMarkPaid(context, ref, e),
            ),
        ],
        _SectionTitle(isCurrent ? 'This month' : monthLabel(month.monthId)),
        if (month.items.isEmpty)
          const Padding(
            padding: EdgeInsets.all(24),
            child: Text('No expenses yet. Tap + to add one.',
                textAlign: TextAlign.center,
                style: TextStyle(color: AppColors.textSecondary)),
          ),
        for (final e in month.items)
          ExpenseTile(expense: e, currency: currency, onTap: () => actions(e)),
      ],
    );
  }
}

class _SectionTitle extends StatelessWidget {
  final String text;
  final Color color;
  const _SectionTitle(this.text, {this.color = AppColors.textSecondary});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 4),
      child: Text(
        text,
        style: TextStyle(
            color: color, fontSize: 14, fontWeight: FontWeight.w700),
      ),
    );
  }
}
