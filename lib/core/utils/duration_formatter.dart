class DurationFormatter {
  DurationFormatter._();

  /// Formats hours and minutes cleanly for budget displays (e.g. `1h 15m`, `2h 00m`, `45m`).
  static String formatHoursMinutes(int totalSeconds, {bool padMinutes = true}) {
    final safeSeconds = totalSeconds < 0 ? 0 : totalSeconds;
    final totalMinutes = safeSeconds ~/ 60;
    final hours = totalMinutes ~/ 60;
    final minutes = totalMinutes % 60;

    if (hours == 0) {
      if (totalMinutes == 0 && safeSeconds > 0) {
        return '${safeSeconds}s';
      }
      return '${minutes}m';
    }
    final minutePart = padMinutes
        ? minutes.toString().padLeft(2, '0')
        : minutes.toString();
    return '${hours}h ${minutePart}m';
  }

  /// Compact format for sliders & tight rows (e.g. `2h`, `1h 30m`, `45m`).
  static String formatCompactBudget(int totalSeconds) {
    final safeSeconds = totalSeconds < 0 ? 0 : totalSeconds;
    final totalMinutes = safeSeconds ~/ 60;
    final hours = totalMinutes ~/ 60;
    final minutes = totalMinutes % 60;
    if (hours == 0) return '${minutes}m';
    if (minutes == 0) return '${hours}h';
    return '${hours}h ${minutes}m';
  }

  /// Formats live session timer with seconds (e.g. `12m 34s` or `1h 05m 09s`).
  static String formatLiveTimer(int totalSeconds) {
    final safeSeconds = totalSeconds < 0 ? 0 : totalSeconds;
    final hours = safeSeconds ~/ 3600;
    final minutes = (safeSeconds % 3600) ~/ 60;
    final seconds = safeSeconds % 60;

    if (hours > 0) {
      return '${hours}h ${minutes.toString().padLeft(2, '0')}m '
          '${seconds.toString().padLeft(2, '0')}s';
    }
    return '${minutes}m ${seconds.toString().padLeft(2, '0')}s';
  }

  /// Calculates percentage used [0.0 .. unbounded), safely handling zero limits.
  static double usedRatio(int usedSeconds, int limitSeconds) {
    if (limitSeconds <= 0) return usedSeconds > 0 ? 1.0 : 0.0;
    return (usedSeconds / limitSeconds).clamp(0.0, 9.99);
  }

  /// Calculates rounded percentage used as an integer (0..100+ or clamped 0..100).
  static int usedPercent(
    int usedSeconds,
    int limitSeconds, {
    bool clampTo100 = false,
  }) {
    final pct = (usedRatio(usedSeconds, limitSeconds) * 100).round();
    return clampTo100 ? pct.clamp(0, 100) : pct;
  }

  /// Calculates remaining percentage (100 down to 0).
  static int remainingPercent(int usedSeconds, int limitSeconds) {
    final used = usedPercent(usedSeconds, limitSeconds, clampTo100: true);
    return (100 - used).clamp(0, 100);
  }

  /// Remaining seconds floored at 0.
  static int remainingSeconds(int usedSeconds, int limitSeconds) {
    final remaining = limitSeconds - usedSeconds;
    return remaining < 0 ? 0 : remaining;
  }
}
