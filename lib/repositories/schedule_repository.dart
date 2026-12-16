import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:chores/models/models.dart';
import 'package:chores/shared/week.dart';

enum ScheduleEditResult { updatedInPlace, fromThisWeek, fromNextWeek, notEditable }

/// Repository for schedule (chore ↔ person ↔ days) CRUD.
class ScheduleRepository {
  final FirebaseFirestore _db;

  ScheduleRepository({FirebaseFirestore? firestore})
      : _db = firestore ?? FirebaseFirestore.instance;

  CollectionReference<Map<String, dynamic>> _scheduleCol(String hid) =>
      _db.collection('households').doc(hid).collection('schedule');

  Stream<List<ChoreSchedule>> streamSchedules(String householdId) {
    return _scheduleCol(householdId).snapshots().map((snap) => snap.docs
        .map((d) => ChoreSchedule.fromJson(d.data(), d.id))
        .toList());
  }

  Future<ChoreSchedule> addSchedule(
      String householdId, ChoreSchedule schedule) async {
    final doc = _scheduleCol(householdId).doc();
    final created = schedule.copyWith(id: doc.id);
    await doc.set(created.toJson());
    return created;
  }

  Future<void> updateSchedule(
      String householdId, ChoreSchedule schedule) async {
    await _scheduleCol(householdId).doc(schedule.id).update(schedule.toJson());
  }

  /// Edits a recurring entry without rewriting past weeks: the old entry is
  /// closed (`until_week_id`) and the edit becomes a new entry from the first
  /// week that has no progress on the old one. The write is not awaited; only
  /// the history reads are.
  Future<ScheduleEditResult> editRecurring(
    String householdId,
    ChoreSchedule old,
    ChoreSchedule updated, {
    required String currentWeekId,
    void Function(Object error)? onError,
  }) async {
    final ref = _scheduleCol(householdId);
    final until = old.untilWeekId, from = old.fromWeekId;
    // Never move an existing until later: ended or ending entries are history.
    if (old.recurring && until != null && until.compareTo(currentWeekId) <= 0) {
      return ScheduleEditResult.notEditable;
    }
    // One-off, or not started before this week: nothing to keep.
    if (!old.recurring || (from != null && from.compareTo(currentWeekId) >= 0)) {
      final merged = updated.copyWith(
          fromWeekId: old.fromWeekId, untilWeekId: old.untilWeekId);
      ref.doc(old.id).update(merged.toJson()).then<void>((_) {}, onError: onError);
      return ScheduleEditResult.updatedInPlace;
    }
    final hasHistory = await _hasRecords(householdId, 'week_items', old.id,
            currentWeekId) ||
        await _hasRecords(householdId, 'time_logs', old.id, currentWeekId);
    final result = hasHistory
        ? ScheduleEditResult.fromNextWeek
        : ScheduleEditResult.fromThisWeek;
    final effFrom =
        hasHistory ? WeekId.shift(currentWeekId, 1) : currentWeekId;
    final batch = _db.batch();
    batch.update(ref.doc(old.id), {'until_week_id': WeekId.shift(effFrom, -1)});
    final created = updated.copyWith(id: ref.doc().id, fromWeekId: effFrom);
    batch.set(ref.doc(created.id), {
      ...created.toJson(),
      'from_week_id': updated.recurring ? effFrom : null,
      'until_week_id': null,
    });
    batch.commit().then<void>((_) {}, onError: onError);
    return result;
  }

  Future<bool> _hasRecords(
      String householdId, String col, String scheduleId, String weekId) async {
    final snap = await _db
        .collection('households')
        .doc(householdId)
        .collection(col)
        .where('schedule_id', isEqualTo: scheduleId)
        .where('week_id', isEqualTo: weekId)
        .limit(1)
        .get();
    return snap.docs.isNotEmpty;
  }

  Future<void> deleteSchedule(String householdId, String scheduleId,
      {WriteBatch? batch}) async {
    final doc = _scheduleCol(householdId).doc(scheduleId);
    if (batch != null) {
      batch.delete(doc);
    } else {
      await doc.delete();
    }
  }
}
