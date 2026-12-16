import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:chores/models/models.dart';

void main() {
  final joined = Timestamp.fromMillisecondsSinceEpoch(1000);

  test('round-trips colour', () {
    final json = {'display_name': 'Ana', 'joined_at': joined, 'color': '#4ECDC4'};
    final m = Member.fromJson(json, 'ana');
    expect(m.color, '#4ECDC4');
    expect(m.toJson(), json);
  });

  test('legacy doc without colour reads as null and writes no colour key', () {
    final json = {'display_name': 'Ana', 'joined_at': joined};
    final m = Member.fromJson(json, 'ana');
    expect(m.color, isNull);
    expect(m.toJson(), json);
  });

  test('round-trips left_at and reports hasLeft', () {
    final left = Timestamp.fromMillisecondsSinceEpoch(5000);
    final json = {'display_name': 'Ana', 'joined_at': joined, 'left_at': left};
    final m = Member.fromJson(json, 'ana');
    expect(m.leftAt, left);
    expect(m.hasLeft, isTrue);
    expect(m.toJson(), json);
    expect(Member.fromJson({'display_name': 'Ana', 'joined_at': joined}, 'ana')
        .hasLeft, isFalse);
  });
}
