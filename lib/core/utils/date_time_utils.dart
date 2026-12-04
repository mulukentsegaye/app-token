import 'package:intl/intl.dart';

enum WeekStartDay {
  monday,
  sunday;

  String get storageValue => name;

  static WeekStartDay fromStorage(String? value) {
    return value == 'sunday' ? WeekStartDay.sunday : WeekStartDay.monday;
  }
}

class SessionSlice {
  const SessionSlice({
    required this.startedAtUtc,
    required this.endedAtUtc,
    required this.durationSeconds,
    required this.localDate,
    required this.weekKey,
  });

  final DateTime startedAtUtc;
  final DateTime endedAtUtc;
  final int durationSeconds;
  final String localDate;
  final String weekKey;
}

class DateTimeUtils {
  DateTimeUtils._();

  static final DateFormat _dateKeyFormat = DateFormat('yyyy-MM-dd');

  /// Formats a local calendar date as YYYY-MM-DD.
  static String toLocalDateKey(DateTime dateTime) {
    final local = dateTime.toLocal();
    return _dateKeyFormat.format(DateTime(local.year, local.month, local.day));
  }

  /// Parses YYYY-MM-DD into a local midnight DateTime.
  static DateTime parseLocalDateKey(String dateKey) {
    final parts = dateKey.split('-');
    if (parts.length != 3) {
      throw FormatException('Invalid local date key: $dateKey');
    }
    return DateTime(
      int.parse(parts[0]),
      int.parse(parts[1]),
      int.parse(parts[2]),
    );
  }

  /// Computes ISO-8601 week key `YYYY-Www` for the given local date.
  /// Uses UTC calendar dates internally to avoid DST 23-hour day artifacts.
  static String toIsoWeekKey(DateTime dateTime) {
    final local = dateTime.toLocal();
    final utcCal = DateTime.utc(local.year, local.month, local.day);
    final thursday = utcCal.add(
      Duration(days: DateTime.thursday - utcCal.weekday),
    );
    final jan1 = DateTime.utc(thursday.year, 1, 1);
    final dayOfYear = thursday.difference(jan1).inDays + 1;
    final weekNumber = ((dayOfYear - 1) ~/ 7) + 1;
    return '${thursday.year}-W${weekNumber.toString().padLeft(2, '0')}';
  }

  /// Returns the inclusive local start date of the current week for [now]
  /// respecting [weekStartDay] (Monday or Sunday).
  static DateTime startOfWeek(DateTime now, WeekStartDay weekStartDay) {
    final local = now.toLocal();
    final today = DateTime(local.year, local.month, local.day);
    final targetWeekday = weekStartDay == WeekStartDay.sunday
        ? DateTime.sunday
        : DateTime.monday;
    final diff = (today.weekday - targetWeekday + 7) % 7;
    return DateTime(today.year, today.month, today.day - diff);
  }

  /// Returns the inclusive local end date (6 days after start) of the week.
  static DateTime endOfWeek(DateTime now, WeekStartDay weekStartDay) {
    final start = startOfWeek(now, weekStartDay);
    return DateTime(start.year, start.month, start.day + 6);
  }

  /// Returns the last [days] local calendar dates ending on [anchor] (inclusive),
  /// ordered oldest to newest.
  static List<DateTime> lastNDays(DateTime anchor, int days) {
    final local = anchor.toLocal();
    final today = DateTime(local.year, local.month, local.day);
    return List<DateTime>.generate(
      days,
      (index) => DateTime(
        today.year,
        today.month,
        today.day - (days - 1 - index),
      ),
    );
  }

  /// Splits a session interval cleanly across local midnight boundaries so daily
  /// and weekly summaries remain 100% accurate even for overnight usage.
  static List<SessionSlice> splitSessionByLocalMidnight({
    required DateTime startedAt,
    required DateTime endedAt,
  }) {
    final startUtc = startedAt.toUtc();
    final endUtc = endedAt.toUtc();
    if (!endUtc.isAfter(startUtc)) {
      return const [];
    }

    final slices = <SessionSlice>[];
    var cursorLocal = startUtc.toLocal();
    final endLocal = endUtc.toLocal();

    while (cursorLocal.isBefore(endLocal)) {
      final nextMidnightLocal = DateTime(
        cursorLocal.year,
        cursorLocal.month,
        cursorLocal.day + 1,
      );
      final segmentEndLocal = endLocal.isBefore(nextMidnightLocal)
          ? endLocal
          : nextMidnightLocal;

      final segmentStartUtc = cursorLocal.toUtc();
      final segmentEndUtc = segmentEndLocal.toUtc();
      final durationSeconds =
          segmentEndUtc.difference(segmentStartUtc).inSeconds;

      if (durationSeconds > 0) {
        slices.add(
          SessionSlice(
            startedAtUtc: segmentStartUtc,
            endedAtUtc: segmentEndUtc,
            durationSeconds: durationSeconds,
            localDate: toLocalDateKey(cursorLocal),
            weekKey: toIsoWeekKey(cursorLocal),
          ),
        );
      }

      cursorLocal = segmentEndLocal;
    }

    return slices;
  }
}
