import 'package:campusmate/core/utils/attendance_calculator.dart';
import 'package:campusmate/core/utils/official_attendance.dart';
import 'package:campusmate/data/models/attendance_record.dart';
import 'package:campusmate/data/repositories/course_records_repository.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  MyAttendance day(int d, OfficialAttendance s) =>
      MyAttendance(date: DateTime(2026, 11, d), status: s);

  test('present and late count as attended, absent as missed', () {
    final records = officialAttendanceRecords('c1', [
      day(2, OfficialAttendance.present),
      day(3, OfficialAttendance.late),
      day(4, OfficialAttendance.absent),
    ]);
    expect(records.map((r) => r.status), [
      AttendanceStatus.attended,
      AttendanceStatus.attended,
      AttendanceStatus.missed,
    ]);
    expect(records.every((r) => r.courseId == 'c1'), isTrue);
  });

  test('the records give the right attendance figure', () {
    final records = officialAttendanceRecords('c1', [
      day(2, OfficialAttendance.present),
      day(3, OfficialAttendance.present),
      day(4, OfficialAttendance.absent),
    ]);
    final summary = AttendanceSummary.fromRecords(records, 75);
    expect(summary.attended, 2);
    expect(summary.eligible, 3);
    expect(summary.percentage, closeTo(66.7, 0.1));
  });

  test('no marked days means no data', () {
    final summary = AttendanceSummary.fromRecords(
      officialAttendanceRecords('c1', const []),
      75,
    );
    expect(summary.hasData, isFalse);
  });
}
