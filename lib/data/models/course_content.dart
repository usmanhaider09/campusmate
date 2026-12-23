import 'package:cloud_firestore/cloud_firestore.dart';

DateTime? _time(Object? value) => value is Timestamp ? value.toDate() : null;

/// A message a teacher posts to one course.
class Announcement {
  const Announcement({
    required this.id,
    required this.courseId,
    required this.title,
    required this.body,
    this.authorName = '',
    this.createdAt,
  });

  final String id;
  final String courseId;
  final String title;
  final String body;
  final String authorName;

  /// Null for a moment after posting, until the server time arrives.
  final DateTime? createdAt;

  factory Announcement.fromMap(
    String courseId,
    String id,
    Map<String, dynamic> data,
  ) {
    return Announcement(
      id: id,
      courseId: courseId,
      title: (data['title'] as String?) ?? '',
      body: (data['body'] as String?) ?? '',
      authorName: (data['authorName'] as String?) ?? '',
      createdAt: _time(data['createdAt']),
    );
  }
}

/// An official assignment published by a teacher for every student of a
/// course. (A student's own planner entries are separate and private.)
class CourseAssignment {
  const CourseAssignment({
    required this.id,
    required this.courseId,
    required this.title,
    required this.description,
    required this.dueAt,
    this.attachmentUrl = '',
    this.maxMarks,
    this.createdAt,
  });

  final String id;
  final String courseId;
  final String title;
  final String description;
  final DateTime dueAt;

  /// Link to the assignment file (Google Drive, Dropbox, OneDrive), or "".
  final String attachmentUrl;

  /// Total marks, or null if the assignment is not marked.
  final double? maxMarks;
  final DateTime? createdAt;

  bool get hasAttachment => attachmentUrl.isNotEmpty;

  factory CourseAssignment.fromMap(
    String courseId,
    String id,
    Map<String, dynamic> data,
  ) {
    return CourseAssignment(
      id: id,
      courseId: courseId,
      title: (data['title'] as String?) ?? '',
      description: (data['description'] as String?) ?? '',
      dueAt: _time(data['dueAt']) ?? DateTime.now(),
      attachmentUrl: (data['attachmentUrl'] as String?) ?? '',
      maxMarks: (data['maxMarks'] as num?)?.toDouble(),
      createdAt: _time(data['createdAt']),
    );
  }
}
