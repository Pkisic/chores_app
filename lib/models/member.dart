import 'package:cloud_firestore/cloud_firestore.dart';

/// A member of a household.
class Member {
  final String id;
  final String displayName;
  final Timestamp joinedAt;

  /// `#RRGGBB` the member picked; null on docs from before colours existed.
  final String? color;

  /// Set when the member left the household (soft leave).
  final Timestamp? leftAt;

  const Member({
    required this.id,
    required this.displayName,
    required this.joinedAt,
    this.color,
    this.leftAt,
  });

  bool get hasLeft => leftAt != null;

  factory Member.fromJson(Map<String, dynamic> json, String docId) {
    return Member(
      id: docId,
      displayName: json['display_name'] as String,
      joinedAt: json['joined_at'] as Timestamp,
      color: json['color'] as String?,
      leftAt: json['left_at'] as Timestamp?,
    );
  }

  Map<String, dynamic> toJson() => {
        'display_name': displayName,
        'joined_at': joinedAt,
        if (color != null) 'color': color,
        if (leftAt != null) 'left_at': leftAt,
      };
}
