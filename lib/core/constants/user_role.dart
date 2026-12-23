enum UserRole {
  superAdmin,
  admin,
  teacher,
  student;

  /// The string stored in Firestore (`users/{uid}.role`).
  String get value => name;

  static UserRole fromValue(String? value) => UserRole.values.firstWhere(
    (r) => r.name == value,
    orElse: () => UserRole.student,
  );

  String get label => switch (this) {
    UserRole.superAdmin => 'Super Admin',
    UserRole.admin => 'University Admin',
    UserRole.teacher => 'Teacher',
    UserRole.student => 'Student',
  };

  /// Every screen for this role lives under this path.
  String get homePath => switch (this) {
    UserRole.superAdmin => '/super-admin',
    UserRole.admin => '/admin',
    UserRole.teacher => '/teacher',
    UserRole.student => '/student',
  };
}
