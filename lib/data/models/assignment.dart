import 'package:cloud_firestore/cloud_firestore.dart';

enum AssignmentPriority {
  low,
  medium,
  high;

  String get value => name;

  String get label => switch (this) {
    AssignmentPriority.low => 'Low',
    AssignmentPriority.medium => 'Medium',
    AssignmentPriority.high => 'High',
  };

  /// low = 0, medium = 1, high = 2 (used for sorting).
  int get rank => index;

  static AssignmentPriority fromValue(String? value) =>
      AssignmentPriority.values.firstWhere(
        (p) => p.name == value,
        orElse: () => AssignmentPriority.medium,
      );
}

class Assignment {
  const Assignment({
    required this.id,
    required this.courseId,
    required this.title,
    required this.dueAt,
    required this.notificationId,
    this.description = '',
    this.priority = AssignmentPriority.medium,
    this.isCompleted = false,
    this.completedAt,
    this.reminderAt,
    this.createdAt,
  });

  final String id;
  final String courseId;
  final String title;
  final String description;
  final DateTime dueAt;
  final AssignmentPriority priority;
  final bool isCompleted;
  final DateTime? completedAt;

  /// When the local reminder should ring (null = no reminder).
  final DateTime? reminderAt;

  /// Id of the scheduled device notification, so it can be cancelled.
  final int notificationId;
  final DateTime? createdAt;

  bool get hasReminder => reminderAt != null;

  static DateTime? _date(Object? value) =>
      value is Timestamp ? value.toDate() : null;

  factory Assignment.fromMap(String id, Map<String, dynamic> data) {
    return Assignment(
      id: id,
      courseId: (data['courseId'] as String?) ?? '',
      title: (data['title'] as String?) ?? '',
      description: (data['description'] as String?) ?? '',
      dueAt: _date(data['dueAt']) ?? DateTime.now(),
      priority: AssignmentPriority.fromValue(data['priority'] as String?),
      isCompleted: (data['isCompleted'] as bool?) ?? false,
      completedAt: _date(data['completedAt']),
      reminderAt: _date(data['reminderAt']),
      notificationId: (data['notificationId'] as num?)?.toInt() ?? 0,
      createdAt: _date(data['createdAt']),
    );
  }

  Map<String, dynamic> toMap() {
    final done = completedAt;
    final remind = reminderAt;
    return {
      'title': title,
      'description': description,
      'courseId': courseId,
      'dueAt': Timestamp.fromDate(dueAt),
      'priority': priority.value,
      'isCompleted': isCompleted,
      'completedAt': done == null ? null : Timestamp.fromDate(done),
      'reminderAt': remind == null ? null : Timestamp.fromDate(remind),
      'notificationId': notificationId,
    };
  }

  Assignment copyWith({String? id}) => Assignment(
    id: id ?? this.id,
    courseId: courseId,
    title: title,
    description: description,
    dueAt: dueAt,
    priority: priority,
    isCompleted: isCompleted,
    completedAt: completedAt,
    reminderAt: reminderAt,
    notificationId: notificationId,
    createdAt: createdAt,
  );

  Assignment withCompleted(bool done) => Assignment(
    id: id,
    courseId: courseId,
    title: title,
    description: description,
    dueAt: dueAt,
    priority: priority,
    isCompleted: done,
    completedAt: done ? DateTime.now() : null,
    reminderAt: reminderAt,
    notificationId: notificationId,
    createdAt: createdAt,
  );
}
