import 'package:flutter_test/flutter_test.dart';
import 'package:chores/shared/month.dart';

void main() {
  test('of formats the calendar month', () {
    expect(MonthId.of(DateTime(2026, 12, 16)), '2026-12');
    expect(MonthId.of(DateTime(2027, 1, 1)), '2027-01');
  });

  test('shift crosses year boundaries (Dec → Jan)', () {
    expect(MonthId.shift('2026-12', 1), '2027-01');
    expect(MonthId.shift('2027-01', -1), '2026-12');
    expect(MonthId.shift('2026-11', 14), '2028-01');
    expect(MonthId.shift('2026-11', 0), '2026-11');
  });

  test('startOf is local midnight of the 1st', () {
    expect(MonthId.startOf('2026-12'), DateTime(2026, 12, 1));
  });

  test('dueDate clamps to the last day of the month', () {
    expect(MonthId.dueDate('2026-12', 15), DateTime(2026, 12, 15));
    expect(MonthId.dueDate('2028-02', 31), DateTime(2028, 2, 29)); // leap
    expect(MonthId.dueDate('2027-02', 31), DateTime(2027, 2, 28));
    expect(MonthId.dueDate('2026-11', 31), DateTime(2026, 11, 30));
  });

  test('invalid ids throw', () {
    expect(() => MonthId.startOf('2026-W43'), throwsFormatException);
  });
}
