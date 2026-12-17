import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:chores/models/models.dart';
import 'package:chores/features/budget/state/budget_month.dart';

const dec = '2026-12';
const nov = '2026-11';
const oct = '2026-10';

Household household({int? budget = 100000, String? start = oct}) => Household(
  id: 'h1',
  inviteCode: 'ABC123',
  createdAt: Timestamp.fromDate(DateTime(2026, 1, 1)),
  budgetMonthlyCents: budget,
  currency: 'RSD',
  budgetStartMonth: start,
);

ExpenseTemplate template(
  String id, {
  int estimate = 5000,
  int dueDay = 10,
  String startMonth = oct,
  String? endMonth,
}) => ExpenseTemplate(
  id: id,
  title: id.toUpperCase(),
  estimateCents: estimate,
  dueDay: dueDay,
  startMonth: startMonth,
  endMonth: endMonth,
);

Expense expense(
  String id, {
  required String monthId,
  required int amount,
  ExpenseStatus status = ExpenseStatus.unpaid,
  String? templateId,
  DateTime? paidDate,
}) => Expense(
  id: id,
  monthId: monthId,
  title: id,
  amountCents: amount,
  status: status,
  dueDate: Timestamp.fromDate(DateTime.parse('$monthId-05')),
  paidDate: paidDate == null ? null : Timestamp.fromDate(paidDate),
  templateId: templateId,
);

/// A recurring instance doc, with the deterministic id.
Expense instance(
  String templateId,
  String monthId, {
  required int amount,
  ExpenseStatus status = ExpenseStatus.paid,
}) => expense(
  '${monthId}_$templateId',
  monthId: monthId,
  amount: amount,
  status: status,
  templateId: templateId,
);

BudgetMonth build({
  String monthId = dec,
  String currentMonthId = dec,
  Household? house,
  List<ExpenseTemplate> templates = const [],
  List<Expense> expenses = const [],
  int memberCount = 2,
}) => buildBudgetMonth(
  monthId: monthId,
  currentMonthId: currentMonthId,
  household: house ?? household(),
  templates: templates,
  expenses: expenses,
  memberCount: memberCount,
);

