import 'package:intl/intl.dart';

/// The single duration display format used across the app.
///
/// Durations are stored and passed around in seconds everywhere; this is the
/// only place that turns them into text: `40s`, `5m 07s`, `1h 05m 30s`.
class DurationFormat {
  DurationFormat._();

  static String format(int totalSeconds) {
    final s = totalSeconds < 0 ? 0 : totalSeconds;
    final hours = s ~/ 3600;
    final minutes = (s % 3600) ~/ 60;
    final seconds = s % 60;
    String two(int n) => n.toString().padLeft(2, '0');

    if (hours > 0) return '${hours}h ${two(minutes)}m ${two(seconds)}s';
    if (minutes > 0) return '${minutes}m ${two(seconds)}s';
    return '${seconds}s';
  }

  /// Totals at minute resolution (Schedule): `<1 min`, `34 min`, `2h 10m`.
  static String short(int totalSeconds) {
    final s = totalSeconds < 0 ? 0 : totalSeconds;
    if (s > 0 && s < 60) return '<1 min';
    final minutes = s ~/ 60;
    if (minutes < 60) return '$minutes min';
    return '${minutes ~/ 60}h ${minutes % 60}m';
  }

  /// Running timer (Schedule): `12:41`, or `1:02:41` past an hour.
  static String clock(int totalSeconds) {
    final s = totalSeconds < 0 ? 0 : totalSeconds;
    String two(int n) => n.toString().padLeft(2, '0');
    final mmss = '${two((s % 3600) ~/ 60)}:${two(s % 60)}';
    return s >= 3600 ? '${s ~/ 3600}:$mmss' : '${s ~/ 60}:${two(s % 60)}';
  }
}

/// Money is stored as int cents; this is the only place it becomes text,
/// e.g. `12.345,00 RSD`.
String formatMoney(int cents, String currency) {
  // Some currencies (RSD) default to 0 decimals; cents always show two.
  return NumberFormat.currency(
    locale: 'sr_Latn',
    name: currency,
    decimalDigits: 2,
  ).format(cents / 100);
}

/// Typed amount to cents: `6500`, `6500.5` or `6500,50`. Null when it is not
/// a plain amount (thousand separators are rejected, not misread).
int? parseCents(String input) {
  final m = RegExp(r'^(\d{1,9})(?:[.,](\d{1,2}))?$').firstMatch(input.trim());
  if (m == null) return null;
  return int.parse(m[1]!) * 100 + int.parse((m[2] ?? '0').padRight(2, '0'));
}

/// Points copy: `1 pt` / `N pts`.
String formatPts(int points) => points == 1 ? '1 pt' : '$points pts';

/// `point` / `points` for [points] (by size, so −1 is `point` too).
String pointWord(int points) => points.abs() == 1 ? 'point' : 'points';

/// Points copy in full: `1 point` / `N points`.
String formatPoints(int points) => '$points ${pointWord(points)}';
