import '../../data/models/attendance_record.dart';
import '../../data/repositories/course_records_repository.dart';

/// A student's official attendance (marked by the teacher) in the shape the
/// attendance calculator already understands. Present and late both count
/// as attended; absent counts as missed.
List<AttendanceRecord> officialAttendanceRecords(
  String courseId,
  List<MyAttendance> days,
) {
  return [
    for (final d in days)
      AttendanceRecord(
        id: '${courseId}_${dateKeyOf(d.date)}',
        courseId: courseId,
        date: DateTime(d.date.year, d.date.month, d.date.day),
        status: d.status == OfficialAttendance.absent
            ? AttendanceStatus.missed
            : AttendanceStatus.attended,
      ),
  ];
}
