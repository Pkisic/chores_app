import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:chores/features/profile/views/profile_page.dart';
import 'package:chores/providers/providers.dart';

import '../../helpers.dart';

void main() {
  late FakeFirebaseFirestore db;
  late SharedPreferences prefs;

  DocumentReference<Map<String, dynamic>> member(String uid) =>
      db.collection('households').doc(hid).collection('members').doc(uid);

  setUp(() async {
    db = FakeFirebaseFirestore();
    SharedPreferences.setMockInitialValues({'household_id': hid});
    prefs = await SharedPreferences.getInstance();
    await db
        .collection('households')
        .doc(hid)
        .set({'invite_code': 'ABCDEF', 'created_at': Timestamp(0, 0)});
    await member('ana').set(
        {'display_name': 'Ana', 'joined_at': Timestamp(1, 0), 'color': '#FF6B6B'});
    await member('bo').set(
        {'display_name': 'Bo', 'joined_at': Timestamp(2, 0), 'color': '#4ECDC4'});
    await member('cy').set({
      'display_name': 'Cy',
      'joined_at': Timestamp(3, 0),
      'color': '#45B7D1',
      'left_at': Timestamp(4, 0),
    });
  });

  Future<void> pumpProfile(WidgetTester tester) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 3; // 360 dp wide, a small phone
    addTearDown(tester.view.reset);
    await tester.pumpWidget(ProviderScope(
      overrides: [
        sharedPrefsProvider.overrideWithValue(prefs),
        firestoreProvider.overrideWithValue(db),
        currentMemberIdProvider.overrideWithValue('ana'),
      ],
      child: MaterialApp(
        home: Builder(
          builder: (context) => TextButton(
            onPressed: () => Navigator.of(context).push(
                MaterialPageRoute<void>(builder: (_) => const ProfilePage())),
            child: const Text('open'),
          ),
        ),
      ),
    ));
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
  }

  testWidgets('shows the household and fades a colour someone else uses',
      (tester) async {
    await pumpProfile(tester);

    expect(find.text('Profile'), findsOneWidget);
    expect(find.text('Ana (you)'), findsOneWidget);
    expect(find.text('Bo'), findsOneWidget);
    expect(find.text('Cy'), findsNothing, reason: 'Cy left');
    expect(
        find.text('Faded colours are already used by someone in your household.'),
        findsOneWidget);
    expect(find.bySemanticsLabel('Teal, used by Bo'), findsOneWidget);

    // tapping the taken colour does not select it
    await tester.tap(find.bySemanticsLabel('Teal, used by Bo'));
    await tester.tap(find.text('Save changes'));
    await tester.pumpAndSettle();
    expect((await member('ana').get()).data()!['color'], '#FF6B6B');
  });

  testWidgets('colour swatches can be picked by a screen reader',
      (tester) async {
    await pumpProfile(tester);
    final handle = tester.ensureSemantics();

    final sky = tester.getSemantics(find.bySemanticsLabel('Sky blue'));
    expect(sky.getSemanticsData().hasAction(SemanticsAction.tap), isTrue);
    final taken = tester.getSemantics(find.bySemanticsLabel('Teal, used by Bo'));
    expect(taken.getSemanticsData().hasAction(SemanticsAction.tap), isFalse);
    handle.dispose();
  });

  testWidgets('Save writes name and colour and closes', (tester) async {
    await pumpProfile(tester);

    await tester.enterText(find.byType(TextField), 'Ana B');
    await tester.tap(find.bySemanticsLabel('Sky blue')); // free: Cy left
    await tester.tap(find.text('Save changes'));
    await tester.pumpAndSettle();

    final d = (await member('ana').get()).data()!;
    expect(d['display_name'], 'Ana B');
    expect(d['color'], '#45B7D1');
    expect(find.text('open'), findsOneWidget, reason: 'page closed');
  });

  testWidgets('Leave asks first, then leaves and clears the household',
      (tester) async {
    await pumpProfile(tester);

    await tester.ensureVisible(find.text('Leave household'));
    await tester.tap(find.text('Leave household'));
    await tester.pumpAndSettle();
    expect(find.text('Leave household?'), findsOneWidget);
    expect(
        find.text(
            "You'll lose access until you rejoin with the invite code. Your history stays."),
        findsOneWidget);

    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    expect((await member('ana').get()).data()!['left_at'], isNull);

    await tester.tap(find.text('Leave household'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Leave'));
    await tester.pumpAndSettle();

    expect((await member('ana').get()).data()!['left_at'], isA<Timestamp>());
    expect(prefs.getString('household_id'), isNull);
    expect(find.text('open'), findsOneWidget, reason: 'profile closed');
  });
}
