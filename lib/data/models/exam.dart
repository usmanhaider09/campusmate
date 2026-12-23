import 'package:cloud_firestore/cloud_firestore.dart';

/// One exam in the university's exam schedule, set by the university admin.
class Exam {
  const Exam({
    required this.id,
    required this.universityId,
    required this.courseId,
    required this.courseCode,
    required this.courseName,
    required this.title,
    required this.startsAt,
    this.durationMinutes = 120,
    this.room = '',
    this.note = '',
  });

  final String id;
  final String universityId;
  final String courseId;
  final String courseCode;
  final String courseName;

  /// e.g. "Midterm", "Final", "Quiz".
  final String title;
  final DateTime startsAt;
  final int durationMinutes;
  final String room;
  final String note;

  DateTime get endsAt => startsAt.add(Duration(minutes: durationMinutes));

  factory Exam.fromMap(String id, Map<String, dynamic> data) {
    final ts = data['startsAt'];
    return Exam(
      id: id,
      universityId: (data['universityId'] as String?) ?? '',
      courseId: (data['courseId'] as String?) ?? '',
      courseCode: (data['courseCode'] as String?) ?? '',
      courseName: (data['courseName'] as String?) ?? '',
      title: (data['title'] as String?) ?? '',
      startsAt: ts is Timestamp
          ? ts.toDate()
          : DateTime.fromMillisecondsSinceEpoch(0),
      durationMinutes: (data['durationMinutes'] as num?)?.toInt() ?? 120,
      room: (data['room'] as String?) ?? '',
      note: (data['note'] as String?) ?? '',
    );
  }

  Map<String, dynamic> toMap() => {
    'universityId': universityId,
    'courseId': courseId,
    'courseCode': courseCode,
    'courseName': courseName,
    'title': title,
    'startsAt': Timestamp.fromDate(startsAt),
    'durationMinutes': durationMinutes,
    'room': room,
    'note': note,
  };
}
