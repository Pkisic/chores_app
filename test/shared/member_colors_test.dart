import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:chores/models/models.dart';
import 'package:chores/shared/constants.dart';
import 'package:chores/shared/member_colors.dart';

Member m(String id, int joined, [String? color]) => Member(
    id: id,
    displayName: id,
    joinedAt: Timestamp.fromMillisecondsSinceEpoch(joined),
    color: color);

void main() {
  const coral = Color(0xFFFF6B6B), teal = Color(0xFF4ECDC4);

  test('options are the 8 member colours in order', () {
    expect(MemberColors.options, [
      '#FF6B6B', '#4ECDC4', '#45B7D1', '#FFEAA7',
      '#DDA0DD', '#FF8C42', '#82E0AA', '#BB8FCE',
    ]);
  });

  test('legacy household: first joiner coral, second teal', () {
    // listed out of join order on purpose
    final colors = memberColors([m('bo', 2), m('ana', 1)]);
    expect(colors, {'ana': coral, 'bo': teal});
  });

  test('explicit colour wins and is skipped by the defaults', () {
    final colors = memberColors([m('ana', 1), m('bo', 2, '#FF6B6B')]);
    expect(colors['bo'], coral);
    expect(colors['ana'], teal);
  });

  test('third member without a colour gets the next free option', () {
    final colors =
        memberColors([m('ana', 1, '#FF6B6B'), m('bo', 2, '#45B7D1'), m('cy', 3)]);
    expect(colors['cy'], teal);
  });
}
