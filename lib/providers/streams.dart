import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:chores/models/models.dart';
import 'package:chores/providers/core.dart';
import 'package:chores/shared/member_colors.dart';

// ═══════════════════════════════════════════════════════════════
//  Firestore live-stream providers (household-wide)
// ═══════════════════════════════════════════════════════════════

/// Members of the current household.
final membersProvider = StreamProvider<List<Member>>((ref) {
  final hid = ref.watch(householdIdProvider);
  if (hid == null) return const Stream.empty();
  return ref.watch(householdRepoProvider).streamMembers(hid);
});

/// Members who haven't left: for pickers and fairness. Name lookups keep
/// using [membersProvider] so history still shows people who left.
final activeMembersProvider = Provider<AsyncValue<List<Member>>>((ref) {
  return ref
      .watch(membersProvider)
      .whenData((ms) => ms.where((m) => !m.hasLeft).toList());
});

/// Colour per member id (explicit or the join-order default).
final memberColorsProvider = Provider<Map<String, Color>>((ref) {
  return memberColors(ref.watch(membersProvider).value ?? const []);
});

/// All chore definitions.
final choresProvider = StreamProvider<List<Chore>>((ref) {
  final hid = ref.watch(householdIdProvider);
  if (hid == null) return const Stream.empty();
  return ref.watch(choreRepoProvider).streamChores(hid);
});

/// All schedule entries (recurring and one-off).
final schedulesProvider = StreamProvider<List<ChoreSchedule>>((ref) {
  final hid = ref.watch(householdIdProvider);
  if (hid == null) return const Stream.empty();
  return ref.watch(scheduleRepoProvider).streamSchedules(hid);
});

/// Completed time logs only (for history view, newest first).
final completedLogsProvider = StreamProvider<List<TimeLog>>((ref) {
  final hid = ref.watch(householdIdProvider);
  if (hid == null) return const Stream.empty();
  return ref.watch(timeLogRepoProvider).streamCompletedLogs(hid);
});

/// Household stream.
final householdProvider = StreamProvider<Household?>((ref) {
  final hid = ref.watch(householdIdProvider);
  if (hid == null) return const Stream.empty();
  return ref.watch(householdRepoProvider).streamHousehold(hid);
});

/// The whole points log, newest first (balances are summed from it).
final pointEntriesProvider = StreamProvider<List<PointEntry>>((ref) {
  final hid = ref.watch(householdIdProvider);
  if (hid == null) return const Stream.empty();
  return ref.watch(pointsRepoProvider).streamEntries(hid);
});

final rewardsProvider = StreamProvider<List<Reward>>((ref) {
  final hid = ref.watch(householdIdProvider);
  if (hid == null) return const Stream.empty();
  return ref.watch(rewardRepoProvider).streamRewards(hid);
});

/// Every redemption, newest first.
final redemptionsProvider = StreamProvider<List<Redemption>>((ref) {
  final hid = ref.watch(householdIdProvider);
  if (hid == null) return const Stream.empty();
  return ref.watch(rewardRepoProvider).streamRedemptions(hid);
});