void main() {
  test('empty month', () {
    final m = build(house: household(start: dec));
    expect(m.items, isEmpty);
    expect(m.overdue, isEmpty);
    expect(m.budgetCents, 100000);
    expect(m.projectedCents, 0);
    expect(m.paidCents, 0);
    expect(m.carryOverCents, 0);
    expect(m.availableCents, 100000);
    expect(m.stillOpen, isFalse);
  });

  test('recurring virtual instance uses the estimate, unpaid', () {
    final m = build(
      house: household(start: dec),
      templates: [template('rent', estimate: 40000, dueDay: 31)],
    );
    expect(m.items, hasLength(1));
    final item = m.items.single;
    expect(item.id, '2026-12_rent');
    expect(item.templateId, 'rent');
    expect(item.monthId, dec);
    expect(item.amountCents, 40000);
    expect(item.status, ExpenseStatus.unpaid);
    expect(item.dueDate.toDate(), DateTime(2026, 12, 31));
    expect(m.projectedCents, 40000);
    expect(m.paidCents, 0);
  });

  test('paid instance: paid is the actual, projected stays the estimate', () {
    final m = build(
      house: household(start: dec),
      templates: [template('power', estimate: 5000)],
      expenses: [instance('power', dec, amount: 6200)],
    );
    expect(m.items.single.amountCents, 6200);
    expect(m.items.single.status, ExpenseStatus.paid);
    // Paid before the estimate was saved: it comes from the template.
    expect(m.items.single.projectedCents, 5000);
    expect(m.projectedCents, 5000);
    expect(m.paidCents, 6200);
    expect(m.savedCents, -1200);
    expect(m.availableCents, 100000 - 6200);
  });

  test('a paid one-off compares with its saved estimate', () {
    final paid = expense(
      'tv',
      monthId: dec,
      amount: 8000,
      status: ExpenseStatus.paid,
    ).copyWith(estimateCents: 10000);
    final m = build(
      house: household(start: dec),
      expenses: [paid, expense('vet', monthId: dec, amount: 3000)],
    );
    expect(m.projectedCents, 13000);
    expect(m.paidCents, 8000);
    expect(m.savedCents, 2000, reason: 'unpaid bills do not count');
  });

  test(
    'one-offs and recurring items are listed together, skipped excluded',
    () {
      final m = build(
        house: household(start: dec),
        templates: [template('power'), template('gym')],
        expenses: [
          instance('gym', dec, amount: 3000, status: ExpenseStatus.skipped),
          expense('sofa', monthId: dec, amount: 70000),
          expense(
            'old',
            monthId: dec,
            amount: 1,
            status: ExpenseStatus.skipped,
          ),
        ],
      );
      expect(
        m.items.map((e) => e.id),
        unorderedEquals(['2026-12_power', 'sofa']),
      );
      expect(m.projectedCents, 5000 + 70000);
    },
  );

  test('overdue from Nov shows in the Dec current view with its own month', () {
    final expenses = [
      expense('nov-bill', monthId: nov, amount: 2000),
      expense(
        'nov-paid',
        monthId: nov,
        amount: 1000,
        status: ExpenseStatus.paid,
      ),
    ];
    final templates = [template('rent', estimate: 40000, startMonth: nov)];

    final m = build(templates: templates, expenses: expenses);
    expect(
      m.overdue.map((e) => (e.id, e.monthId)),
      unorderedEquals([('nov-bill', nov), ('2026-11_rent', nov)]),
    );
    // Overdue items are not part of December's own totals.
    expect(m.items.map((e) => e.id), ['2026-12_rent']);
    expect(m.projectedCents, 40000);

    // Viewing Dec when it is no longer the current month: no overdue list.
    final later = build(
      currentMonthId: '2027-01',
      templates: templates,
      expenses: expenses,
    );
    expect(later.overdue, isEmpty);
  });

  test(
    'paying an overdue bill later changes Nov carry-over, not Dec totals',
    () {
      final before = build(
        house: household(start: nov),
        expenses: [expense('nov-bill', monthId: nov, amount: 2000)],
      );
      expect(before.carryOverCents, 100000);

      final after = build(
        house: household(start: nov),
        expenses: [
          expense(
            'nov-bill',
            monthId: nov,
            amount: 2500,
            status: ExpenseStatus.paid,
            paidDate: DateTime(2026, 12, 3),
          ),
        ],
      );
      expect(after.carryOverCents, 100000 - 2500);
      expect(after.paidCents, 0);
      expect(after.overdue, isEmpty);
      expect(after.availableCents, 100000 + 100000 - 2500);
    },
  );

  test('templates outside their start/end month are excluded', () {
    final m = build(
      house: household(start: dec),
      templates: [
        template('future', startMonth: '2027-01'),
        template('ended', startMonth: oct, endMonth: nov),
        template('last', startMonth: oct, endMonth: dec),
      ],
    );
    expect(m.items.map((e) => e.id), ['2026-12_last']);
  });

  test('carry-over accumulates over 3 months', () {
    final m = build(
      monthId: '2027-01',
      currentMonthId: '2027-01',
      house: household(start: oct),
      expenses: [
        expense('a', monthId: oct, amount: 80000, status: ExpenseStatus.paid),
        expense('b', monthId: nov, amount: 130000, status: ExpenseStatus.paid),
        expense('c', monthId: dec, amount: 50000, status: ExpenseStatus.paid),
      ],
    );
    // +20000 − 30000 + 50000
    expect(m.carryOverCents, 40000);
    expect(m.availableCents, 140000);
  });

  test('split for 2 members uses integer division', () {
    final m = build(
      house: household(start: dec),
      expenses: [
        expense('a', monthId: dec, amount: 1001, status: ExpenseStatus.paid),
        expense('b', monthId: dec, amount: 2000),
      ],
    );
    expect(m.shareProjectedCents, 1500);
    expect(m.sharePaidCents, 500);
  });

  test('stillOpen when a past month has unpaid items', () {
    final expenses = [expense('nov-bill', monthId: nov, amount: 2000)];
    expect(build(monthId: nov, expenses: expenses).stillOpen, isTrue);
    expect(build(monthId: dec, expenses: expenses).stillOpen, isFalse);
    // The current month is never "still open", even with unpaid bills.
    expect(
      build(monthId: nov, currentMonthId: nov, expenses: expenses).stillOpen,
      isFalse,
    );
    expect(
      build(
        monthId: nov,
        expenses: [
          expense(
            'nov-bill',
            monthId: nov,
            amount: 2000,
            status: ExpenseStatus.paid,
          ),
        ],
      ).stillOpen,
      isFalse,
    );
  });

  test('months before budgetStartMonth are excluded', () {
    final m = build(
      house: household(start: nov),
      templates: [template('rent', startMonth: '2026-01')],
      expenses: [
        expense('sep', monthId: '2026-09', amount: 9000),
        expense('oct', monthId: oct, amount: 99000, status: ExpenseStatus.paid),
        instance('rent', nov, amount: 5000),
      ],
    );
    // Only November counts: nothing from Sep/Oct, no Oct rent overdue.
    expect(m.carryOverCents, 100000 - 5000);
    expect(m.overdue, isEmpty);
  });

  test('budget unset: no carry-over, no overdue', () {
    final m = build(
      house: household(budget: null, start: null),
      expenses: [expense('nov-bill', monthId: nov, amount: 2000)],
    );
    expect(m.budgetCents, 0);
    expect(m.carryOverCents, 0);
    expect(m.overdue, isEmpty);
  });

  test('json round-trips', () {
    final e = expense(
      'x',
      monthId: dec,
      amount: 123,
      status: ExpenseStatus.paid,
      templateId: 't',
      paidDate: DateTime(2026, 12, 9),
    );
    final back = Expense.fromJson(e.toJson(), 'x');
    expect(back.monthId, dec);
    expect(back.amountCents, 123);
    expect(back.status, ExpenseStatus.paid);
    expect(back.paidDate, e.paidDate);
    expect(back.templateId, 't');

    final t = template('rent', endMonth: dec);
    final tBack = ExpenseTemplate.fromJson(t.toJson(), 'rent');
    expect(tBack.estimateCents, 5000);
    expect(tBack.dueDay, 10);
    expect(tBack.startMonth, oct);
    expect(tBack.endMonth, dec);

    final h = Household.fromJson(household().toJson(), 'h1');
    expect(h.budgetMonthlyCents, 100000);
    expect(h.currency, 'RSD');
    expect(h.budgetStartMonth, oct);
  });
}
