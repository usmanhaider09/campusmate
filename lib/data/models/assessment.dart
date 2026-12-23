import 'package:cloud_firestore/cloud_firestore.dart';

DateTime? _time(Object? value) => value is Timestamp ? value.toDate() : null;

/// Where a student stands on one assignment.
enum SubmissionStatus { graded, submitted, late, missing, pending }

/// A student's hand-in for one assignment: a link to their file, and the
/// marks and feedback the teacher gave.
class Submission {
  const Submission({
    required this.studentUid,
    this.studentName = '',
    this.studentNumber = '',
    this.link = '',
    this.note = '',
    this.submittedAt,
    this.marks,
    this.feedback = '',
    this.gradedAt,
  });

  final String studentUid;
  final String studentName;
  final String studentNumber;

  /// Link to the student's file, or "" if only marks were given.
  final String link;
  final String note;
  final DateTime? submittedAt;
  final double? marks;
  final String feedback;
  final DateTime? gradedAt;

  bool get hasFile => link.isNotEmpty;
  bool get isGraded => marks != null;

  /// Handed in after the due time. (A time still on its way from the server
  /// counts as "just now", so never late.)
  bool isLateFor(DateTime dueAt) =>
      hasFile && submittedAt != null && submittedAt!.isAfter(dueAt);

  factory Submission.fromMap(String uid, Map<String, dynamic> data) {
    return Submission(
      studentUid: uid,
      studentName: (data['studentName'] as String?) ?? '',
      studentNumber: (data['studentNumber'] as String?) ?? '',
      link: (data['link'] as String?) ?? '',
      note: (data['note'] as String?) ?? '',
      submittedAt: _time(data['submittedAt']),
      marks: (data['marks'] as num?)?.toDouble(),
      feedback: (data['feedback'] as String?) ?? '',
      gradedAt: _time(data['gradedAt']),
    );
  }
}

SubmissionStatus submissionStatus(Submission? s, DateTime dueAt, DateTime now) {
  if (s != null && s.isGraded) return SubmissionStatus.graded;
  if (s != null && s.hasFile) {
    return s.isLateFor(dueAt)
        ? SubmissionStatus.late
        : SubmissionStatus.submitted;
  }
  return now.isAfter(dueAt)
      ? SubmissionStatus.missing
      : SubmissionStatus.pending;
}

/// "2 days", "5 h", "12 min"
String lateByText(Duration d) {
  if (d.inDays >= 1) return '${d.inDays} ${d.inDays == 1 ? 'day' : 'days'}';
  if (d.inHours >= 1) return '${d.inHours} h';
  return '${d.inMinutes < 1 ? 1 : d.inMinutes} min';
}
