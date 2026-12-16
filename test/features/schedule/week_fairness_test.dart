import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:chores/features/schedule/state/week_board.dart';
import 'package:chores/features/schedule/state/week_fairness.dart';
import 'package:chores/models/models.dart';

import '../../helpers.dart';

ScheduleItemView item(int day, Map<String, int> byPerson) => ScheduleItemView(
  slot: slot(day: day),
  schedule: const ChoreSchedule(
    id: 's1',
    choreId: 'c1',
    personId: 'ana',
    days: [1],
    recurring: true,
  ),
  chore: const Chore(
    id: 'c1',
    name: 'Dishes',
    color: '#FF6B6B',
    icon: 'clean',
    durationEstimate: 10,
  ),
  status: WeekItemStatus.open,
  completedBy: null,
  loggedSeconds: byPerson.values.fold(0, (a, b) => a + b),
  secondsByPerson: byPerson,
  runningLogs: const [],
  logs: const [],
);

Member member(String id, {bool left = false}) => Member(
  id: id,
  displayName: id,
  joinedAt: Timestamp(1, 0),
  leftAt: left ? Timestamp(2, 0) : null,
);

WeekBoard boardWith(List<ScheduleItemView> items) => WeekBoard(
  weekId: '2026-W43',
  days: {
    for (var d = 1; d <= 7; d++)
      d: items.where((i) => i.slot.day == d).toList(),
  },
  members: const {},
);

void main() {
  test('sums each member\'s seconds across the whole week', () {
    final shares = weekFairness(
      boardWith([
        item(1, {'ana': 600, 'bob': 60}),
        item(3, {'ana': 120}),
      ]),
      [member('ana'), member('bob')],
    );
    expect(shares.map((s) => (s.member.id, s.seconds)), [
      ('ana', 720),
      ('bob', 60),
    ]);
  });

  test('active members with no time still get a share of 0', () {
    final shares = weekFairness(
      boardWith([
        item(1, {'ana': 30}),
      ]),
      [member('ana'), member('bob')],
    );
    expect(shares.map((s) => (s.member.id, s.seconds)), [
      ('ana', 30),
      ('bob', 0),
    ]);
  });

  test('a member who left shows only when they logged time this week', () {
    final members = [
      member('ana'),
      member('cy', left: true),
      member('dee', left: true),
    ];
    final shares = weekFairness(
      boardWith([
        item(2, {'cy': 90}),
      ]),
      members,
    );
    expect(shares.map((s) => s.member.id), ['ana', 'cy']);
  });

  test('time from someone not in the member list is ignored', () {
    final shares = weekFairness(
      boardWith([
        item(1, {'ghost': 90}),
      ]),
      [member('ana')],
    );
    expect(shares.map((s) => (s.member.id, s.seconds)), [('ana', 0)]);
  });
}
