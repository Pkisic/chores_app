import 'package:cloud_firestore/cloud_firestore.dart';

enum RedemptionStatus { requested, accepted, done }

/// A reward spent by [by] for [forId]. Title and cost are snapshots; cancel
/// deletes the doc.
class Redemption {
  final String id;
  final String rewardId;
  final String title;
  final int cost;
  final String by;
  final String forId; // stored as 'for'
  final RedemptionStatus status;
  final DateTime createdAt;
  final DateTime? acceptedAt;
  final DateTime? doneAt;

  const Redemption({
    required this.id,
    required this.rewardId,
    required this.title,
    required this.cost,
    required this.by,
    required this.forId,
    this.status = RedemptionStatus.requested,
    required this.createdAt,
    this.acceptedAt,
    this.doneAt,
  });

  factory Redemption.fromJson(Map<String, dynamic> json, String docId) {
    return Redemption(
      id: docId,
      rewardId: json['reward_id'] as String,
      title: json['title'] as String,
      cost: json['cost'] as int,
      by: json['by'] as String,
      forId: json['for'] as String,
      status: RedemptionStatus.values.byName(json['status'] as String),
      createdAt: (json['created_at'] as Timestamp).toDate(),
      acceptedAt: (json['accepted_at'] as Timestamp?)?.toDate(),
      doneAt: (json['done_at'] as Timestamp?)?.toDate(),
    );
  }

  // Null timestamps are left out: the rules only allow them via accept/done.
  Map<String, dynamic> toJson() => {
    'reward_id': rewardId,
    'title': title,
    'cost': cost,
    'by': by,
    'for': forId,
    'status': status.name,
    'created_at': Timestamp.fromDate(createdAt),
    if (acceptedAt != null) 'accepted_at': Timestamp.fromDate(acceptedAt!),
    if (doneAt != null) 'done_at': Timestamp.fromDate(doneAt!),
  };
}
