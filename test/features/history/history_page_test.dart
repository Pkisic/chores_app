import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:chores/features/history/views/history_page.dart';
import 'package:chores/features/schedule/views/widgets/session_editing.dart';
import 'package:chores/providers/providers.dart';

import '../../helpers.dart';

void main() {
  late FakeFirebaseFirestore db;
  late SharedPreferences prefs;
  // Wednesday of 2026-W43; last week is 2026-W42.
  final now = DateTime(2026, 10, 21, 18);

  Future<void> addLog(String item, String person, int seconds,
      {String source = 'timer', int minute = 0}) {
    final parts = item.split('_');
    final start = Timestamp.fromDate(
        DateTime(2026, 10, 21, 9, minute)); // order only, date comes from item
    return db.collection('households').doc(hid).collection('time_logs').add({
      'item_id': item,
      'week_id': parts[0],
      'schedule_id': parts[1],
      'day': int.parse(parts[2]),
      'chore_id': 'c1',
      'person_id': person,
      'source': source,
      'started_at': start,
      'ended_at': start,
      'duration_seconds': seconds,
    });
  }

  setUp(() async {
    db = FakeFirebaseFirestore();
    SharedPreferences.setMockInitialValues({'household_id': hid});
    prefs = await SharedPreferences.getInstance();
    final house = db.collection('households').doc(hid);
    await house.set({'invite_code': 'K7MQ4P', 'created_at': Timestamp(0, 0)});
    final members = house.collection('members');
    await members.doc('ana').set(
        {'display_name': 'Ana', 'joined_at': Timestamp(1, 0), 'color': '#FF6B6B'});
    await members.doc('bo').set(
        {'display_name': 'Bo', 'joined_at': Timestamp(2, 0), 'color': '#4ECDC4'});
    await members.doc('cy').set({
      'display_name': 'Cy',
      'joined_at': Timestamp(3, 0),
      'color': '#45B7D1',
      'left_at': Timestamp(4, 0),
    });
    await house.collection('chores').doc('c1').set({
      'name': 'Vacuum',
      'color': '#4ECDC4',
      'icon': 'vacuum',
      'duration_estimate': 30,
    });
    // today (Wed = day 3): Bo twice, Ana by hand
    await addLog('2026-W43_s1_3', 'bo', 20 * 60, minute: 1);
    await addLog('2026-W43_s1_3', 'bo', 14 * 60, minute: 2);
    await addLog('2026-W43_s2_3', 'ana', 5 * 60, source: 'manual', minute: 3);
    // last week: Ana 2h 10m, Cy (left) 40 min, Bo nothing
    await addLog('2026-W42_s1_1', 'ana', 130 * 60);
    await addLog('2026-W42_s1_2', 'cy', 40 * 60);
  });

  Future<void> pumpHistory(WidgetTester tester) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 3; // 360 dp wide
    addTearDown(tester.view.reset);
    await tester.pumpWidget(ProviderScope(
      overrides: [
        sharedPrefsProvider.overrideWithValue(prefs),
        firestoreProvider.overrideWithValue(db),
        currentMemberIdProvider.overrideWithValue('ana'),
        clockProvider.overrideWithValue(() => now),
      ],
      child: const MaterialApp(home: HistoryPage()),
    ));
    await tester.pumpAndSettle();
  }

  testWidgets('rows show who, how and a short duration', (tester) async {
    await pumpHistory(tester);

    expect(find.text('Tap a time to fix or delete it.'), findsOneWidget);
    expect(find.text('Today'), findsOneWidget);
    expect(find.text('Bo, 2 sessions'), findsOneWidget);
    expect(find.text('You, added by hand'), findsOneWidget);
    expect(find.text('34 min'), findsOneWidget);
    expect(find.text('5 min'), findsOneWidget);
    expect(find.text('Cy'), findsWidgets, reason: 'a member who left keeps their name');
    expect(tester.takeException(), isNull);
  });

  testWidgets('last week bars: active members plus who left with time',
      (tester) async {
    await pumpHistory(tester);
    await tester.scrollUntilVisible(
        find.text('Last week, time on chores'), 200);

    Finder inBars(String text) => find.descendant(
        of: find.byKey(const Key('last-week')), matching: find.text(text));
    expect(inBars('You'), findsOneWidget);
    expect(inBars('2h 10m'), findsOneWidget);
    expect(inBars('Cy'), findsOneWidget, reason: 'left, but logged time');
    expect(inBars('40 min'), findsOneWidget);
    expect(inBars('Bo'), findsOneWidget);
    expect(inBars('0 min'), findsOneWidget, reason: 'Bo, no time');
  });

  testWidgets('tapping the duration opens the sessions sheet', (tester) async {
    await pumpHistory(tester);

    await tester.tap(find.text('34 min'));
    await tester.pumpAndSettle();

    expect(find.byType(SessionsSheet), findsOneWidget);
    expect(find.byType(SessionRow), findsNWidgets(2));
  });
}
