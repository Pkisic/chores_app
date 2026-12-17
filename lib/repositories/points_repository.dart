import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:chores/models/models.dart';

/// The points log: one entry per earning. Balances are summed from it.
class PointsRepository {
  final FirebaseFirestore _db;

  PointsRepository({FirebaseFirestore? firestore})
    : _db = firestore ?? FirebaseFirestore.instance;

  CollectionReference<Map<String, dynamic>> _points(String hid) =>
      _db.collection('households').doc(hid).collection('points');

  // shortcut: loads every entry, fine for one household; add a limit if it grows
  Stream<List<PointEntry>> streamEntries(String householdId) {
    return _points(householdId)
        .orderBy('at', descending: true)
        .snapshots()
        .map(
          (s) =>
              s.docs.map((d) => PointEntry.fromJson(d.data(), d.id)).toList(),
        );
  }

  /// Credits [personId] for a scheduled item. A set, so completing again
  /// overwrites instead of double-counting. 0-point chores write nothing.
  void awardItem(
    String householdId, {
    required String itemId,
    required String weekId,
    required String personId,
    required Chore chore,
    required DateTime at,
    required WriteBatch batch,
  }) {
    if (chore.points == 0) return;
    batch.set(
      _points(householdId).doc(PointEntry.itemDocId(itemId)),
      _entry(
        personId,
        chore,
        at,
        PointSource.item,
        itemId: itemId,
        weekId: weekId,
      ),
    );
  }

  /// Undo of [awardItem]; deleting a missing entry is fine.
  void removeItem(
    String householdId,
    String itemId, {
    required WriteBatch batch,
  }) => batch.delete(_points(householdId).doc(PointEntry.itemDocId(itemId)));

  /// A repeat completion of a done item, tied to it so its card can sum
  /// them. 0-point chores write nothing.
  Future<void> addExtra(
    String householdId, {
    required String personId,
    required Chore chore,
    required String itemId,
    required String weekId,
    required DateTime at,
    WriteBatch? batch,
  }) async {
    if (chore.points == 0) return;
    final doc = _points(householdId).doc();
    final data = _entry(personId, chore, at, PointSource.extra,
        itemId: itemId, weekId: weekId);
    if (batch != null) {
      batch.set(doc, data);
    } else {
      await doc.set(data);
    }
  }

  Map<String, dynamic> _entry(
    String personId,
    Chore chore,
    DateTime at,
    PointSource source, {
    String? itemId,
    String? weekId,
  }) => PointEntry(
    id: '',
    personId: personId,
    points: chore.points,
    choreId: chore.id,
    choreName: chore.name,
    source: source,
    itemId: itemId,
    weekId: weekId,
    at: at,
  ).toJson();
}
