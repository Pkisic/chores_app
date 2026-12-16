import 'package:cloud_firestore/cloud_firestore.dart';

/// Represents a household that two people share.
class Household {
  final String id;
  final String inviteCode;
  final Timestamp createdAt;
  final String? createdBy;

  /// Budget settings; all unset until the budget is set up.
  final int? budgetMonthlyCents;
  final String? currency; // e.g. `RSD`
  final String? budgetStartMonth; // YYYY-MM, first month of carry-over

  const Household({
    required this.id,
    required this.inviteCode,
    required this.createdAt,
    this.createdBy,
    this.budgetMonthlyCents,
    this.currency,
    this.budgetStartMonth,
  });

  factory Household.fromJson(Map<String, dynamic> json, String docId) {
    return Household(
      id: docId,
      inviteCode: json['invite_code'] as String,
      createdAt: json['created_at'] as Timestamp,
      createdBy: json['created_by'] as String?,
      budgetMonthlyCents: json['budget_monthly_cents'] as int?,
      currency: json['currency'] as String?,
      budgetStartMonth: json['budget_start_month'] as String?,
    );
  }

  Map<String, dynamic> toJson() => {
        'invite_code': inviteCode,
        'created_at': createdAt,
        if (createdBy != null) 'created_by': createdBy,
        if (budgetMonthlyCents != null)
          'budget_monthly_cents': budgetMonthlyCents,
        if (currency != null) 'currency': currency,
        if (budgetStartMonth != null) 'budget_start_month': budgetStartMonth,
      };
}
