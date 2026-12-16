import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:chores/features/budget/state/budget_providers.dart';
import 'package:chores/providers/providers.dart';

void main() {
  test('current month follows the clock on refresh', () {
    var now = DateTime(2026, 12, 31, 23, 59);
    final container = ProviderContainer(overrides: [
      clockProvider.overrideWithValue(() => now),
    ]);
    addTearDown(container.dispose);

    expect(container.read(currentMonthIdProvider), '2026-12');
    container.read(currentMonthIdProvider.notifier).refresh();
    expect(container.read(currentMonthIdProvider), '2026-12');

    now = DateTime(2027, 1, 1, 0, 1);
    container.read(currentMonthIdProvider.notifier).refresh();
    expect(container.read(currentMonthIdProvider), '2027-01');
  });
}
