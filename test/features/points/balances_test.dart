import 'package:flutter_test/flutter_test.dart';
import 'package:chores/features/points/state/balances.dart';
import 'package:chores/models/models.dart';

PointEntry entry(String person, int points) => PointEntry(
  id: '$person$points',
  personId: person,
  points: points,
  choreId: 'c1',
  choreName: 'Dishes',
  source: PointSource.extra,
  at: DateTime(2026, 12, 16),
);

Redemption redemption(String by, int cost, RedemptionStatus status) =>
    Redemption(
      id: '$by$cost',
      rewardId: 'r1',
      title: 'Massage',
      cost: cost,
      by: by,
      forId: 'other',
      status: status,
      createdAt: DateTime(2026, 12, 16),
    );

void main() {
  test('earned minus every redemption', () {
    final b = pointBalances(
      [entry('ana', 10), entry('ana', 5), entry('bo', 2)],
      [redemption('ana', 4, RedemptionStatus.requested)],
    );
    expect(b['ana'], 11);
    expect(b['bo'], 2);
  });

  test('accepted and done redemptions count too', () {
    final b = pointBalances(
      [entry('ana', 10)],
      [
        redemption('ana', 3, RedemptionStatus.accepted),
        redemption('ana', 2, RedemptionStatus.done),
      ],
    );
    expect(b['ana'], 5);
  });

  test('an undo can leave a negative balance', () {
    // earned 5, redeemed 8, then the item behind 5 points was reopened
    final b = pointBalances(
      [entry('ana', 5)],
      [redemption('ana', 8, RedemptionStatus.done)],
    );
    expect(b['ana'], -3);
  });

  test('a member with no entries is absent', () {
    final b = pointBalances([entry('ana', 5)], const []);
    expect(b.containsKey('bo'), isFalse);
    expect(b['bo'] ?? 0, 0);
  });
}
