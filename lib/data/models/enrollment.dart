import 'package:cloud_firestore/cloud_firestore.dart';

/// A student who joined a university course (seen by the teacher and admin).
class Enrollment {
  const Enrollment({
    required this.studentUid,
    required this.studentName,
    this.studentEmail = '',
    this.studentNumber = '',
    this.joinedAt,
  });

  final String studentUid;
  final String studentName;
  final String studentEmail;

  /// The university student ID (like 24ABBCS0036), if the student set one.
  final String studentNumber;
  final DateTime? joinedAt;

  factory Enrollment.fromMap(String uid, Map<String, dynamic> data) {
    final joined = data['joinedAt'];
    return Enrollment(
      studentUid: uid,
      studentName: (data['studentName'] as String?) ?? '',
      studentEmail: (data['studentEmail'] as String?) ?? '',
      studentNumber: (data['studentNumber'] as String?) ?? '',
      joinedAt: joined is Timestamp ? joined.toDate() : null,
    );
  }
}
