import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:chores/models/models.dart';

/// Rewards and their redemptions.
class RewardRepository {
  final FirebaseFirestore _db;

  RewardRepository({FirebaseFirestore? firestore})
    : _db = firestore ?? FirebaseFirestore.instance;

  DocumentReference<Map<String, dynamic>> _household(String hid) =>
      _db.collection('households').doc(hid);

  CollectionReference<Map<String, dynamic>> _rewards(String hid) =>
      _household(hid).collection('rewards');

  CollectionReference<Map<String, dynamic>> _redemptions(String hid) =>
      _household(hid).collection('redemptions');

  // ── Rewards ────────────────────────────────────────────────
  Stream<List<Reward>> streamRewards(String householdId) {
    return _rewards(householdId).snapshots().map(
      (s) => s.docs.map((d) => Reward.fromJson(d.data(), d.id)).toList(),
    );
  }

  Future<void> addReward(String householdId, String title, int cost) =>
      _rewards(
        householdId,
      ).add(Reward(id: '', title: title, cost: cost).toJson());

  Future<void> updateReward(String householdId, Reward reward) =>
      _rewards(householdId).doc(reward.id).update(reward.toJson());

  Future<void> deleteReward(String householdId, String id) =>
      _rewards(householdId).doc(id).delete();

  // ── Redemptions ────────────────────────────────────────────
  Stream<List<Redemption>> streamRedemptions(String householdId) {
    return _redemptions(householdId)
        .orderBy('created_at', descending: true)
        .snapshots()
        .map(
          (s) =>
              s.docs.map((d) => Redemption.fromJson(d.data(), d.id)).toList(),
        );
  }

  /// Snapshots the reward's title and cost; the rules check they are current.
  Future<void> redeem(
    String householdId, {
    required Reward reward,
    required String by,
    required String forId,
    required DateTime at,
  }) => _redemptions(householdId).add(
    Redemption(
      id: '',
      rewardId: reward.id,
      title: reward.title,
      cost: reward.cost,
      by: by,
      forId: forId,
      createdAt: at,
    ).toJson(),
  );

  Future<void> accept(String householdId, String id, DateTime at) =>
      _redemptions(householdId).doc(id).update({
        'status': RedemptionStatus.accepted.name,
        'accepted_at': Timestamp.fromDate(at),
      });

  Future<void> markDone(String householdId, String id, DateTime at) =>
      _redemptions(householdId).doc(id).update({
        'status': RedemptionStatus.done.name,
        'done_at': Timestamp.fromDate(at),
      });

  /// Refund: the cost stops counting once the doc is gone.
  Future<void> cancel(String householdId, String id) =>
      _redemptions(householdId).doc(id).delete();
}
