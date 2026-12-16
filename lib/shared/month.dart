/// Calendar month helpers. Months are identified as `YYYY-MM` (e.g.
/// `2026-12`), which also sorts correctly as a string.
class MonthId {
  MonthId._();

  /// The month id the given date falls in.
  static String of(DateTime date) =>
      '${date.year}-${date.month.toString().padLeft(2, '0')}';

  /// The month id [months] months before (negative) or after (positive).
  static String shift(String monthId, int months) {
    final start = startOf(monthId);
    return of(DateTime(start.year, start.month + months));
  }

  /// Local midnight of the 1st of [monthId].
  static DateTime startOf(String monthId) {
    final parts = monthId.split('-');
    final year = parts.length == 2 ? int.tryParse(parts[0]) : null;
    final month = parts.length == 2 ? int.tryParse(parts[1]) : null;
    if (year == null || month == null || month < 1 || month > 12) {
      throw FormatException('Invalid month id', monthId);
    }
    return DateTime(year, month);
  }

  /// Local midnight of [dueDay] in [monthId], clamped to the month's last day
  /// (a bill due on the 31st falls on 28/29 Feb).
  static DateTime dueDate(String monthId, int dueDay) {
    final start = startOf(monthId);
    final lastDay = DateTime(start.year, start.month + 1, 0).day;
    return DateTime(start.year, start.month, dueDay.clamp(1, lastDay));
  }
}
