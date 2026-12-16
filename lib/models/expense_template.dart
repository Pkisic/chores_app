/// A recurring monthly bill. It shows up in every month from [startMonth]
/// through [endMonth] (open-ended when null) with the estimated amount.
class ExpenseTemplate {
  final String id;
  final String title;
  final int estimateCents;
  final int dueDay; // 1–31, clamped to the month's last day
  final String startMonth; // YYYY-MM
  final String? endMonth; // YYYY-MM, inclusive

  const ExpenseTemplate({
    required this.id,
    required this.title,
    required this.estimateCents,
    required this.dueDay,
    required this.startMonth,
    this.endMonth,
  });

  factory ExpenseTemplate.fromJson(Map<String, dynamic> json, String docId) {
    return ExpenseTemplate(
      id: docId,
      title: json['title'] as String,
      estimateCents: json['estimate_cents'] as int,
      dueDay: json['due_day'] as int,
      startMonth: json['start_month'] as String,
      endMonth: json['end_month'] as String?,
    );
  }

  Map<String, dynamic> toJson() => {
        'title': title,
        'estimate_cents': estimateCents,
        'due_day': dueDay,
        'start_month': startMonth,
        'end_month': endMonth,
      };

  /// Whether this bill shows up in [monthId] (`YYYY-MM` sorts as a string).
  bool appliesTo(String monthId) =>
      startMonth.compareTo(monthId) <= 0 &&
      (endMonth == null || endMonth!.compareTo(monthId) >= 0);

  /// Deterministic id of this bill's `expenses` doc for [monthId].
  String instanceId(String monthId) => '${monthId}_$id';
}
