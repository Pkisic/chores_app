import 'package:flutter_test/flutter_test.dart';
import 'package:chores/features/schedule/views/widgets/week_navigator.dart';

void main() {
  test('omits the year when the week is in the current week\'s year', () {
    expect(weekLabel('2026-W43', '2026-W43'), 'Week 43 · Oct 19 – 25');
  });

  test('appends the year when 2027-W01 is viewed from 2026-W52', () {
    expect(weekLabel('2027-W01', '2026-W52'), endsWith(', 2027'));
    expect(weekLabel('2027-W01', '2026-W52'), 'Week 1 · Jan 4 – 10, 2027');
  });

  test('2026-W53 (Dec 28 – Jan 3) is labelled with the year of its Sunday', () {
    // Sunday of 2026-W53 is 2027-01-03, so it falls in 2027.
    expect(weekLabel('2026-W53', '2026-W52'), endsWith(', 2027'));
    expect(weekLabel('2026-W53', '2026-W52'),
        'Week 53 · Dec 28 – Jan 3, 2027');
  });
}
