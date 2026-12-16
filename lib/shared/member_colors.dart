import 'package:flutter/material.dart';
import 'package:chores/app/theme.dart';
import 'package:chores/models/models.dart';
import 'package:chores/shared/constants.dart';

/// Hex colour per member id. An explicit `color` wins; members without one
/// get, in join order, the first option nobody else uses (legacy households
/// end up coral, then teal).
Map<String, String> memberColorHexes(List<Member> members) {
  final result = {
    for (final m in members)
      if (m.color != null) m.id: m.color!,
  };
  final rest = members.where((m) => m.color == null).toList()
    ..sort((a, b) => a.joinedAt.compareTo(b.joinedAt));
  for (final m in rest) {
    result[m.id] = firstFreeColor(result.values);
  }
  return result;
}

Map<String, Color> memberColors(List<Member> members) => memberColorHexes(
        members)
    .map((id, hex) => MapEntry(id, ChoreColors.fromHex(hex)));

/// First option not in [taken]; wraps to coral once all 8 are used.
String firstFreeColor(Iterable<String> taken) => MemberColors.options
    .firstWhere((c) => !taken.contains(c), orElse: () => MemberColors.options.first);

/// Text colour on a [fill]: the app's dark text when it keeps 4.5:1 contrast,
/// otherwise white.
Color onMemberColor(Color fill) {
  final ratio = (fill.computeLuminance() + 0.05) /
      (AppColors.background.computeLuminance() + 0.05);
  return ratio >= 4.5 ? AppColors.background : Colors.white;
}
