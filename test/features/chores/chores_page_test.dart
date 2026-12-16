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

    expect(find.text('2 chores. Tap one to edit, swipe left to delete.'),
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
