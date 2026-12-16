import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:chores/models/models.dart';
import 'package:chores/providers/providers.dart';

void main() {
  final household = Household(
      id: 'h', inviteCode: 'ABCDEF', createdAt: Timestamp.now());
  const signedIn = AsyncValue.data(true);

  test('signed out resets', () {
    expect(
        shouldResetSession(
            signedIn: const AsyncValue.data(false),
            household: AsyncValue.data(household)),
        isTrue);
  });

  test('signed in with household keeps session', () {
    expect(
        shouldResetSession(
            signedIn: signedIn, household: AsyncValue.data(household)),
        isFalse);
  });

  test('loading keeps session', () {
    expect(
        shouldResetSession(
            signedIn: const AsyncValue.loading(),
            household: const AsyncValue.loading()),
        isFalse);
  });

  test('permission-denied resets', () {
    final err = AsyncValue<Household?>.error(
        FirebaseException(plugin: 'cloud_firestore', code: 'permission-denied'),
        StackTrace.empty);
    expect(shouldResetSession(signedIn: signedIn, household: err), isTrue);
  });

  test('other errors keep session', () {
    final err = AsyncValue<Household?>.error(
        FirebaseException(plugin: 'cloud_firestore', code: 'unavailable'),
        StackTrace.empty);
    expect(shouldResetSession(signedIn: signedIn, household: err), isFalse);
  });

  test('deleted household resets', () {
    expect(
        shouldResetSession(
            signedIn: signedIn, household: const AsyncValue.data(null)),
        isTrue);
  });
}
