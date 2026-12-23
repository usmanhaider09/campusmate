enum NotificationCategory { assignments, classes, attendance }

enum NotificationKind {
  assignmentOverdue,
  assignmentDue,
  classSoon,
  attendanceCritical,
  attendanceWarning;

  NotificationCategory get category => switch (this) {
    NotificationKind.assignmentOverdue ||
    NotificationKind.assignmentDue => NotificationCategory.assignments,
    NotificationKind.classSoon => NotificationCategory.classes,
    NotificationKind.attendanceCritical ||
    NotificationKind.attendanceWarning => NotificationCategory.attendance,
  };

  /// Needs attention now, not just a heads-up.
  bool get isUrgent =>
      this == NotificationKind.assignmentOverdue ||
      this == NotificationKind.attendanceCritical;
}

/// An in-app alert. These are worked out from the student's real data every
/// time, so they are always current. Only "read" and "cleared" are remembered.
class AppNotification {
  const AppNotification({
    required this.id,
    required this.kind,
    required this.title,
    required this.message,
    required this.whenLabel,
    required this.at,
    required this.route,
  });

  /// Stable id, so read / cleared state survives restarts.
  final String id;
  final NotificationKind kind;
  final String title;
  final String message;

  /// The relevant date, ready to show ("Wed, 21 Oct, 23:59").
  final String whenLabel;
  final DateTime at;

  /// Where tapping the alert goes.
  final String route;

  bool get isUrgent => kind.isUrgent;
  NotificationCategory get category => kind.category;
}

/// Which kinds of alerts the student wants to see in the app.
class NotificationPrefs {
  const NotificationPrefs({
    this.assignments = true,
    this.classes = true,
    this.attendance = true,
  });

  final bool assignments;
  final bool classes;
  final bool attendance;

  bool get allOff => !assignments && !classes && !attendance;

  bool allows(NotificationCategory c) => switch (c) {
    NotificationCategory.assignments => assignments,
    NotificationCategory.classes => classes,
    NotificationCategory.attendance => attendance,
  };

  NotificationPrefs copyWith({
    bool? assignments,
    bool? classes,
    bool? attendance,
  }) => NotificationPrefs(
    assignments: assignments ?? this.assignments,
    classes: classes ?? this.classes,
    attendance: attendance ?? this.attendance,
  );
}
