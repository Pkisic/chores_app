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
    expect(member.data()!['color'], '#FF6B6B');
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
    expect(m.data()!['color'], '#4ECDC4');
  });

  DocumentReference<Map<String, dynamic>> memberDoc(String h, String uid) =>
      db.collection('households').doc(h).collection('members').doc(uid);

  test('join picks the first colour not used by others, legacy included',
      () async {
    // legacy household: nobody has a colour, so ana = coral, bo = teal
    await db.collection('invites').doc('LEGACY').set({'household_id': 'old'});
    await memberDoc('old', 'ana')
        .set({'display_name': 'Ana', 'joined_at': Timestamp(1, 0)});
    await memberDoc('old', 'bo')
        .set({'display_name': 'Bo', 'joined_at': Timestamp(2, 0)});

    await repo.joinByInviteCode('LEGACY',
        Member(id: 'cy', displayName: 'Cy', joinedAt: Timestamp(3, 0)));

    expect((await memberDoc('old', 'cy').get()).data()!['color'], '#45B7D1');
  });

  test('leaveHousehold sets left_at', () async {
    final h = await repo.createHousehold(creator: ana);

    await repo.leaveHousehold(h.id, 'ana', DateTime(2026, 12, 16, 10));

    final d = (await memberDoc(h.id, 'ana').get()).data()!;
    expect((d['left_at'] as Timestamp).toDate(), DateTime(2026, 12, 16, 10));
  });

  test('leaving closes my running timers, not anyone else\'s', () async {
    final h = await repo.createHousehold(creator: ana);
    final logs =
        db.collection('households').doc(h.id).collection('time_logs');
    Map<String, dynamic> log(String person) => {
          'item_id': 'i1',
          'week_id': '2026-W51',
          'schedule_id': 's1',
          'day': 3,
          'chore_id': 'c1',
          'person_id': person,
          'source': 'timer',
          'started_at': Timestamp.fromDate(DateTime(2026, 12, 16, 9, 50)),
          'ended_at': null,
          'duration_seconds': null,
        };
    await logs.doc('mine').set(log('ana'));
    await logs.doc('bobs').set(log('bob'));

    await repo.leaveHousehold(h.id, 'ana', DateTime(2026, 12, 16, 10));

    final mine = (await logs.doc('mine').get()).data()!;
    expect((mine['ended_at'] as Timestamp).toDate(), DateTime(2026, 12, 16, 10));
    expect(mine['duration_seconds'], 600);
    expect((await logs.doc('bobs').get()).data()!['ended_at'], isNull);
  });

  test('rejoining after leaving clears left_at and keeps my colour', () async {
    final h = await repo.createHousehold(creator: ana);
    final bob = Member(id: 'bob', displayName: 'Bob', joinedAt: Timestamp.now());
    await repo.joinByInviteCode(h.inviteCode, bob);
    await memberDoc(h.id, 'bob').update({'color': '#BB8FCE'});
    await repo.leaveHousehold(h.id, 'bob', DateTime(2026, 12, 16));

    await repo.joinByInviteCode(h.inviteCode, bob);

    final d = (await memberDoc(h.id, 'bob').get()).data()!;
    expect(d['color'], '#BB8FCE');
    expect(d.containsKey('left_at'), isFalse);
  });

  test('rejoining gets a new colour if an active member took mine', () async {
    final h = await repo.createHousehold(creator: ana); // coral
    await repo.leaveHousehold(h.id, 'ana', DateTime(2026, 12, 16));
    await repo.joinByInviteCode(h.inviteCode,
        Member(id: 'cy', displayName: 'Cy', joinedAt: Timestamp.now()));

    await repo.joinByInviteCode(h.inviteCode, ana);

    expect((await memberDoc(h.id, 'cy').get()).data()!['color'], '#FF6B6B');
    expect((await memberDoc(h.id, 'ana').get()).data()!['color'], '#4ECDC4');
  });

  test("a member who left doesn't block their colour for joiners", () async {
    final h = await repo.createHousehold(creator: ana); // coral
    await repo.leaveHousehold(h.id, 'ana', DateTime(2026, 12, 16));

    await repo.joinByInviteCode(h.inviteCode,
        Member(id: 'bob', displayName: 'Bob', joinedAt: Timestamp.now()));

    expect((await memberDoc(h.id, 'bob').get()).data()!['color'], '#FF6B6B');
  });

  test('updateProfile writes name and colour', () async {
    final h = await repo.createHousehold(creator: ana);

    await repo.updateProfile(h.id, 'ana',
        displayName: 'Ana B', color: '#82E0AA');

    final d = (await memberDoc(h.id, 'ana').get()).data()!;
    expect(d['display_name'], 'Ana B');
    expect(d['color'], '#82E0AA');
  });

  test('joinByInviteCode returns null for unknown code', () async {
    expect(await repo.joinByInviteCode('NOPE22', ana), isNull);
  });
}
