import 'package:chores/models/models.dart';
import 'package:chores/shared/month.dart';

/// Everything the Budget page shows for one calendar month. Money is int
/// cents.
class BudgetMonth {
  final String monthId;

  /// The month's expenses: one-offs and recurring instances (virtual or
  /// stored), sorted by due date. Skipped ones are left out.
  final List<Expense> items;

  /// Unpaid expenses of earlier months, each with its own [Expense.monthId].
  /// Filled only when viewing the current month.
  final List<Expense> overdue;

  final int budgetCents;

  /// What was planned for every item: paid ones count their saved estimate,
  /// so paying less or more than planned does not move it.
  final int projectedCents;
  final int paidCents;

  /// Projected minus paid, over the paid items only: positive = paid less
  /// than planned, negative = paid more.
  final int savedCents;

  /// Σ (budget − paid) of every month from the budget start up to the month
  /// before this one.
  final int carryOverCents;
  final int availableCents;

  /// Per-member share (integer division, remainder ignored).
  final int shareProjectedCents;
  final int sharePaidCents;

  /// A past month that still has unpaid items, so its totals can change.
  final bool stillOpen;

  const BudgetMonth({
    required this.monthId,
    required this.items,
    required this.overdue,
    required this.budgetCents,
    required this.projectedCents,
    required this.paidCents,
    required this.savedCents,
    required this.carryOverCents,
    required this.availableCents,
    required this.shareProjectedCents,
    required this.sharePaidCents,
    required this.stillOpen,
  });
}

/// Combines raw Firestore data into a [BudgetMonth]. Pure, so it is unit
/// tested without Firebase.
BudgetMonth buildBudgetMonth({
  required String monthId,
  required String currentMonthId,
  required Household household,
  required List<ExpenseTemplate> templates,
  required List<Expense> expenses,
  required int memberCount,
}) {
  final storedIds = {for (final e in expenses) e.id};
  final estimates = {for (final t in templates) t.id: t.estimateCents};

  // Monthly bills paid before the estimate was saved take it from their
  // template.
  Expense planned(Expense e) =>
      e.isPaid && e.estimateCents == null && estimates[e.templateId] != null
      ? e.copyWith(estimateCents: estimates[e.templateId])
      : e;

  // Stored expenses of [month] plus virtual instances of templates without a
  // doc yet; skipped ones dropped.
  List<Expense> itemsOf(String month) {
    final items = [
      for (final e in expenses)
        if (e.monthId == month) planned(e),
      for (final t in templates)
        if (t.appliesTo(month) && !storedIds.contains(t.instanceId(month)))
          Expense.fromTemplate(t, month),
    ]..removeWhere((e) => e.status == ExpenseStatus.skipped);
    return items..sort((a, b) => a.dueDate.compareTo(b.dueDate));
  }

  int paidOf(List<Expense> items) =>
      items.where((e) => e.isPaid).fold(0, (sum, e) => sum + e.amountCents);

  final budget = household.budgetMonthlyCents ?? 0;
  final items = itemsOf(monthId);
  final paid = paidOf(items);
  final projected = items.fold(0, (sum, e) => sum + e.projectedCents);
  final saved = items
      .where((e) => e.isPaid)
      .fold(0, (sum, e) => sum + e.projectedCents - e.amountCents);

  // Past months from the budget start; none while the budget is unset.
  var carryOver = 0;
  final overdue = <Expense>[];
  final start = household.budgetStartMonth;
  if (start != null) {
    for (var m = start; m.compareTo(monthId) < 0; m = MonthId.shift(m, 1)) {
      final past = itemsOf(m);
      carryOver += budget - paidOf(past);
      if (monthId == currentMonthId) {
        overdue.addAll(past.where((e) => e.isUnpaid));
      }
    }
  }

  final members = memberCount > 0 ? memberCount : 1;
  return BudgetMonth(
    monthId: monthId,
    items: items,
    overdue: overdue,
    budgetCents: budget,
    projectedCents: projected,
    paidCents: paid,
    savedCents: saved,
    carryOverCents: carryOver,
    availableCents: budget + carryOver - paid,
    shareProjectedCents: projected ~/ members,
    sharePaidCents: paid ~/ members,
    stillOpen:
        monthId.compareTo(currentMonthId) < 0 && items.any((e) => e.isUnpaid),
  );
}
