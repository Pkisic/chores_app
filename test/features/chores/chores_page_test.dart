import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:chores/features/chores/views/chores_page.dart';
import 'package:chores/providers/providers.dart';

import '../../helpers.dart';

void main() {
  late FakeFirebaseFirestore db;
  late SharedPreferences prefs;
  const longName = 'Clean the windows in every room upstairs'; // 40 chars

  setUp(() async {
    db = FakeFirebaseFirestore();
    SharedPreferences.setMockInitialValues({'household_id': hid});
    prefs = await SharedPreferences.getInstance();
    final house = db.collection('households').doc(hid);
    await house.set({'invite_code': 'K7MQ4P', 'created_at': Timestamp(0, 0)});
    await house.collection('members').doc('ana').set(
        {'display_name': 'Ana', 'joined_at': Timestamp(1, 0), 'color': '#FF6B6B'});
    await house.collection('chores').doc('c1').set({
      'name': longName,
      'color': '#4ECDC4',
      'icon': 'windows',
      'duration_estimate': 35,
    });
    await house.collection('chores').doc('c2').set({
      'name': 'Dishes',
      'color': '#FF6B6B',
      'icon': 'dishes',
      'duration_estimate': 20,
      'points': 2,
      'repeatable': true,
    });
    await house.collection('chores').doc('c3').set({
      'name': 'Water plants',
      'color': '#FF6B6B',
      'icon': 'clean',
      'duration_estimate': 5,
      'points': 0,
      'repeatable': true,
    });
  });

  Future<void> pumpChores(WidgetTester tester) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 3; // 360 dp wide, a small phone
    addTearDown(tester.view.reset);
    await tester.pumpWidget(ProviderScope(
      overrides: [
        sharedPrefsProvider.overrideWithValue(prefs),
        firestoreProvider.overrideWithValue(db),
        currentMemberIdProvider.overrideWithValue('ana'),
      ],
      child: const MaterialApp(home: ChoresPage()),
    ));
    await tester.pumpAndSettle();
  }

  testWidgets('two-column grid; a 40-char name fits without overflow',
      (tester) async {
    await pumpChores(tester);

    expect(find.text('3 chores. Tap one to edit, swipe left to delete.'),
        findsOneWidget);
    expect(find.text('About 35 min'), findsOneWidget);
    expect(find.text('About 20 min'), findsOneWidget);

    final long = tester.getTopLeft(find.text(longName));
    final short = tester.getTopLeft(find.text('Dishes'));
    expect(long.dy, short.dy, reason: 'side by side in one row');
    expect(long.dx, isNot(short.dx));
    expect(tester.widget<Text>(find.text(longName)).maxLines, 2);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Copy puts the invite code on the clipboard', (tester) async {
    String? copied;
    tester.binding.defaultBinaryMessenger
        .setMockMethodCallHandler(SystemChannels.platform, (call) async {
      if (call.method == 'Clipboard.setData') {
        copied = (call.arguments as Map)['text'] as String;
      }
      return null;
    });
    addTearDown(() => tester.binding.defaultBinaryMessenger
        .setMockMethodCallHandler(SystemChannels.platform, null));
    await pumpChores(tester);

    expect(find.text('Invite code for your household'), findsOneWidget);
    expect(find.text('K7MQ4P'), findsOneWidget);
    await tester.tap(find.text('Copy'));
    await tester.pump();

    expect(copied, 'K7MQ4P');
    expect(find.text('Invite code copied'), findsOneWidget);
  });

  testWidgets('tiles show points; Did it again only when repeatable and > 0',
      (tester) async {
    await pumpChores(tester);

    expect(find.text('0 pts'), findsNWidgets(2), reason: 'legacy doc reads 0');
    expect(find.text('2 pts'), findsOneWidget);
    final again = find.widgetWithText(OutlinedButton, 'Did it again');
    expect(again, findsOneWidget, reason: 'Dishes only');
    expect(tester.getSize(again).height, greaterThanOrEqualTo(44));

    await tester.tap(again);
    await tester.pump();
    expect(find.text('+2 points'), findsOneWidget);
    final entries = await db.collection('households/$hid/points').get();
    expect(entries.docs.single.data(), containsPair('person_id', 'ana'));
    expect(entries.docs.single.data(), containsPair('source', 'extra'));
  });

  testWidgets('1 point reads singular on the tile and the SnackBar',
      (tester) async {
    await db.doc('households/$hid/chores/c2').update({'points': 1});
    await pumpChores(tester);

    expect(find.text('1 pt'), findsOneWidget);
    await tester.tap(find.widgetWithText(OutlinedButton, 'Did it again'));
    await tester.pump();
    expect(find.text('+1 point'), findsOneWidget);
  });

  testWidgets('a new chore saves its points and repeatable switch',
      (tester) async {
    await pumpChores(tester);
    await tester.tap(find.byTooltip('Add chore'));
    await tester.pumpAndSettle();

    final name = tester.widget<TextField>(find.byType(TextField));
    expect(name.maxLength, 60);
    final stepper = find.ancestor(
        of: find.byTooltip('More points'), matching: find.byType(Row));
    Finder value(String v) =>
        find.descendant(of: stepper.first, matching: find.text(v));
    expect(value('1'), findsOneWidget, reason: 'new chores start at 1');
    await tester.enterText(find.byType(TextField), 'Laundry');
    await tester.tap(find.byTooltip('More points'));
    await tester.tap(find.byTooltip('More points'));
    await tester.pump();
    expect(value('3'), findsOneWidget);
    expect(tester.getSize(find.byTooltip('Fewer points')).height,
        greaterThanOrEqualTo(44));
    expect(find.text('Can be done several times'), findsOneWidget);
    await tester.ensureVisible(find.byType(Switch));
    await tester.tap(find.byType(Switch));
    await tester.pump();
    await tester.ensureVisible(find.text('Add Chore'));
    await tester.tap(find.text('Add Chore'));
    await tester.pumpAndSettle();

    final saved = await db
        .collection('households/$hid/chores')
        .where('name', isEqualTo: 'Laundry')
        .get();
    expect(saved.docs.single.data(), containsPair('points', 3));
    expect(saved.docs.single.data(), containsPair('repeatable', true));
  });

  testWidgets('Profile button opens Profile for a screen reader too',
      (tester) async {
    await pumpChores(tester);
    final handle = tester.ensureSemantics();

    final button = tester.getSemantics(find.bySemanticsLabel('Profile'));
    expect(button.getSemanticsData().hasAction(SemanticsAction.tap), isTrue);
    tester.binding.performSemanticsAction(SemanticsActionEvent(
        type: SemanticsAction.tap, nodeId: button.id, viewId: tester.view.viewId));
    await tester.pumpAndSettle();
    expect(find.text('Your colour'), findsOneWidget);
    handle.dispose();
  });
}
