import 'dart:math';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:chores/models/models.dart';
import 'package:chores/shared/constants.dart';
import 'package:chores/shared/member_colors.dart';

/// Repository for household-level Firestore operations.
class HouseholdRepository {
  final FirebaseFirestore _db;

  HouseholdRepository({FirebaseFirestore? firestore})
      : _db = firestore ?? FirebaseFirestore.instance;

  // ── References ──────────────────────────────────────────────
  CollectionReference<Map<String, dynamic>> get _households =>
      _db.collection('households');

  DocumentReference<Map<String, dynamic>> _householdDoc(String id) =>
      _households.doc(id);

  // ── Create household ───────────────────────────────────────
  /// Writes household, invite and creator member in one batch. A taken code
  /// makes the batch fail with permission-denied, so retry with a new code.
  Future<Household> createHousehold({required Member creator}) async {
    for (var attempt = 1;; attempt++) {
      final doc = _households.doc();
      final household = Household(
        id: doc.id,
        inviteCode: _generateInviteCode(),
        createdAt: Timestamp.now(),
        createdBy: creator.id,
      );
      final batch = _db.batch()
        ..set(doc, household.toJson())
        ..set(_db.collection('invites').doc(household.inviteCode),
            {'household_id': doc.id})
        ..set(_membersCol(doc.id).doc(creator.id),
            {...creator.toJson(), 'color': MemberColors.options.first});
      try {
        await batch.commit();
        return household;
      } on FirebaseException catch (e) {
        if (e.code != 'permission-denied' || attempt >= 3) rethrow;
      }
    }
  }

  // ── Join household by invite code ──────────────────────────
  /// Returns the household id, or null if the code is unknown.
  /// A rejoining member keeps their colour; a new one gets the first colour
  /// nobody else uses (picked after joining: outsiders can't read members).
  Future<String?> joinByInviteCode(String code, Member member) async {
    final c = code.trim().toUpperCase();
    final invite = await _db.collection('invites').doc(c).get();
    if (!invite.exists) return null;
    final hid = invite.data()!['household_id'] as String;
    final me = _membersCol(hid).doc(member.id);
    await me.set({
      ...member.toJson(),
      'invite_code': c,
      'left_at': FieldValue.delete(),
    }, SetOptions(merge: true));

    final members = (await _membersCol(hid).get())
        .docs
        .map((d) => Member.fromJson(d.data(), d.id))
        .toList();
    final others =
        members.where((m) => m.id != member.id && !m.hasLeft).toList();
    final taken = memberColorHexes(others).values;
    final mine = members.where((m) => m.id == member.id).firstOrNull?.color;
    // A rejoining member keeps their colour unless someone active took it.
    if (mine != null && !taken.contains(mine)) return hid;
    // shortcut: two people joining at once can get the same colour; they can change it in Profile.
    await me.update({'color': firstFreeColor(taken)});
    return hid;
  }

  Future<void> updateProfile(String hid, String uid,
          {required String displayName, required String color}) =>
      _membersCol(hid)
          .doc(uid)
          .update({'display_name': displayName, 'color': color});

  /// Soft leave: the member doc stays (names in history), rules drop access.
  /// My running timers close in the same batch, while I can still write them.
  Future<void> leaveHousehold(String hid, String uid, DateTime now) async {
    final at = Timestamp.fromDate(now);
    final running = await _householdDoc(hid)
        .collection('time_logs')
        .where('person_id', isEqualTo: uid)
        .where('ended_at', isNull: true)
        .get();
    final batch = _db.batch();
    for (final d in running.docs) {
      // same shape as TimeLogRepository.closeSession
      batch.update(d.reference, {
        'ended_at': at,
        'duration_seconds': TimeLog.fromJson(d.data(), d.id).secondsAt(now),
      });
    }
    batch.update(_membersCol(hid).doc(uid), {'left_at': at});
    await batch.commit();
  }

  // ── Stream a household ─────────────────────────────────────
  Stream<Household?> streamHousehold(String householdId) {
    return _householdDoc(householdId).snapshots().map((snap) {
      if (!snap.exists) return null;
      return Household.fromJson(snap.data()!, snap.id);
    });
  }

  // ── Members ────────────────────────────────────────────────
  CollectionReference<Map<String, dynamic>> _membersCol(String hid) =>
      _householdDoc(hid).collection('members');

  Stream<List<Member>> streamMembers(String householdId) {
    return _membersCol(householdId).snapshots().map((snap) =>
        snap.docs.map((d) => Member.fromJson(d.data(), d.id)).toList());
  }

  // ── Helpers ────────────────────────────────────────────────
  String _generateInviteCode() {
    const chars = 'ABCDEFGHJKLMNPQRSTUVWXYZ23456789';
    final rng = Random.secure();
    return List.generate(6, (_) => chars[rng.nextInt(chars.length)]).join();
  }
}
