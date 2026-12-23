import '../../data/models/attendance_record.dart';

enum AttendanceLevel { noData, safe, warning, critical }

/// Attendance numbers for one course (or for all courses together).
///
/// Rules:
///  * eligible classes = attended + missed (cancelled classes are excluded)
///  * percentage = attended / eligible x 100
///  * safe misses = floor(A / T - N), never negative, where T is the minimum
///    attendance. It is computed with whole numbers so it is exact.
class AttendanceSummary {
  const AttendanceSummary({
    this.attended = 0,
    this.missed = 0,
    this.cancelled = 0,
    this.thresholdPercent = 75,
  });

  factory AttendanceSummary.fromRecords(
    Iterable<AttendanceRecord> records,
    int thresholdPercent,
  ) {
    var attended = 0;
    var missed = 0;
    var cancelled = 0;
    for (final r in records) {
      switch (r.status) {
        case AttendanceStatus.attended:
          attended++;
        case AttendanceStatus.missed:
          missed++;
        case AttendanceStatus.cancelled:
          cancelled++;
      }
    }
    return AttendanceSummary(
      attended: attended,
      missed: missed,
      cancelled: cancelled,
      thresholdPercent: thresholdPercent,
    );
  }

  final int attended;
  final int missed;
  final int cancelled;

  /// Required attendance as a whole percent, e.g. 75.
  final int thresholdPercent;

  AttendanceSummary operator +(AttendanceSummary other) => AttendanceSummary(
    attended: attended + other.attended,
    missed: missed + other.missed,
    cancelled: cancelled + other.cancelled,
    thresholdPercent: thresholdPercent,
  );

  int get eligible => attended + missed;
  int get totalRecorded => attended + missed + cancelled;
  bool get hasData => eligible > 0;

  bool get _validThreshold => thresholdPercent >= 1 && thresholdPercent <= 100;

  /// Null when there are no eligible classes yet.
  double? get percentage => hasData ? attended * 100 / eligible : null;

  bool get isBelowThreshold =>
      _validThreshold && attended * 100 < eligible * thresholdPercent;

  /// How many more classes can be missed while staying at or above the
  /// minimum. Null if the threshold is not valid. Never negative.
  int? get safeMisses {
    if (!_validThreshold) return null;
    final numerator = attended * 100 - eligible * thresholdPercent;
    if (numerator < 0) return 0;
    return numerator ~/ thresholdPercent;
  }

  /// Consecutive classes to attend to get back to the minimum.
  /// 0 if already there, null if it is impossible or unknown.
  int? get classesToRecover {
    if (!hasData || !_validThreshold) return null;
    if (!isBelowThreshold) return 0;
    if (thresholdPercent == 100) return null;
    final numerator = thresholdPercent * eligible - 100 * attended;
    final denominator = 100 - thresholdPercent;
    return (numerator + denominator - 1) ~/ denominator;
  }

  AttendanceLevel get level {
    if (!hasData) return AttendanceLevel.noData;
    if (!_validThreshold) return AttendanceLevel.safe;
    if (isBelowThreshold) return AttendanceLevel.critical;
    final s = safeMisses ?? 0;
    return s <= 1 ? AttendanceLevel.warning : AttendanceLevel.safe;
  }

  /// A short sentence the student can act on.
  String get message {
    if (!hasData) return 'No classes recorded yet.';
    if (!_validThreshold) return 'No minimum attendance is set.';

    switch (level) {
      case AttendanceLevel.critical:
        final n = classesToRecover;
        if (n == null) {
          return 'Below the $thresholdPercent% minimum. It can no longer be recovered.';
        }
        return 'Attend the next $n ${n == 1 ? 'class' : 'classes'} to get back to $thresholdPercent%.';
      case AttendanceLevel.warning:
        final s = safeMisses ?? 0;
        return s == 0
            ? 'At the minimum. Attend your next class.'
            : 'You can safely miss 1 more class.';
      case AttendanceLevel.safe:
        final s = safeMisses ?? 0;
        return 'You can safely miss $s more classes.';
      case AttendanceLevel.noData:
        return 'No classes recorded yet.';
    }
  }
}
