import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:chores/models/models.dart';

void main() {
  final at = DateTime.fromMillisecondsSinceEpoch(5000);
  final ts = Timestamp.fromDate(at);

  test('chore round-trips points and repeatable', () {
    final json = {
      'name': 'Dishes',
      'color': '#FF6B6B',
      'icon': 'x',
      'duration_estimate': 10,
      'points': 5,
      'repeatable': true,
    };
    final c = Chore.fromJson(json, 'c1');
    expect(c.points, 5);
    expect(c.repeatable, isTrue);
    expect(c.toJson(), json);
  });

  test('legacy chore reads as 0 points, not repeatable', () {
    final c = Chore.fromJson({
      'name': 'Dishes',
      'color': '#FF6B6B',
      'icon': 'x',
      'duration_estimate': 10,
    }, 'c1');
    expect(c.points, 0);
    expect(c.repeatable, isFalse);
  });

  test('item point entry round-trips', () {
    final json = {
      'person_id': 'ana',
      'points': 3,
      'chore_id': 'c1',
      'chore_name': 'Dishes',
      'source': 'item',
      'item_id': 'i1',
      'week_id': '2026-W51',
      'at': ts,
    };
    final e = PointEntry.fromJson(json, 'item_i1');
    expect(e.id, 'item_i1');
    expect(e.source, PointSource.item);
    expect(e.at, at);
    expect(e.toJson(), json);
  });

  test('extra point entry has no item keys', () {
    final json = {
      'person_id': 'ana',
      'points': 3,
      'chore_id': 'c1',
      'chore_name': 'Dishes',
      'source': 'extra',
      'at': ts,
    };
    final e = PointEntry.fromJson(json, 'x');
    expect(e.source, PointSource.extra);
    expect(e.itemId, isNull);
    expect(e.toJson(), json);
  });

  test('reward round-trips', () {
    final json = {'title': 'Massage', 'cost': 20};
    final r = Reward.fromJson(json, 'r1');
    expect(r.id, 'r1');
    expect(r.toJson(), json);
  });

  test('redemption round-trips, open and done', () {
    final open = {
      'reward_id': 'r1',
      'title': 'Massage',
      'cost': 20,
      'by': 'ana',
      'for': 'bo',
      'status': 'requested',
      'created_at': ts,
    };
    final r = Redemption.fromJson(open, 'x');
    expect(r.forId, 'bo');
    expect(r.status, RedemptionStatus.requested);
    expect(r.createdAt, at);
    expect(r.acceptedAt, isNull);
    expect(r.toJson(), open);

    final done = {...open, 'status': 'done', 'accepted_at': ts, 'done_at': ts};
    final d = Redemption.fromJson(done, 'x');
    expect(d.status, RedemptionStatus.done);
    expect(d.doneAt, at);
    expect(d.toJson(), done);
  });
}
