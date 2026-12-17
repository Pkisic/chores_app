import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:chores/models/models.dart';
import 'package:chores/repositories/repositories.dart';

import '../helpers.dart';

void main() {
  late FakeFirebaseFirestore db;
  late BudgetRepository repo;

  const tpl = ExpenseTemplate(
    id: 't1',
    title: 'Rent',
    estimateCents: 50000,
    dueDay: 5,
    startMonth: '2026-11',
  );
  final oneOff = Expense(
    id: 'e1',
    monthId: '2026-12',
    title: 'Plumber',
    amountCents: 8000,
    dueDate: Timestamp.fromDate(DateTime(2026, 12, 10)),
  );
  final instance = Expense.fromTemplate(tpl, '2026-12');

  setUp(() {
    db = FakeFirebaseFirestore();
    repo = BudgetRepository(firestore: db);
  });

  test('setBudget sets fields and keeps an existing start month', () async {
    await db.collection('households').doc(hid).set({'invite_code': 'ABCDEF'});
    await repo.setBudget(hid,
        monthlyCents: 100000, currency: 'RSD', startMonth: '2026-11');
    await repo.setBudget(hid,
        monthlyCents: 120000, currency: 'EUR', startMonth: '2027-01');

    final d = (await db.collection('households').doc(hid).get()).data()!;
    expect(d['budget_monthly_cents'], 120000);
    expect(d['currency'], 'EUR');
    expect(d['budget_start_month'], '2026-11');
    expect(d['invite_code'], 'ABCDEF');
  });

  test('addOneOff and addTemplate are streamed back', () async {
    await repo.addOneOff(hid, oneOff);
    await repo.addTemplate(hid, tpl);

    final ex = (await repo.streamExpenses(hid).first).single;
    expect(ex.title, 'Plumber');
    expect(ex.id, 'e1');
    final ts = (await repo.streamTemplates(hid).first).single;
    expect(ts.id, 't1');
    expect(ts.estimateCents, 50000);
  });

  test('endTemplate sets endMonth only', () async {
    await repo.addTemplate(hid, tpl);
    await repo.endTemplate(hid, 't1', '2026-12');

    final t = (await repo.streamTemplates(hid).first).single;
    expect(t.endMonth, '2026-12');
    expect(t.title, 'Rent');
  });

  test('updateTemplate changes title, estimate and due day only', () async {
    await repo.addTemplate(hid, tpl);
    final batch = db.batch();
    await repo.updateTemplate(hid, 't1',
        title: 'Rent 2', estimateCents: 55000, dueDay: 3, batch: batch);
    await batch.commit();

    final t = (await repo.streamTemplates(hid).first).single;
    expect([t.title, t.estimateCents, t.dueDay], ['Rent 2', 55000, 3]);
    expect(t.startMonth, '2026-11');
  });

  test('upsertInstance writes the deterministic id and merges', () async {
    await repo.upsertInstance(hid, instance);
    await repo.upsertInstance(hid, instance);

    final all = await repo.streamExpenses(hid).first;
    expect(all.single.id, '2026-12_t1');
    expect(all.single.templateId, 't1');
  });

  test('markPaid then markUnpaid', () async {
    final day = DateTime(2026, 12, 6);
    await repo.markPaid(hid, instance, amountCents: 51000, paidDate: day);
    var e = (await repo.streamExpenses(hid).first).single;
    expect(e.status, ExpenseStatus.paid);
    expect(e.amountCents, 51000);
    expect(e.estimateCents, 50000, reason: 'the projected amount is kept');
    expect(e.paidDate!.toDate(), day);

    // Paying again with another amount keeps the first projection.
    await repo.markPaid(hid, e, amountCents: 49000, paidDate: day);
    e = (await repo.streamExpenses(hid).first).single;
    expect(e.estimateCents, 50000);

    await repo.markUnpaid(hid, e);
    e = (await repo.streamExpenses(hid).first).single;
    expect(e.status, ExpenseStatus.unpaid);
    expect(e.amountCents, 50000, reason: 'back to the projected amount');
    expect(e.paidDate, isNull);
  });

  test('skip: recurring is kept as skipped, one-off is deleted', () async {
    await repo.addOneOff(hid, oneOff);
    await repo.skip(hid, instance);
    await repo.skip(hid, oneOff);

    final all = await repo.streamExpenses(hid).first;
    expect(all.single.id, '2026-12_t1');
    expect(all.single.status, ExpenseStatus.skipped);
  });

  test('makeRecurring turns a one-off into this month of a monthly bill',
      () async {
    final paid = Expense(
      id: 'e1',
      monthId: '2026-12',
      title: 'Internet',
      amountCents: 3200,
      status: ExpenseStatus.paid,
      dueDate: Timestamp.fromDate(DateTime(2026, 12, 20)),
      paidDate: Timestamp.fromDate(DateTime(2026, 12, 18)),
      note: 'router fee',
    );
    await repo.addOneOff(hid, paid);
    await repo.makeRecurring(hid, paid);

    final tpl = (await repo.streamTemplates(hid).first).single;
    expect(tpl.title, 'Internet');
    expect(tpl.estimateCents, 3200);
    expect(tpl.dueDay, 20);
    expect(tpl.startMonth, '2026-12');
    final e = (await repo.streamExpenses(hid).first).single;
    expect(e.id, tpl.instanceId('2026-12'));
    expect(e.templateId, tpl.id);
    expect(e.status, ExpenseStatus.paid);
    expect(e.paidDate, paid.paidDate);
    expect(e.note, 'router fee');
  });

  test('batch option defers the write', () async {
    final batch = db.batch();
    await repo.markPaid(hid, instance,
        amountCents: 1, paidDate: DateTime(2026, 12, 6), batch: batch);
    expect(await repo.streamExpenses(hid).first, isEmpty);
    await batch.commit();
    expect(await repo.streamExpenses(hid).first, hasLength(1));
  });
}
