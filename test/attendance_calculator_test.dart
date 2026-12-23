
import 'package:campusmate/core/utils/attendance_calculator.dart';
import 'package:campusmate/data/models/attendance_record.dart';
import 'package:flutter_test/flutter_test.dart';

AttendanceRecord rec(AttendanceStatus s, int day) => AttendanceRecord(
      id: 'c_$day',
      courseId: 'c',
      date: DateTime(2026, 10, day),
      status: s,
    );

void main() {
  group('percentage', () {
    test('cancelled classes are not counted at all', () {
      const s = AttendanceSummary(attended: 18, missed: 2, cancelled: 5);
      expect(s.eligible, 20);
      expect(s.percentage, 90.0);
    });

    test('zero eligible classes gives no percentage (no divide by zero)', () {
      const s = AttendanceSummary(cancelled: 3);
      expect(s.hasData, isFalse);
      expect(s.percentage, isNull);
      expect(s.level, AttendanceLevel.noData);
      expect(s.message, 'No classes recorded yet.');
    });

    test('built from records, ignoring cancelled', () {
      final s = AttendanceSummary.fromRecords([
        rec(AttendanceStatus.attended, 1),
        rec(AttendanceStatus.attended, 2),
        rec(AttendanceStatus.missed, 3),
        rec(AttendanceStatus.cancelled, 4),
      ], 75);

      expect(s.attended, 2);
      expect(s.missed, 1);
      expect(s.cancelled, 1);
      expect(s.percentage, closeTo(66.67, 0.01));
    });
  });

  group('safe misses = floor(A/T - N)', () {
    test('above the threshold', () {
      const s = AttendanceSummary(attended: 18, missed: 2);
      expect(s.safeMisses, 4);
      expect(s.level, AttendanceLevel.safe);
      expect(s.message, 'You can safely miss 4 more classes.');
    });

    test('exactly at the threshold gives zero', () {
      const s = AttendanceSummary(attended: 15, missed: 5);
      expect(s.safeMisses, 0);
      expect(s.isBelowThreshold, isFalse);
      expect(s.level, AttendanceLevel.warning);
      expect(s.message, 'At the minimum. Attend your next class.');
    });

    test('below the threshold is never negative', () {
      const s = AttendanceSummary(attended: 12, missed: 8);
      expect(s.safeMisses, 0);
      expect(s.level, AttendanceLevel.critical);
    });

    test('one safe miss is "at risk"', () {
      const s = AttendanceSummary(attended: 16, missed: 4);
      expect(s.safeMisses, 1);
      expect(s.level, AttendanceLevel.warning);
      expect(s.message, 'You can safely miss 1 more class.');
    });

    test('matches the worked examples (19 of 21 at 75%)', () {
      const s = AttendanceSummary(attended: 19, missed: 2);
      expect(s.safeMisses, 4);
    });

    test('exact with awkward thresholds (no floating point errors)', () {
      const s = AttendanceSummary(
          attended: 16, missed: 4, thresholdPercent: 80);
      expect(s.safeMisses, 0);

      const t = AttendanceSummary(
          attended: 21, missed: 9, thresholdPercent: 70);
      expect(t.safeMisses, 0);
    });

    test('an invalid threshold gives no number', () {
      const s = AttendanceSummary(
          attended: 10, missed: 0, thresholdPercent: 0);
      expect(s.safeMisses, isNull);
    });
  });

  group('recovery', () {
    test('how many classes to attend to get back to the minimum', () {
      const s = AttendanceSummary(attended: 14, missed: 6);
      expect(s.classesToRecover, 4);
      expect(s.message, 'Attend the next 4 classes to get back to 75%.');

      const after = AttendanceSummary(attended: 18, missed: 6);
      expect(after.isBelowThreshold, isFalse);
    });

    test('zero when already at or above', () {
      const s = AttendanceSummary(attended: 18, missed: 2);
      expect(s.classesToRecover, 0);
    });

    test('impossible at a 100% minimum', () {
      const s = AttendanceSummary(
          attended: 9, missed: 1, thresholdPercent: 100);
      expect(s.classesToRecover, isNull);
    });
  });

  group('records', () {
    test('one id per course and date, so duplicates cannot exist', () {
      expect(
        AttendanceRecord.makeId('c1', DateTime(2026, 10, 19)),
        'c1_2026-10-19',
      );

      expect(dateKeyOf(DateTime(2026, 1, 5)), '2026-01-05');
    });
  });
}
