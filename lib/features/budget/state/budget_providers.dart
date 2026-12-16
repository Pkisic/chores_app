import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:chores/models/models.dart';
import 'package:chores/providers/providers.dart';
import 'package:chores/shared/month.dart';
import 'package:chores/features/budget/state/budget_month.dart';

// ── Current calendar month ───────────────────────────────────
// Rolls over on its own on the 1st; HomeShell also calls [refresh] when the
// app resumes, since timers don't fire while suspended.
class CurrentMonthIdNotifier extends Notifier<String> {
  Timer? _rollover;

  @override
  String build() {
    ref.onDispose(() => _rollover?.cancel());
    final now = ref.watch(clockProvider)();
    final monthId = MonthId.of(now);
    _scheduleRollover(now, monthId);
    return monthId;
  }

  void refresh() {
    final now = ref.read(clockProvider)();
    final monthId = MonthId.of(now);
    if (monthId != state) {
      ref.invalidateSelf();
    } else {
      _scheduleRollover(now, monthId);
    }
  }

  void _scheduleRollover(DateTime now, String monthId) {
    _rollover?.cancel();
    final untilNext = MonthId.startOf(
      MonthId.shift(monthId, 1),
    ).difference(now);
    // Browsers fire timers over ~24.8 days at once, so check at least daily.
    const day = Duration(days: 1);
    _rollover = Timer(untilNext < day ? untilNext : day, refresh);
  }
}

final currentMonthIdProvider = NotifierProvider<CurrentMonthIdNotifier, String>(
  CurrentMonthIdNotifier.new,
);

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
      SelectedMonthIdNotifier.new,
    );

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
final budgetMonthProvider = Provider.family<AsyncValue<BudgetMonth>, String>((
  ref,
  monthId,
) {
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
      memberCount: members.requireValue.where((m) => !m.hasLeft).length,
    ),
  );
});
