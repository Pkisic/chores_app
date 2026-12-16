import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:chores/models/models.dart';
import 'package:chores/providers/providers.dart';
import 'package:chores/features/schedule/state/week_providers.dart';
import 'package:chores/features/schedule/views/widgets/running_elsewhere_banner.dart';

void main() {
  TimeLog log(String weekId) => TimeLog(
        id: 'l1',
        itemId: '${weekId}_s1_1',
        weekId: weekId,
        scheduleId: 's1',
        day: 1,
        choreId: 'c1',
        personId: 'ana',
        source: TimeLogSource.timer,
        startedAt: Timestamp.fromDate(DateTime(2026, 10, 19)),
      );

  Future<ProviderContainer> pump(WidgetTester tester, List<TimeLog> logs) async {
    final container = ProviderContainer(overrides: [
      currentWeekIdProvider.overrideWithValue('2026-W44'),
      myRunningLogsProvider.overrideWith((ref) => Stream.value(logs)),
      choresProvider.overrideWith((ref) => Stream.value([
            Chore(id: 'c1', name: 'Dishes', color: '#fff', icon: 'x', durationEstimate: 10)
          ])),
    ]);
    addTearDown(container.dispose);
    await tester.pumpWidget(UncontrolledProviderScope(
      container: container,
      child: const MaterialApp(
        home: Scaffold(body: RunningElsewhereBanner(selectedWeekId: '2026-W44')),
      ),
    ));
    await tester.pump();
    await tester.pump();
    return container;
  }

  testWidgets('shows when my timer runs in another week; tap jumps there',
      (tester) async {
    final c = await pump(tester, [log('2026-W43')]);
    expect(find.text('Timer running: Dishes · Week 43'), findsOneWidget);
    await tester.tap(find.byType(ListTile));
    expect(c.read(selectedWeekIdProvider), '2026-W43');
  });

  testWidgets('hidden when the timer is in the selected week', (tester) async {
    await pump(tester, [log('2026-W44')]);
    expect(find.byType(ListTile), findsNothing);
  });
}
