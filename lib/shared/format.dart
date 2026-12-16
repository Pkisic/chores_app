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
