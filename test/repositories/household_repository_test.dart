import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:chores/models/models.dart';
import 'package:chores/repositories/repositories.dart';

void main() {
  late FakeFirebaseFirestore db;
  late HouseholdRepository repo;
  final ana = Member(id: 'ana', displayName: 'Ana', joinedAt: Timestamp.now());

  setUp(() {
    db = FakeFirebaseFirestore();
    repo = HouseholdRepository(firestore: db);
  });

  test('createHousehold writes household, invite and creator member', () async {
    final h = await repo.createHousehold(creator: ana);

    final hh = await db.collection('households').doc(h.id).get();
    expect(hh.data()!['created_by'], 'ana');
    expect(hh.data()!['invite_code'], h.inviteCode);
    final invite = await db.collection('invites').doc(h.inviteCode).get();
    expect(invite.data()!['household_id'], h.id);
    final member = await db
        .collection('households')
        .doc(h.id)
        .collection('members')
        .doc('ana')
        .get();
    expect(member.exists, isTrue);
  });

  test('joinByInviteCode returns id and writes member with invite_code',
      () async {
    final h = await repo.createHousehold(creator: ana);
    final bob = Member(id: 'bob', displayName: 'Bob', joinedAt: Timestamp.now());

    final id = await repo.joinByInviteCode(' ${h.inviteCode.toLowerCase()} ', bob);

    expect(id, h.id);
    final m = await db
        .collection('households')
        .doc(h.id)
        .collection('members')
        .doc('bob')
        .get();
    expect(m.data()!['invite_code'], h.inviteCode);
    expect(m.data()!['display_name'], 'Bob');
  });

  test('joinByInviteCode returns null for unknown code', () async {
    expect(await repo.joinByInviteCode('NOPE22', ana), isNull);
  });
}
