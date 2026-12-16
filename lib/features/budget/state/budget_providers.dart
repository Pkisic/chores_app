import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:chores/models/models.dart';
import 'package:chores/providers/providers.dart';
import 'package:chores/shared/month.dart';
import 'package:chores/features/budget/state/budget_month.dart';

// shortcut: read once, no midnight rollover; add a timer like currentWeekIdProvider if the month goes stale
final currentMonthIdProvider =
    Provider<String>((ref) => MonthId.of(ref.watch(clockProvider)()));

// ── Month being viewed on the Budget page ────────────────────
class SelectedMonthIdNotifier extends Notifier<String> {
  @override
  String build() => ref.watch(currentMonthIdProvider);

  void previous() => state = MonthId.shift(state, -1);
  void next() => state = MonthId.shift(state, 1);
  void goToCurrent() => state = ref.read(currentMonthIdProvider);
}

final selectedMonthIdProvider =
    NotifierProvider<SelectedMonthIdNotifier, String>(
        SelectedMonthIdNotifier.new);

// ── Firestore streams (every month; the builder picks the month) ──
final expenseTemplatesProvider = StreamProvider<List<ExpenseTemplate>>((ref) {
  final hid = ref.watch(householdIdProvider);
  if (hid == null) return const Stream.empty();
  return ref.watch(budgetRepoProvider).streamTemplates(hid);
});

final expensesProvider = StreamProvider<List<Expense>>((ref) {
  final hid = ref.watch(householdIdProvider);
  if (hid == null) return const Stream.empty();
  return ref.watch(budgetRepoProvider).streamExpenses(hid);
});

// ── Combined month ───────────────────────────────────────────
final budgetMonthProvider =
    Provider.family<AsyncValue<BudgetMonth>, String>((ref, monthId) {
  final household = ref.watch(householdProvider);
  final templates = ref.watch(expenseTemplatesProvider);
  final expenses = ref.watch(expensesProvider);
  final members = ref.watch(membersProvider);

  final all = <AsyncValue<Object?>>[household, templates, expenses, members];
  for (final value in all) {
    if (value.hasError) {
      return AsyncError(value.error!, value.stackTrace ?? StackTrace.empty);
    }
  }
  if (all.any((v) => !v.hasValue) || household.value == null) {
    return const AsyncLoading();
  }

  return AsyncData(
    buildBudgetMonth(
      monthId: monthId,
      currentMonthId: ref.watch(currentMonthIdProvider),
      household: household.requireValue!,
      templates: templates.requireValue,
      expenses: expenses.requireValue,
      memberCount: members.requireValue.length,
    ),
  );
});
