import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:chores/models/models.dart';

/// Repository for household expenses, recurring templates and budget fields.
///
/// Recurring instances use the deterministic id [ExpenseTemplate.instanceId]
/// and are created lazily, so writes for them are merge-upserts.
class BudgetRepository {
  final FirebaseFirestore _db;

  BudgetRepository({FirebaseFirestore? firestore})
    : _db = firestore ?? FirebaseFirestore.instance;

  DocumentReference<Map<String, dynamic>> _household(String hid) =>
      _db.collection('households').doc(hid);

  CollectionReference<Map<String, dynamic>> _expenses(String hid) =>
      _household(hid).collection('expenses');

  CollectionReference<Map<String, dynamic>> _templates(String hid) =>
      _household(hid).collection('expense_templates');

  Stream<List<ExpenseTemplate>> streamTemplates(String householdId) {
    return _templates(householdId).snapshots().map(
      (s) => s.docs.map((d) => ExpenseTemplate.fromJson(d.data(), d.id)).toList(),
    );
  }

  // shortcut: loads every expense, fine for one household for years; add a month_id range query if it grows
  Stream<List<Expense>> streamExpenses(String householdId) {
    return _expenses(householdId).snapshots().map(
      (s) => s.docs.map((d) => Expense.fromJson(d.data(), d.id)).toList(),
    );
  }

  /// Sets the budget; the start month is only written when not set yet.
  Future<void> setBudget(
    String householdId, {
    required int monthlyCents,
    required String currency,
    required String startMonth,
  }) async {
    final doc = _household(householdId);
    final existing = (await doc.get()).data()?['budget_start_month'];
    await doc.update({
      'budget_monthly_cents': monthlyCents,
      'currency': currency,
      if (existing == null) 'budget_start_month': startMonth,
    });
  }

  /// An empty [Expense.id] gets a generated one.
  Future<void> addOneOff(String householdId, Expense expense) =>
      _expenses(householdId)
          .doc(expense.id.isEmpty ? null : expense.id)
          .set(expense.toJson());

  Future<void> addTemplate(String householdId, ExpenseTemplate template) =>
      _templates(householdId)
          .doc(template.id.isEmpty ? null : template.id)
          .set(template.toJson());

  /// Turns a one-off into a monthly bill from its month on. The one-off
  /// becomes that month's instance, keeping its amount, status and note.
  Future<void> makeRecurring(String householdId, Expense oneOff) {
    final ref = _templates(householdId).doc();
    final template = ExpenseTemplate(
      id: ref.id,
      title: oneOff.title,
      estimateCents: oneOff.amountCents,
      dueDay: oneOff.dueDate.toDate().day,
      startMonth: oneOff.monthId,
    );
    final instance = {...oneOff.toJson(), 'template_id': ref.id};
    return (_db.batch()
          ..set(ref, template.toJson())
          ..set(
            _expenses(householdId).doc(template.instanceId(oneOff.monthId)),
            instance,
          )
          ..delete(_expenses(householdId).doc(oneOff.id)))
        .commit();
  }

  /// Past months keep the bill; [lastMonthId] is the last month it applies to.
  Future<void> endTemplate(
    String householdId,
    String templateId,
    String lastMonthId, {
    WriteBatch? batch,
  }) => _update(householdId, templateId, {'end_month': lastMonthId}, batch);

  /// Changes the bill from now on; its month range stays.
  Future<void> updateTemplate(
    String householdId,
    String templateId, {
    required String title,
    required int estimateCents,
    required int dueDay,
    WriteBatch? batch,
  }) => _update(householdId, templateId, {
    'title': title,
    'estimate_cents': estimateCents,
    'due_day': dueDay,
  }, batch);

  Future<void> _update(
    String householdId,
    String templateId,
    Map<String, dynamic> data,
    WriteBatch? batch,
  ) async {
    final doc = _templates(householdId).doc(templateId);
    if (batch != null) {
      batch.update(doc, data);
    } else {
      await doc.update(data);
    }
  }

  Future<void> upsertInstance(
    String householdId,
    Expense expense, {
    WriteBatch? batch,
  }) => _put(householdId, expense, expense.toJson(), batch);

  Future<void> markPaid(
    String householdId,
    Expense expense, {
    required int amountCents,
    required DateTime paidDate,
    WriteBatch? batch,
  }) => _put(householdId, expense, {
    ...expense.toJson(),
    'status': ExpenseStatus.paid.name,
    'amount_cents': amountCents,
    'paid_date': Timestamp.fromDate(paidDate),
    // An unpaid amount is the projection; keep it to compare with the paid.
    'estimate_cents': expense.projectedCents,
  }, batch);

  Future<void> markUnpaid(
    String householdId,
    Expense expense, {
    WriteBatch? batch,
  }) => _put(householdId, expense, {
    ...expense.toJson(),
    'status': ExpenseStatus.unpaid.name,
    'amount_cents': expense.projectedCents,
    'paid_date': null,
  }, batch);

  /// Recurring: hide this month's instance (kept as `skipped`). One-off: delete.
  Future<void> skip(
    String householdId,
    Expense expense, {
    WriteBatch? batch,
  }) async {
    if (expense.templateId == null) {
      final doc = _expenses(householdId).doc(expense.id);
      return batch != null ? batch.delete(doc) : doc.delete();
    }
    await _put(householdId, expense, {
      ...expense.toJson(),
      'status': ExpenseStatus.skipped.name,
    }, batch);
  }

  Future<void> _put(
    String householdId,
    Expense expense,
    Map<String, dynamic> data,
    WriteBatch? batch,
  ) async {
    final doc = _expenses(householdId).doc(expense.id);
    final options = SetOptions(merge: true);
    if (batch != null) {
      batch.set(doc, data, options);
    } else {
      await doc.set(data, options);
    }
  }
}
