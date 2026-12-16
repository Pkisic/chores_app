import 'package:flutter_test/flutter_test.dart';
import 'package:chores/shared/format.dart';

void main() {
  test('one format for every duration', () {
    expect(DurationFormat.format(0), '0s');
    expect(DurationFormat.format(40), '40s');
    expect(DurationFormat.format(5 * 60 + 7), '5m 07s');
    expect(DurationFormat.format(45 * 60), '45m 00s');
    expect(DurationFormat.format(3600 + 5 * 60 + 30), '1h 05m 30s');
    expect(DurationFormat.format(-5), '0s');
  });

  test('money is int cents shown with the household currency', () {
    expect(formatMoney(1234500, 'RSD'), '12.345,00 RSD');
    expect(formatMoney(-5050, 'EUR'), '-50,50 EUR');
    expect(formatMoney(0, 'RSD'), '0,00 RSD');
  });

  test('typed amounts parse to cents', () {
    expect(parseCents('6500'), 650000);
    expect(parseCents(' 6500.5 '), 650050);
    expect(parseCents('6500,05'), 650005);
    expect(parseCents('6.500'), isNull);
    expect(parseCents('-5'), isNull);
    expect(parseCents(''), isNull);
  });
}
