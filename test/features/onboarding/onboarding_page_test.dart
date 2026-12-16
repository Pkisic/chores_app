import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:chores/features/onboarding/views/onboarding_page.dart';

void main() {
  testWidgets('switches between new and join, and validates before submit',
      (tester) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 3; // 360 dp wide
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
        const ProviderScope(child: MaterialApp(home: OnboardingPage())));

    expect(find.text('The Household App'), findsOneWidget);
    expect(
        find.text('Plan the week together, time each chore, and keep the '
            'household budget in one place.'),
        findsOneWidget);
    expect(find.text('Invite code from your partner'), findsNothing);

    await tester.tap(find.text('Create household'));
    await tester.pump();
    expect(find.text('Please enter your display name'), findsOneWidget);

    await tester.tap(find.text('Join with a code'));
    await tester.pump();
    expect(find.text('Invite code from your partner'), findsOneWidget);
    await tester.enterText(find.byType(TextField).first, 'Ana');
    await tester.tap(find.text('Join household'));
    await tester.pump();
    expect(find.text('Please enter the invite code'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
