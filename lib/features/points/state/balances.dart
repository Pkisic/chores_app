import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:chores/models/models.dart';
import 'package:chores/providers/providers.dart';

/// Points per member: earned minus the cost of every redemption they made
/// (requested, accepted and done all count). Members with nothing are absent.
Map<String, int> pointBalances(
  List<PointEntry> entries,
  List<Redemption> redemptions,
) {
  final balances = <String, int>{};
  for (final e in entries) {
    balances[e.personId] = (balances[e.personId] ?? 0) + e.points;
  }
  for (final r in redemptions) {
    balances[r.by] = (balances[r.by] ?? 0) - r.cost;
  }
  return balances;
}

final balancesProvider = Provider<AsyncValue<Map<String, int>>>((ref) {
  final entries = ref.watch(pointEntriesProvider);
  final redemptions = ref.watch(redemptionsProvider);
  for (final value in <AsyncValue<Object?>>[entries, redemptions]) {
    if (value.hasError) {
      return AsyncError(value.error!, value.stackTrace ?? StackTrace.empty);
    }
  }
  if (!entries.hasValue || !redemptions.hasValue) return const AsyncLoading();
  return AsyncData(
    pointBalances(entries.requireValue, redemptions.requireValue),
  );
});
