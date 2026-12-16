import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:chores/models/models.dart';
import 'package:chores/repositories/repositories.dart';

import '../helpers.dart';

void main() {
  const cur = '2026-W50';
  late FakeFirebaseFirestore db;
  late ScheduleRepository repo;

  setUp(() {
    db = FakeFirebaseFirestore();
    repo = ScheduleRepository(firestore: db);
  });

  Future<ChoreSchedule> seed({String? from}) => repo.addSchedule(
      hid,
      ChoreSchedule(
          id: '', choreId: 'dishes', personId: 'ana', days: const [1, 4],
          recurring: true, fromWeekId: from));

  // The repo fires writes without awaiting them; let them land first.
  Future<List<ChoreSchedule>> all() async {
    await Future<void>.delayed(Duration.zero);
    return repo.streamSchedules(hid).first;
  }

  ChoreSchedule edited(ChoreSchedule o) =>
      o.copyWith(choreId: 'vacuum', days: [1]);

  test('one-off entry: updated in place', () async {
    final old = (await repo.addSchedule(
        hid,
        const ChoreSchedule(
            id: '', choreId: 'dishes', personId: 'ana', days: [1],
            recurring: false, weekId: cur)));
    final r = await repo.editRecurring(hid, old, old.copyWith(days: [2]),
        currentWeekId: cur);
    expect(r, ScheduleEditResult.updatedInPlace);
    expect((await all()).single.days, [2]);
  });

  test('started this week: updated in place', () async {
    final old = await seed(from: cur);
    final r = await repo.editRecurring(hid, old, edited(old), currentWeekId: cur);
    expect(r, ScheduleEditResult.updatedInPlace);
    expect((await all()), hasLength(1));
  });

  test('past history only: new entry from this week, past weeks keep old',
      () async {
    final old = await seed(from: '2026-W40');
    await db.collection('households').doc(hid).collection('week_items').add(
        {'schedule_id': old.id, 'week_id': '2026-W45'});
    final r = await repo.editRecurring(hid, old, edited(old), currentWeekId: cur);
    expect(r, ScheduleEditResult.fromThisWeek);
    final list = await all();
    final o = list.firstWhere((s) => s.id == old.id);
    final n = list.firstWhere((s) => s.id != old.id);
    expect(o.untilWeekId, '2026-W49');
    expect(o.appliesTo('2026-W45'), isTrue);
    expect(o.appliesTo(cur), isFalse);
    expect(n.choreId, 'vacuum');
    expect(n.fromWeekId, cur);
    expect(n.untilWeekId, isNull);
  });

  test('progress this week: new entry from next week', () async {
    final old = await seed(from: '2026-W40');
    await db.collection('households').doc(hid).collection('time_logs').add(
        {'schedule_id': old.id, 'week_id': cur});
    final r = await repo.editRecurring(hid, old, edited(old), currentWeekId: cur);
    expect(r, ScheduleEditResult.fromNextWeek);
    final list = await all();
    final o = list.firstWhere((s) => s.id == old.id);
    final n = list.firstWhere((s) => s.id != old.id);
    expect(o.appliesTo(cur), isTrue);
    expect(o.appliesTo('2026-W51'), isFalse);
    expect(n.fromWeekId, '2026-W51');
  });
}
