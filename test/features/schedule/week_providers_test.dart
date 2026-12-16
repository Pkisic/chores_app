import 'package:fake_async/fake_async.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:chores/providers/providers.dart';
import 'package:chores/features/schedule/state/week_providers.dart';

void main() {
  // Clock tied to fakeAsync's elapsed time.
  ProviderContainer containerAt(FakeAsync async, DateTime start) {
    final c = ProviderContainer(overrides: [
      clockProvider.overrideWithValue(() => start.add(async.elapsed)),
    ]);
    addTearDown(c.dispose);
    return c;
  }

  test('todayProvider rolls over at midnight', () {
    fakeAsync((async) {
      final c = containerAt(async, DateTime(2026, 10, 19, 23, 50));
      final sub = c.listen(todayProvider, (_, _) {});
      expect(sub.read(), DateTime(2026, 10, 19));
      async.elapse(const Duration(minutes: 11));
      expect(sub.read(), DateTime(2026, 10, 20));
    });
  });

  test('refresh before midnight keeps the date and reschedules', () {
    fakeAsync((async) {
      // Wall clock falls 2 min behind the timer, so it fires "early".
      var lag = Duration.zero;
      final start = DateTime(2026, 10, 19, 23, 50);
      final c = ProviderContainer(overrides: [
        clockProvider.overrideWithValue(() => start.add(async.elapsed - lag)),
      ]);
      addTearDown(c.dispose);
      final sub = c.listen(todayProvider, (_, _) {});
      lag = const Duration(minutes: 2);
      async.elapse(const Duration(minutes: 10)); // timer fires, clock 23:58
      expect(sub.read(), DateTime(2026, 10, 19));
      lag = Duration.zero;
      async.elapse(const Duration(minutes: 3)); // rescheduled timer fires
      expect(sub.read(), DateTime(2026, 10, 20));
    });
  });

  test('currentWeekIdProvider follows today across Sun to Mon', () {
    fakeAsync((async) {
      final c = containerAt(async, DateTime(2026, 10, 25, 23, 50));
      final sub = c.listen(currentWeekIdProvider, (_, _) {});
      expect(sub.read(), '2026-W43');
      async.elapse(const Duration(minutes: 11));
      expect(sub.read(), '2026-W44');
    });
  });
}
