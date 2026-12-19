import 'package:intl/intl.dart';

/// Date formatting and local calendar-date utilities.
class AppDateUtils {
  AppDateUtils._();

  static final DateFormat _apiDateFormat = DateFormat('yyyy-MM-dd');
  static final DateFormat _displayDateFormat = DateFormat('EEE, dd MMM yyyy');
  static final DateFormat _shortDateFormat = DateFormat('dd MMM yyyy');
  static final DateFormat _timeFormat = DateFormat('hh:mm a');
  static final DateFormat _dateTimeFormat = DateFormat('dd MMM yyyy, hh:mm a');

  /// Returns today's local date stripped of time components.
  static DateTime todayLocal() {
    final now = DateTime.now();
    return DateTime(now.year, now.month, now.day);
  }

  /// Strips time components from a [DateTime].
  static DateTime dateOnly(DateTime dt) => DateTime(dt.year, dt.month, dt.day);

  /// Formats a [DateTime] as `YYYY-MM-DD` for API queries and date keys.
  static String toApiDate(DateTime dt) => _apiDateFormat.format(dt);

  static String toDisplayDate(DateTime dt) => _displayDateFormat.format(dt);

  static String toShortDate(DateTime dt) => _shortDateFormat.format(dt);

  static String toTime(DateTime dt) => _timeFormat.format(dt.toLocal());

  static String toDateTime(DateTime dt) => _dateTimeFormat.format(dt.toLocal());

  static bool isSameDay(DateTime a, DateTime b) =>
      a.year == b.year && a.month == b.month && a.day == b.day;

  /// Returns a human-readable relative age for location freshness.
  static String formatAge(DateTime updatedAt) {
    final diff = DateTime.now().difference(updatedAt);
    if (diff.inSeconds < 10) return 'Just now';
    if (diff.inSeconds < 60) return '${diff.inSeconds}s ago';
    if (diff.inMinutes < 60) return '${diff.inMinutes}m ago';
    return '${diff.inHours}h ago';
  }
}
