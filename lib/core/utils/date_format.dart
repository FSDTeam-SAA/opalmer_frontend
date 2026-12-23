import 'package:intl/intl.dart';

/// Shared, US-style date formatting for everything the user sees.
///
/// Every function accepts a [DateTime], an ISO-8601 string (or anything whose
/// `toString()` parses as one) or `null`. Values are converted to local time.
/// When the value is missing or cannot be parsed, [fallback] is returned.
///
/// Only use these for display. Dates sent to the API should keep using
/// `toIso8601String()`.

const String kMissingDate = '—';

/// Parses [value] into a local [DateTime], or returns `null`.
DateTime? parseDate(dynamic value) {
  if (value == null) return null;
  if (value is DateTime) return value.toLocal();
  final raw = value.toString().trim();
  if (raw.isEmpty) return null;
  return DateTime.tryParse(raw)?.toLocal();
}

String _format(dynamic value, String pattern, String fallback) {
  final date = parseDate(value);
  if (date == null) return fallback;
  return DateFormat(pattern, 'en_US').format(date);
}

/// `12/03/2026`
String formatDate(dynamic value, {String fallback = kMissingDate}) =>
    _format(value, 'MM/dd/yyyy', fallback);

/// `12/03/2026 3:45 PM`
String formatDateTime(dynamic value, {String fallback = kMissingDate}) =>
    _format(value, 'MM/dd/yyyy h:mm a', fallback);

/// `Dec 3`
String formatShortDate(dynamic value, {String fallback = kMissingDate}) =>
    _format(value, 'MMM d', fallback);

/// `Dec 3, 3:45 PM`
String formatShortDateTime(dynamic value, {String fallback = kMissingDate}) =>
    _format(value, 'MMM d, h:mm a', fallback);

/// `12/3` — compact month/day for chart axes and dense headers.
String formatMonthDay(dynamic value, {String fallback = kMissingDate}) =>
    _format(value, 'M/d', fallback);

/// `10:53 AM CST` — clock time in the device's time zone, with its
/// abbreviation, so people can see exactly when something was sent.
String formatTimeWithZone(dynamic value, {String fallback = kMissingDate}) {
  final date = parseDate(value);
  if (date == null) return fallback;
  final zone = date.timeZoneName.trim();
  final time = DateFormat('h:mm a', 'en_US').format(date);
  return zone.isEmpty ? time : '$time $zone';
}
