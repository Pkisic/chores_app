import 'package:flutter_test/flutter_test.dart';
import 'package:chores/models/models.dart';

ChoreSchedule rec({String? from, String? until}) => ChoreSchedule(
    id: 's', choreId: 'c', personId: 'p', days: const [1], recurring: true,
    fromWeekId: from, untilWeekId: until);

void main() {
  test('recurring without range applies to every week', () {
    expect(rec().appliesTo('2020-W01'), isTrue);
    expect(rec().appliesTo('2030-W10'), isTrue);
  });

  test('recurring range is inclusive, across the year boundary', () {
    final s = rec(from: '2026-W52', until: '2027-W02');
    expect(s.appliesTo('2026-W51'), isFalse);
    expect(s.appliesTo('2026-W52'), isTrue);
    expect(s.appliesTo('2026-W53'), isTrue);
    expect(s.appliesTo('2027-W01'), isTrue);
    expect(s.appliesTo('2027-W02'), isTrue);
    expect(s.appliesTo('2027-W03'), isFalse);
  });

  test('one-off applies only to its week', () {
    const s = ChoreSchedule(
        id: 's', choreId: 'c', personId: 'p', days: [1], recurring: false,
        weekId: '2026-W50');
    expect(s.appliesTo('2026-W50'), isTrue);
    expect(s.appliesTo('2026-W51'), isFalse);
  });

  test('old docs without from/until parse and round-trip', () {
    final s = ChoreSchedule.fromJson(
        {'chore_id': 'c', 'person_id': 'p', 'days': [1], 'recurring': true}, 'x');
    expect(s.fromWeekId, isNull);
    expect(s.untilWeekId, isNull);
    final j = ChoreSchedule.fromJson(
        {...rec(from: '2026-W01', until: '2026-W05').toJson(), 'days': [1]}, 'x');
    expect(j.fromWeekId, '2026-W01');
    expect(j.untilWeekId, '2026-W05');
  });
}
