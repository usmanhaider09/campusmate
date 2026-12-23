import 'package:cloud_firestore/cloud_firestore.dart';

enum AttendanceStatus {
  attended,
  missed,
  cancelled;

  String get value => name;

  String get label => switch (this) {
    AttendanceStatus.attended => 'Attended',
    AttendanceStatus.missed => 'Missed',
    AttendanceStatus.cancelled => 'Cancelled',
  };

  static AttendanceStatus fromValue(String? value) =>
      AttendanceStatus.values.firstWhere(
        (s) => s.name == value,
        orElse: () => AttendanceStatus.attended,
      );
}

/// "2026-10-19"
String dateKeyOf(DateTime d) =>
    '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

DateTime? _parseDateKey(String? key) {
  if (key == null) return null;
  final parts = key.split('-');
  if (parts.length != 3) return null;
  final y = int.tryParse(parts[0]);
  final m = int.tryParse(parts[1]);
  final d = int.tryParse(parts[2]);
  if (y == null || m == null || d == null) return null;
  return DateTime(y, m, d);
}

/// One class session of one course on one date.
/// The document id is built from course + date, so a second record for the
/// same course and date can never exist.
class AttendanceRecord {
  const AttendanceRecord({
    required this.id,
    required this.courseId,
    required this.date,
    required this.status,
    this.note = '',
    this.createdAt,
  });

  final String id;
  final String courseId;

  /// Calendar date only (local midnight).
  final DateTime date;
  final AttendanceStatus status;
  final String note;
  final DateTime? createdAt;

  static String makeId(String courseId, DateTime date) =>
      '${courseId}_${dateKeyOf(date)}';

  factory AttendanceRecord.fromMap(String id, Map<String, dynamic> data) {
    final stamp = data['date'];
    final date =
        _parseDateKey(data['dateKey'] as String?) ??
        (stamp is Timestamp
            ? DateTime(
                stamp.toDate().year,
                stamp.toDate().month,
                stamp.toDate().day,
              )
            : DateTime.now());
    final created = data['createdAt'];
    return AttendanceRecord(
      id: id,
      courseId: (data['courseId'] as String?) ?? '',
      date: date,
      status: AttendanceStatus.fromValue(data['status'] as String?),
      note: (data['note'] as String?) ?? '',
      createdAt: created is Timestamp ? created.toDate() : null,
    );
  }

  Map<String, dynamic> toMap() => {
    'courseId': courseId,
    'date': Timestamp.fromDate(date),
    'dateKey': dateKeyOf(date),
    'status': status.value,
    'note': note,
  };
}
