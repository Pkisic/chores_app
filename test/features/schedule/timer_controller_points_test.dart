import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:chores/models/models.dart';
import 'package:chores/providers/providers.dart';
import 'package:chores/features/schedule/state/timer_controller.dart';

import '../../helpers.dart';

const repeatable = 'c1'; // 3 points, can be done several times
const once = 'c2'; // 2 points
const free = 'c0'; // 0 points, repeatable

void main() {
  late FakeFirebaseFirestore db;
  late SharedPreferences prefs;
  final now = DateTime(2026, 10, 19, 10);
  final containers = <ProviderContainer>[];

  setUp(() async {
    db = FakeFirebaseFirestore();
    SharedPreferences.setMockInitialValues({'household_id': hid});
    prefs = await SharedPreferences.getInstance();
    final house = db.collection('households').doc(hid);
    for (final (id, left) in [('ana', false), ('bob', false), ('cy', true)]) {
      await house.collection('members').doc(id).set({
        'display_name': id,
        'joined_at': Timestamp(1, 0),
        if (left) 'left_at': Timestamp(2, 0),
      });
    }
    for (final (id, points, again) in [
      (repeatable, 3, true),
      (once, 2, false),
      (free, 0, true),
    ]) {
      await house
          .collection('chores')
          .doc(id)
          .set(
            Chore(
              id: id,
              name: 'Chore $id',
              color: '#FF6B6B',
              icon: 'clean',
              durationEstimate: 10,
              points: points,
              repeatable: again,
            ).toJson(),
          );
    }
  });

  tearDown(() {
    for (final c in containers) {
      c.dispose();
    }
    containers.clear();
  });

  Future<TimerController> controllerFor(String memberId) async {
    final container = ProviderContainer(
      overrides: [
        firestoreProvider.overrideWithValue(db),
        sharedPrefsProvider.overrideWithValue(prefs),
        currentMemberIdProvider.overrideWithValue(memberId),
        clockProvider.overrideWithValue(() => now),
      ],
    );
    containers.add(container);
    // The schedule screen keeps these loaded; the controller reads them.
    await container.read(choresProvider.future);
    await container.read(membersProvider.future);
    return container.read(timerControllerProvider);
  }

  Future<List<PointEntry>> entries() async {
    final snap = await db.collection('households/$hid/points').get();
    return snap.docs.map((d) => PointEntry.fromJson(d.data(), d.id)).toList();
  }

  Future<bool> isDone(ScheduleSlot s) async {
    final doc = await db.doc('households/$hid/week_items/${s.itemId}').get();
    return doc.data()?['status'] == 'done';
  }

  test('complete credits me with the chore points', () async {
    final s = slot(choreId: repeatable);
    await (await controllerFor('ana')).complete(s);

    final e = (await entries()).single;
    expect(e.id, PointEntry.itemDocId(s.itemId));
    expect(e.personId, 'ana');
    expect(e.points, 3);
    expect(e.source, PointSource.item);
    expect(e.at, now);
  });

  test(
    'a chore that is not loaded earns nothing but still completes',
    () async {
      final s = slot(choreId: 'gone');
      await (await controllerFor('ana')).complete(s);
      expect(await entries(), isEmpty);
      expect(await isDone(s), isTrue);
    },
  );

  test('a 0-point chore completes without an entry', () async {
    final s = slot(choreId: free);
    await (await controllerFor('ana')).complete(s);
    expect(await entries(), isEmpty);
    expect(await isDone(s), isTrue);
  });

  test('addManual on an open item credits the person credited', () async {
    final s = slot(choreId: once);
    await (await controllerFor(
      'ana',
    )).addManual(s, personId: 'bob', seconds: 60);

    final e = (await entries()).single;
    expect(e.id, PointEntry.itemDocId(s.itemId));
    expect(e.personId, 'bob');
    expect(e.points, 2);
  });

  test('addManual for someone who left completes without points', () async {
    final s = slot(choreId: once);
    await (await controllerFor(
      'ana',
    )).addManual(s, personId: 'cy', seconds: 60);

    expect(await entries(), isEmpty);
    expect(await isDone(s), isTrue);
  });

  test(
    'addManual on a done repeatable item adds one extra, item unchanged',
    () async {
      final s = slot(choreId: repeatable);
      final ana = await controllerFor('ana');
      await ana.complete(s);
      await ana.addManual(s, personId: 'bob', seconds: 60);

      final all = await entries();
      expect(all, hasLength(2));
      final item = all.singleWhere((e) => e.source == PointSource.item);
      expect(item.personId, 'ana');
      final extra = all.singleWhere((e) => e.source == PointSource.extra);
      expect(extra.personId, 'bob');
      expect(extra.points, 3);
    },
  );

  test('addManual on a done non-repeatable item adds nothing', () async {
    final s = slot(choreId: once);
    final ana = await controllerFor('ana');
    await ana.complete(s);
    await ana.addManual(s, personId: 'bob', seconds: 60);

    final e = (await entries()).single;
    expect(e.personId, 'ana');
  });

  test('reopen removes the item entry', () async {
    final s = slot(choreId: repeatable);
    final ana = await controllerFor('ana');
    await ana.complete(s);
    await ana.reopen(s);

    expect(await entries(), isEmpty);
    expect(await isDone(s), isFalse);
  });

  test('deleting the last session removes the item entry', () async {
    final s = slot(choreId: repeatable);
    final ana = await controllerFor('ana');
    await ana.addManual(s, personId: 'ana', seconds: 60);
    expect(await entries(), hasLength(1));

    final log = await db.collection('households/$hid/time_logs').get();
    await ana.deleteLog(
      TimeLog.fromJson(log.docs.single.data(), log.docs.single.id),
    );

    expect(await entries(), isEmpty);
    expect(await isDone(s), isFalse);
  });

  test('starting a done repeatable item again earns its points again',
      () async {
    final s = slot(choreId: repeatable);
    final ana = await controllerFor('ana');
    await ana.start(s);
    await ana.complete(s);
    await ana.start(s);
    await ana.complete(s);

    final all = await entries();
    expect(all, hasLength(2));
    expect(all.where((e) => e.source == PointSource.item), hasLength(1));
    final extra = all.singleWhere((e) => e.source == PointSource.extra);
    expect(extra.personId, 'ana');
    expect(extra.points, 3);
    expect(extra.itemId, s.itemId, reason: 'tied to its card');
    // Both runs are sessions, so both show in History.
    final logs = await db.collection('households/$hid/time_logs').get();
    expect(logs.docs, hasLength(2));
  });

  test('completing a done non-repeatable item again adds nothing', () async {
    final s = slot(choreId: once);
    final ana = await controllerFor('ana');
    await ana.complete(s);
    await ana.complete(s);

    expect((await entries()).single.source, PointSource.item);
  });
}
