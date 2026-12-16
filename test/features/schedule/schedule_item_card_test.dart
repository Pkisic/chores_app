import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:chores/features/schedule/state/week_board.dart';
import 'package:chores/features/schedule/views/widgets/schedule_item_card.dart';
import 'package:chores/models/models.dart';
import 'package:chores/providers/providers.dart';

import '../../helpers.dart';

void main() {
  Future<int> pumpAndSwipe(WidgetTester tester, String button) async {
    var deleted = 0;
    final view = ScheduleItemView(
      slot: slot(),
      schedule: const ChoreSchedule(
          id: 's1', choreId: 'c1', personId: 'ana', days: [1], recurring: true),
      chore: const Chore(
          id: 'c1',
          name: 'Dishes',
          color: '#FF6B6B',
          icon: 'cleaning_services',
          durationEstimate: 10),
      status: WeekItemStatus.open,
      completedBy: null,
      loggedSeconds: 0,
      secondsByPerson: const {},
      runningLogs: const [],
      logs: const [],
    );
    await tester.pumpWidget(ProviderScope(
      overrides: [currentMemberIdProvider.overrideWithValue('ana')],
      child: MaterialApp(
        home: Scaffold(
          body: ScheduleItemCard(
            view: view,
            board: const WeekBoard(weekId: '2026-W43', days: {}, members: {}),
            onEdit: () {},
            onDelete: () => deleted++,
          ),
        ),
      ),
    ));
    await tester.drag(find.text('Dishes'), const Offset(-600, 0));
    await tester.pumpAndSettle();
    expect(find.text('Delete schedule?'), findsOneWidget);
    expect(
        find.text(
            'Remove "Dishes" from every week? Its logged time stays in History.'),
        findsOneWidget);
    await tester.tap(find.text(button));
    await tester.pumpAndSettle();
    return deleted;
  }

  testWidgets('Cancel keeps the entry', (tester) async {
    expect(await pumpAndSwipe(tester, 'Cancel'), 0);
    expect(find.text('Dishes'), findsOneWidget);
  });

  testWidgets('Delete calls onDelete once', (tester) async {
    expect(await pumpAndSwipe(tester, 'Delete'), 1);
    expect(find.text('Dishes'), findsOneWidget,
        reason: 'card stays until the parent rebuilds without it');
  });

  testWidgets('an assignee who left shows Left next to the name',
      (tester) async {
    final view = ScheduleItemView(
      slot: slot(assignedPersonId: 'cy'),
      schedule: const ChoreSchedule(
          id: 's1', choreId: 'c1', personId: 'cy', days: [1], recurring: true),
      chore: const Chore(
          id: 'c1',
          name: 'Dishes',
          color: '#FF6B6B',
          icon: 'cleaning_services',
          durationEstimate: 10),
      status: WeekItemStatus.open,
      completedBy: null,
      loggedSeconds: 0,
      secondsByPerson: const {},
      runningLogs: const [],
      logs: const [],
    );
    final cy = Member(
        id: 'cy',
        displayName: 'Cy',
        joinedAt: Timestamp(1, 0),
        leftAt: Timestamp(2, 0));
    await tester.pumpWidget(ProviderScope(
      overrides: [currentMemberIdProvider.overrideWithValue('ana')],
      child: MaterialApp(
        home: Scaffold(
          body: ScheduleItemCard(
            view: view,
            board: WeekBoard(
                weekId: '2026-W43', days: const {}, members: {'cy': cy}),
            onEdit: () {},
            onDelete: () {},
          ),
        ),
      ),
    ));

    expect(find.text('Cy'), findsOneWidget);
    expect(find.text('Left'), findsOneWidget);
  });
}
