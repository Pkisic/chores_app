import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:chores/models/models.dart';
import 'package:chores/repositories/repositories.dart';

import '../helpers.dart';

void main() {
  late FakeFirebaseFirestore db;
  late RewardRepository repo;
  final at = DateTime(2026, 12, 16, 9);

  setUp(() {
    db = FakeFirebaseFirestore();
    repo = RewardRepository(firestore: db);
  });

  test('add, update and delete a reward', () async {
    await repo.addReward(hid, 'Massage', 20);
    final r = (await repo.streamRewards(hid).first).single;
    expect(r.title, 'Massage');
    expect(r.cost, 20);

    await repo.updateReward(hid, Reward(id: r.id, title: 'Film', cost: 5));
    final u = (await repo.streamRewards(hid).first).single;
    expect((u.title, u.cost), ('Film', 5));

    await repo.deleteReward(hid, r.id);
    expect(await repo.streamRewards(hid).first, isEmpty);
  });

  test('redeem, accept, markDone set the right fields', () async {
    const reward = Reward(id: 'r1', title: 'Massage', cost: 20);
    await repo.redeem(hid, reward: reward, by: 'ana', forId: 'bo', at: at);

    var x = (await repo.streamRedemptions(hid).first).single;
    expect(x.rewardId, 'r1');
    expect(x.title, 'Massage');
    expect(x.cost, 20);
    expect(x.by, 'ana');
    expect(x.forId, 'bo');
    expect(x.status, RedemptionStatus.requested);
    expect(x.createdAt, at);
    expect(x.acceptedAt, isNull);

    final later = at.add(const Duration(hours: 1));
    await repo.accept(hid, x.id, later);
    x = (await repo.streamRedemptions(hid).first).single;
    expect(x.status, RedemptionStatus.accepted);
    expect(x.acceptedAt, later);
    expect(x.doneAt, isNull);

    final done = later.add(const Duration(hours: 1));
    await repo.markDone(hid, x.id, done);
    x = (await repo.streamRedemptions(hid).first).single;
    expect(x.status, RedemptionStatus.done);
    expect(x.acceptedAt, later);
    expect(x.doneAt, done);
  });

  test('cancel deletes the redemption', () async {
    const reward = Reward(id: 'r1', title: 'Massage', cost: 20);
    await repo.redeem(hid, reward: reward, by: 'ana', forId: 'bo', at: at);
    final x = (await repo.streamRedemptions(hid).first).single;
    await repo.cancel(hid, x.id);
    expect(await repo.streamRedemptions(hid).first, isEmpty);
  });
}
