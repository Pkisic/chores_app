import 'package:cloud_firestore/cloud_firestore.dart';

/// Represents a household that two people share.
class Household {
  final String id;
  final String inviteCode;
  final Timestamp createdAt;
  final String? createdBy;

  const Household({
    required this.id,
    required this.inviteCode,
    required this.createdAt,
    this.createdBy,
  });

  factory Household.fromJson(Map<String, dynamic> json, String docId) {
    return Household(
      id: docId,
      inviteCode: json['invite_code'] as String,
      createdAt: json['created_at'] as Timestamp,
      createdBy: json['created_by'] as String?,
    );
  }

  Map<String, dynamic> toJson() => {
        'invite_code': inviteCode,
        'created_at': createdAt,
        if (createdBy != null) 'created_by': createdBy,
      };
}
