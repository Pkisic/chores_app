import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:chores/features/budget/views/budget_page.dart';
import 'package:chores/providers/providers.dart';
import 'package:chores/shared/format.dart';

import '../../helpers.dart';

void main() {
  late FakeFirebaseFirestore db;
  late SharedPreferences prefs;

  setUp(() async {
    db = FakeFirebaseFirestore();
    SharedPreferences.setMockInitialValues({'household_id': hid});
    prefs = await SharedPreferences.getInstance();
    final house = db.collection('households').doc(hid);
    await house.set({
      'invite_code': 'ABCDEF',
      'created_at': Timestamp.now(),
      'budget_monthly_cents': 18000000,
      'currency': 'RSD',
      'budget_start_month': '2026-11',
    });
    for (final m in ['ana', 'bo']) {
      await house
          .collection('members')
          .doc(m)
          .set({'display_name': m, 'joined_at': Timestamp.now()});
    }
    await house.collection('expense_templates').doc('t1').set({
      'title': 'Internet',
      'estimate_cents': 320000,
      'due_day': 20,
      'start_month': '2026-11',
      'end_month': null,
    });
    await house.collection('expenses').doc('rent').set({
      'month_id': '2026-12',
      'title': 'Rent',
      'amount_cents': 9500000,
      'status': 'paid',
      'due_date': Timestamp.fromDate(DateTime(2026, 12, 1)),
      'paid_date': Timestamp.fromDate(DateTime(2026, 12, 1)),
      'note': null,
      'template_id': null,
    });
  });

  Future<void> pumpPage(WidgetTester tester) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 3; // 360 dp wide, a small phone
    addTearDown(tester.view.reset);
    await tester.pumpWidget(ProviderScope(
      overrides: [
        sharedPrefsProvider.overrideWithValue(prefs),
        firestoreProvider.overrideWithValue(db),
        clockProvider.overrideWithValue(() => DateTime(2026, 12, 16, 10)),
      ],
      child: const MaterialApp(home: BudgetPage()),
    ));
    await tester.pumpAndSettle();
  }

  testWidgets('shows the month summary and the overdue bill', (tester) async {
    await pumpPage(tester);

    expect(find.text('December 2026'), findsOneWidget);
    expect(find.text('Left to spend this month'), findsOneWidget);
    // Nov: nothing paid -> +180.000 carry-over. Dec: 95.000 paid.
    expect(find.text(formatMoney(26500000, 'RSD')), findsOneWidget);
    expect(find.text('+${formatMoney(18000000, 'RSD')}'), findsOneWidget);
    expect(
      find.textContaining(
          '${formatMoney(4910000, 'RSD')} · paid ${formatMoney(4750000, 'RSD')}'),
      findsOneWidget,
    );
    expect(find.text('Overdue'), findsOneWidget);
    expect(find.textContaining('For November 2026'), findsOneWidget);
    expect(find.text('~${formatMoney(320000, 'RSD')}'), findsWidgets);
  });

  testWidgets('without a budget, expenses come first', (tester) async {
    await db.collection('households').doc(hid).update({
      'budget_monthly_cents': null,
      'budget_start_month': null,
    });
    await pumpPage(tester);

    // The bills and the add button are there before any budget is set.
    expect(find.byTooltip('Add expense'), findsOneWidget);
    expect(find.text('Rent'), findsOneWidget);
    // Paid is the headline: Rent 95.000, paid; Internet 3.200 not yet.
    expect(find.text('Paid this month'), findsOneWidget);
    expect(find.text(formatMoney(9500000, 'RSD')), findsWidgets);
    expect(find.text('Left to spend this month'), findsNothing);
    expect(
      find.textContaining(
          '${formatMoney(4910000, 'RSD')} · paid ${formatMoney(4750000, 'RSD')}'),
      findsOneWidget,
    );

    await tester.tap(find.text('Set monthly budget'));
    await tester.pumpAndSettle();
    expect(find.text('Monthly budget'), findsWidgets);
  });

  testWidgets('Pay on an overdue bill marks it paid', (tester) async {
    await pumpPage(tester);

    await tester.tap(find.text('Pay'));
    await tester.pumpAndSettle();
    expect(find.widgetWithText(TextField, '3200.00'), findsOneWidget);
    expect(find.text('Paid on Dec 16, 2026'), findsOneWidget);
    await tester.tap(find.widgetWithText(FilledButton, 'Mark paid'));
    await tester.pumpAndSettle();

    final doc = await db
        .collection('households')
        .doc(hid)
        .collection('expenses')
        .doc('2026-11_t1')
        .get();
    expect(doc.data()?['status'], 'paid');
    expect(doc.data()?['amount_cents'], 320000);
    expect((doc.data()?['paid_date'] as Timestamp).toDate().day, 16);
    expect(find.text('Overdue'), findsNothing);
  });

  testWidgets('a paid bill shows its projected amount and the difference',
      (tester) async {
    await db.doc('households/$hid/expenses/rent').update({
      'estimate_cents': 10000000,
    });
    await pumpPage(tester);

    await tester.scrollUntilVisible(find.text('Rent'), 200);
    expect(
      find.text('Projected ${formatMoney(10000000, 'RSD')} · '
          '−${formatMoney(500000, 'RSD')}'),
      findsOneWidget,
    );
    expect(
      find.text('Paid bills: ${formatMoney(500000, 'RSD')} under projected'),
      findsOneWidget,
    );
  });

  testWidgets('editing a monthly bill for this and future months',
      (tester) async {
    await pumpPage(tester);

    final december = find.text('Due Dec 20, monthly');
    await tester.scrollUntilVisible(december, 200);
    await tester.drag(find.byType(ListView), const Offset(0, -200));
    await tester.pumpAndSettle(); // clear of the + button
    await tester.tap(december);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Edit'));
    await tester.pumpAndSettle();
    await tester.enterText(find.widgetWithText(TextField, '3200.00'), '3500');
    await tester.tap(find.text('Save Changes'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('This and future months'));
    await tester.pumpAndSettle();

    final house = db.collection('households').doc(hid);
    final tpl = await house.collection('expense_templates').doc('t1').get();
    expect(tpl.data()?['estimate_cents'], 350000);
    final dec = await house.collection('expenses').doc('2026-12_t1').get();
    expect(dec.data()?['amount_cents'], 350000);
  });

  testWidgets('a one-off can be made monthly when edited', (tester) async {
    await pumpPage(tester);

    await tester.scrollUntilVisible(find.text('Rent'), 200);
    await tester.tap(find.text('Rent'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Edit'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Recurring monthly'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Save Changes'));
    await tester.pumpAndSettle();

    final house = db.collection('households').doc(hid);
    final tpls = await house.collection('expense_templates').get();
    final rent = tpls.docs.singleWhere((d) => d.data()['title'] == 'Rent');
    expect(rent.data()['start_month'], '2026-12');
    expect((await house.collection('expenses').doc('rent').get()).exists,
        isFalse);
    final dec =
        await house.collection('expenses').doc('2026-12_${rent.id}').get();
    expect(dec.data()?['status'], 'paid');
  });
}
