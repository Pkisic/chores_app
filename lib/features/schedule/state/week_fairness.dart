import 'package:chores/models/models.dart';
import 'package:chores/features/schedule/state/week_board.dart';

/// One member's logged time in a week.
class MemberShare {
  final Member member;
  final int seconds;

  const MemberShare(this.member, this.seconds);
}

/// Closed-log seconds per member for [board]'s week, in [members] order.
/// Active members always appear; members who left only if they logged time.
List<MemberShare> weekFairness(WeekBoard board, List<Member> members) {
  final seconds = <String, int>{};
  for (final items in board.days.values) {
    for (final item in items) {
      item.secondsByPerson.forEach(
        (id, s) => seconds[id] = (seconds[id] ?? 0) + s,
      );
    }
  }
  return [
    for (final m in members)
      if (!m.hasLeft || (seconds[m.id] ?? 0) > 0)
        MemberShare(m, seconds[m.id] ?? 0),
  ];
}
