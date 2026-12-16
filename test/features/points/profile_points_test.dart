import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:chores/features/profile/views/profile_page.dart';
import 'package:chores/models/models.dart';
import 'package:chores/providers/providers.dart';
import 'package:chores/repositories/repositories.dart';

import '../../helpers.dart';

/// The rules deny a redeem whose cost or title is stale.
class _DenyingRewardRepo extends RewardRepository {
  _DenyingRewardRepo(FirebaseFirestore db) : super(firestore: db);

  @override
  Future<void> redeem(String householdId,
          {required Reward reward,
          required String by,
          required String forId,
          required DateTime at}) =>
      Future.error(FirebaseException(
          plugin: 'cloud_firestore', code: 'permission-denied'));
}

void main() {
  late FakeFirebaseFirestore db;
  late SharedPreferences prefs;

  DocumentReference<Map<String, dynamic>> house() =>
      db.collection('households').doc(hid);
  CollectionReference<Map<String, dynamic>> col(String name) =>
      house().collection(name);

  Future<void> member(String uid, String name, int joined,
          {bool left = false}) =>
      col('members').doc(uid).set({
        'display_name': name,
        'joined_at': Timestamp(joined, 0),
        if (left) 'left_at': Timestamp(joined + 1, 0),
      });

  Future<void> entry(String id, String person, int points,
          {PointSource source = PointSource.item,
          String chore = 'Dishes',
          int day = 16}) =>
      col('points').doc(id).set(PointEntry(
            id: id,
            personId: person,
            points: points,
            choreId: 'c1',
            choreName: chore,
            source: source,
            at: DateTime(2026, 12, day),
          ).toJson());

  Future<void> redemption(String id, String by, String forId, int cost,
          {RedemptionStatus status = RedemptionStatus.requested,
          String title = 'Massage',
          int minute = 0}) =>
      col('redemptions').doc(id).set(Redemption(
            id: id,
            rewardId: 'rw',
            title: title,
            cost: cost,
            by: by,
            forId: forId,
            status: status,
            createdAt: DateTime(2026, 12, 16, 10, minute),
          ).toJson());

  Future<void> reward(String id, String title, int cost) =>
      col('rewards').doc(id).set({'title': title, 'cost': cost});

  setUp(() async {
    db = FakeFirebaseFirestore();
    SharedPreferences.setMockInitialValues({'household_id': hid});
    prefs = await SharedPreferences.getInstance();
    await house().set({'invite_code': 'ABCDEF', 'created_at': Timestamp(0, 0)});
    await member('ana', 'Ana', 1);
    await member('bo', 'Bo', 2);
    await member('cy', 'Cy', 3, left: true);
  });

  Future<void> pumpProfile(WidgetTester tester,
      {double width = 360, RewardRepository? rewardRepo}) async {
    tester.view.physicalSize = Size(width * 3, 7200); // tall: no scrolling
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(ProviderScope(
      overrides: [
        sharedPrefsProvider.overrideWithValue(prefs),
        firestoreProvider.overrideWithValue(db),
        currentMemberIdProvider.overrideWithValue('ana'),
        clockProvider.overrideWithValue(() => DateTime(2026, 12, 16, 12)),
        if (rewardRepo != null) rewardRepoProvider.overrideWithValue(rewardRepo),
      ],
      child: const MaterialApp(home: ProfilePage()),
    ));
    await tester.pumpAndSettle();
  }

  Finder redeemButton() => find.widgetWithText(ElevatedButton, 'Redeem');

  testWidgets('balance shows 11, and -3 after an undo', (tester) async {
    await entry('item_a', 'ana', 14);
    await entry('e1', 'ana', 1, source: PointSource.extra);
    await redemption('r1', 'ana', 'bo', 4);
    await entry('item_b', 'bo', 50); // Bo's points aren't mine
    await pumpProfile(tester);

    expect(find.text('11'), findsOneWidget);
    expect(find.text('points'), findsOneWidget);

    await col('points').doc('item_a').delete(); // reopened
    await tester.pumpAndSettle();
    expect(find.text('−3'), findsOneWidget);
  });

  testWidgets('a balance of 1 reads "point"', (tester) async {
    await entry('item_a', 'ana', 1);
    await pumpProfile(tester);
    expect(find.text('point'), findsOneWidget);
  });

  testWidgets('Redeem is disabled when the balance is short', (tester) async {
    await entry('item_a', 'ana', 11);
    await reward('rw', 'Massage', 20);
    await pumpProfile(tester);

    expect(find.text('20 pts'), findsOneWidget);
    expect(tester.widget<ElevatedButton>(redeemButton()).onPressed, isNull);
  });

  testWidgets('Redeem for the only other active member', (tester) async {
    await entry('item_a', 'ana', 11);
    await reward('rw', 'Massage', 1);
    await pumpProfile(tester);

    expect(find.text('1 pt'), findsOneWidget);
    await tester.tap(redeemButton());
    await tester.pumpAndSettle();

    final docs = (await col('redemptions').get()).docs;
    expect(docs, hasLength(1));
    final d = docs.single.data();
    expect(d['by'], 'ana');
    expect(d['for'], 'bo', reason: 'Cy left');
    expect(d['cost'], 1);
    expect(d['title'], 'Massage');
    expect(d['status'], 'requested');
    expect(find.text('Your redemptions'), findsOneWidget);
    expect(find.text('Requested'), findsOneWidget);
  });

  testWidgets('with 2+ others, Redeem asks who it is for', (tester) async {
    await member('dee', 'Dee', 5);
    await entry('item_a', 'ana', 11);
    await reward('rw', 'Massage', 3);
    await pumpProfile(tester);

    await tester.tap(redeemButton());
    await tester.pumpAndSettle();
    expect(find.text('Who is it for?'), findsOneWidget);
    expect(find.widgetWithText(ListTile, 'Cy'), findsNothing);
    await tester.tap(find.widgetWithText(ListTile, 'Dee'));
    await tester.pumpAndSettle();

    final d = (await col('redemptions').get()).docs.single.data();
    expect(d['for'], 'dee');
  });

  testWidgets('with nobody else, Redeem is disabled with a hint',
      (tester) async {
    await member('bo', 'Bo', 2, left: true);
    await entry('item_a', 'ana', 11);
    await reward('rw', 'Massage', 1);
    await pumpProfile(tester);

    expect(find.text('Nobody else to redeem for yet'), findsOneWidget);
    expect(tester.widget<ElevatedButton>(redeemButton()).onPressed, isNull);
  });

  testWidgets('a denied redeem says the reward changed', (tester) async {
    await entry('item_a', 'ana', 11);
    await reward('rw', 'Massage', 1);
    await pumpProfile(tester, rewardRepo: _DenyingRewardRepo(db));

    await tester.tap(redeemButton());
    await tester.pumpAndSettle();
    expect(find.text('This reward just changed, try again'), findsOneWidget);
  });

  testWidgets('the target sees Accept, then Mark done', (tester) async {
    await redemption('r1', 'bo', 'ana', 5);
    await pumpProfile(tester);

    expect(find.text('For you'), findsOneWidget);
    await tester.tap(find.text('Accept'));
    await tester.pumpAndSettle();
    expect((await col('redemptions').doc('r1').get()).data()!['status'],
        'accepted');

    await tester.tap(find.text('Mark done'));
    await tester.pumpAndSettle();
    expect((await col('redemptions').doc('r1').get()).data()!['status'],
        'done');
    expect(find.text('For you'), findsNothing, reason: 'nothing open');
  });

  testWidgets('Cancel only while requested, or when the target left',
      (tester) async {
    await redemption('r1', 'ana', 'bo', 2, title: 'Film', minute: 3);
    await redemption('r2', 'ana', 'bo', 2,
        title: 'Dinner', status: RedemptionStatus.accepted, minute: 2);
    await redemption('r3', 'ana', 'cy', 2,
        title: 'Walk', status: RedemptionStatus.done, minute: 1);
    await pumpProfile(tester);

    expect(find.text('Requested'), findsOneWidget);
    expect(find.text('Accepted'), findsOneWidget);
    expect(find.text('Done'), findsOneWidget);
    expect(find.text('Cancel'), findsNWidgets(2), reason: 'Film and Walk');

    await tester.tap(find.text('Cancel').first); // Film, newest
    await tester.pumpAndSettle();
    expect((await col('redemptions').doc('r1').get()).exists, isFalse);
    expect(find.text('Film'), findsNothing);
  });

  testWidgets('history deletes only my own extras, after a confirm',
      (tester) async {
    await entry('e1', 'ana', 2, source: PointSource.extra, chore: 'Laundry');
    await entry('item_a', 'ana', 3, chore: 'Dishes', day: 15);
    await entry('e2', 'bo', 4, source: PointSource.extra, chore: 'Trash');
    await pumpProfile(tester);

    expect(find.text('Points history'), findsOneWidget);
    expect(find.text('Laundry'), findsOneWidget);
    expect(find.text('+3'), findsOneWidget);
    expect(find.text('Dec 15'), findsOneWidget);
    expect(find.text('Trash'), findsOneWidget);
    expect(find.byTooltip('Delete entry'), findsOneWidget);

    await tester.tap(find.byTooltip('Delete entry'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Delete'));
    await tester.pumpAndSettle();
    expect((await col('points').doc('e1').get()).exists, isFalse);
    expect((await col('points').doc('item_a').get()).exists, isTrue);
  });

  testWidgets('add, then delete a reward', (tester) async {
    await pumpProfile(tester);

    await tester.tap(find.text('Add reward'));
    await tester.pumpAndSettle();
    await tester.enterText(find.widgetWithText(TextField, 'Title'), 'Massage');
    await tester.enterText(find.widgetWithText(TextField, 'Cost'), '12');
    await tester.pump();
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();
    final docs = (await col('rewards').get()).docs;
    expect(docs.single.data(), {'title': 'Massage', 'cost': 12});
    expect(find.text('12 pts'), findsOneWidget);

    await tester.tap(find.byTooltip('Reward actions'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Delete'));
    await tester.pumpAndSettle();
    expect(find.text('Delete reward?'), findsOneWidget);
    await tester.tap(find.widgetWithText(TextButton, 'Delete'));
    await tester.pumpAndSettle();
    expect((await col('rewards').get()).docs, isEmpty);
  });

  testWidgets("a 40-char reward title doesn't overflow at 320px",
      (tester) async {
    await entry('item_a', 'ana', 11);
    await reward('rw', 'A' * 40, 10000);
    await redemption('r1', 'ana', 'bo', 1, title: 'B' * 40);
    await redemption('r2', 'bo', 'ana', 1, title: 'C' * 40);
    await pumpProfile(tester, width: 320);
    expect(tester.takeException(), isNull);
  });
}
