import 'package:cloud_firestore/cloud_firestore.dart';

import 'package:chores/models/expense_template.dart';
import 'package:chores/shared/month.dart';

/// `skipped` removes a recurring bill for that month only.
enum ExpenseStatus { paid, unpaid, skipped }

/// A household expense for one month (its due month). One-offs have no
/// [templateId]; recurring instances use the id `'${monthId}_${templateId}'`
/// and are created lazily, so until then they are virtual (see
/// [Expense.fromTemplate]).
class Expense {
  final String id;
  final String monthId; // YYYY-MM the expense counts for
  final String title;
  final int amountCents; // actual when paid, estimate otherwise
  final ExpenseStatus status;
  final Timestamp dueDate;
  final Timestamp? paidDate;
  final String? note;
  final String? templateId;

  /// The projected amount, saved when the bill is paid so it can be compared
  /// with what was paid. Null on unpaid bills and on bills paid before it.
  final int? estimateCents;

  const Expense({
    required this.id,
    required this.monthId,
    required this.title,
    required this.amountCents,
    this.status = ExpenseStatus.unpaid,
    required this.dueDate,
    this.paidDate,
    this.note,
    this.templateId,
    this.estimateCents,
  });

  /// The virtual (not yet stored) instance of [template] in [monthId].
  factory Expense.fromTemplate(ExpenseTemplate template, String monthId) {
    return Expense(
      id: template.instanceId(monthId),
      monthId: monthId,
      title: template.title,
      amountCents: template.estimateCents,
      dueDate: Timestamp.fromDate(MonthId.dueDate(monthId, template.dueDay)),
      templateId: template.id,
    );
  }

  factory Expense.fromJson(Map<String, dynamic> json, String docId) {
    return Expense(
      id: docId,
      monthId: json['month_id'] as String,
      title: json['title'] as String,
      amountCents: json['amount_cents'] as int,
      status: ExpenseStatus.values.byName(json['status'] as String),
      dueDate: json['due_date'] as Timestamp,
      paidDate: json['paid_date'] as Timestamp?,
      note: json['note'] as String?,
      templateId: json['template_id'] as String?,
      estimateCents: json['estimate_cents'] as int?,
    );
  }

  Expense copyWith({int? estimateCents}) => Expense(
        id: id,
        monthId: monthId,
        title: title,
        amountCents: amountCents,
        status: status,
        dueDate: dueDate,
        paidDate: paidDate,
        note: note,
        templateId: templateId,
        estimateCents: estimateCents ?? this.estimateCents,
      );

  Map<String, dynamic> toJson() => {
        'month_id': monthId,
        'title': title,
        'amount_cents': amountCents,
        'status': status.name,
        'due_date': dueDate,
        'paid_date': paidDate,
        'note': note,
        'template_id': templateId,
        if (estimateCents != null) 'estimate_cents': estimateCents,
      };

  /// What was planned for this bill: the saved estimate once paid, otherwise
  /// its amount.
  int get projectedCents =>
      isPaid ? (estimateCents ?? amountCents) : amountCents;

  bool get isPaid => status == ExpenseStatus.paid;
  bool get isUnpaid => status == ExpenseStatus.unpaid;
}
