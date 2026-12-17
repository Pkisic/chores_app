import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:chores/models/models.dart';
import 'package:chores/repositories/repositories.dart';

import '../helpers.dart';

void main() {
  late FakeFirebaseFirestore db;
  late PointsRepository repo;
  const chore = Chore(
    id: 'c1',
    name: 'Dishes',
    color: '#FF6B6B',
    icon: 'x',
    durationEstimate: 10,
    points: 3,
  );
  final at = DateTime(2026, 12, 16, 9);

  CollectionReference<Map<String, dynamic>> points() =>
      db.collection('households').doc(hid).collection('points');

  setUp(() {
    db = FakeFirebaseFirestore();
    repo = PointsRepository(firestore: db);
  });

  Future<void> award(String person, Chore c) {
    final batch = db.batch();
    repo.awardItem(
      hid,
      itemId: 'i1',
      weekId: '2026-W51',
      personId: person,
      chore: c,
      at: at,
      batch: batch,
    );
    return batch.commit();
  }

  test('awardItem twice writes one doc, last person wins', () async {
    await award('ana', chore);
    await award('bo', chore);

    final docs = (await points().get()).docs;
    expect(docs.single.id, 'item_i1');
    final e = PointEntry.fromJson(docs.single.data(), docs.single.id);
    expect(e.personId, 'bo');
    expect(e.points, 3);
    expect(e.source, PointSource.item);
    expect(e.itemId, 'i1');
    expect(e.weekId, '2026-W51');
    expect(e.choreName, 'Dishes');
    expect(e.at, at);
  });

  test('a 0-point chore writes nothing', () async {
    await award('ana', chore.copyWith(points: 0));
    await repo.addExtra(
      hid,
      personId: 'ana',
      chore: chore.copyWith(points: 0),
      itemId: 'i1',
      weekId: '2026-W51',
      at: at,
    );
    expect((await points().get()).docs, isEmpty);
  });

  test(
    'removeItem deletes the entry and a missing one does not throw',
    () async {
      await award('ana', chore);
      for (var i = 0; i < 2; i++) {
        final batch = db.batch();
        repo.removeItem(hid, 'i1', batch: batch);
        await batch.commit();
      }
      expect((await points().get()).docs, isEmpty);
    },
  );

  test('addExtra is tied to its item, streamEntries newest first', () async {
    await award('ana', chore);
    await repo.addExtra(
      hid,
      personId: 'bo',
      chore: chore,
      itemId: 'i1',
      weekId: '2026-W51',
      at: at.add(const Duration(hours: 1)),
    );

    final entries = await repo.streamEntries(hid).first;
    expect(entries.map((e) => e.source), [PointSource.extra, PointSource.item]);
    final extra = entries.first;
    expect(extra.personId, 'bo');
    expect(extra.itemId, 'i1');
    expect(extra.weekId, '2026-W51');
    expect(extra.id, isNot('item_i1'), reason: 'never overwrites the item entry');
  });
}
