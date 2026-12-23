import 'student_id.dart';

class Validators {
  Validators._();

  static String? required(String? value, String message) {
    if (value == null || value.trim().isEmpty) return message;
    return null;
  }

  static String? email(String? value) {
    if (value == null || value.trim().isEmpty) {
      return 'Enter your university email.';
    }
    final ok = RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(value.trim());
    if (!ok) return 'Enter a valid email, e.g. you@university.edu.';
    return null;
  }

  static String? newPassword(String? value) {
    if (value == null || value.isEmpty) return 'Create a password.';
    final strong =
        value.length >= 8 &&
        RegExp(r'\d').hasMatch(value) &&
        RegExp(r'[^A-Za-z0-9]').hasMatch(value);
    if (!strong) return 'Use 8+ characters, a number and a symbol.';
    return null;
  }

  /// The student's registration number, e.g. 24ABBCS0036.
  /// The student's registration number, e.g. 24ABBCS0036. Spaces and dashes
  /// are allowed while typing; they are removed before saving.
  static String? studentId(String? value) {
    final v = (value ?? '').trim();
    if (v.isEmpty) return 'Enter your student ID.';
    if (!RegExp(r'^[A-Za-z0-9][A-Za-z0-9\s\-_/.]*$').hasMatch(v)) {
      return 'Use only letters, numbers, spaces and - _ / .';
    }
    final clean = StudentId.normalize(v);
    if (clean.length < StudentId.minLength) {
      return 'This student ID looks too short.';
    }
    if (clean.length > StudentId.maxLength) {
      return 'This student ID looks too long.';
    }
    return null;
  }

  /// "@Northbridge.edu " -> "northbridge.edu"
  static String normalizeDomain(String value) =>
      value.trim().toLowerCase().replaceFirst(RegExp(r'^@'), '');

  static String? domain(String? value) {
    if (value == null || value.trim().isEmpty) {
      return 'Enter the university email domain.';
    }
    final v = normalizeDomain(value);
    final ok = RegExp(
      r'^[a-z0-9]([a-z0-9-]*[a-z0-9])?(\.[a-z0-9]([a-z0-9-]*[a-z0-9])?)*\.[a-z]{2,}$',
    ).hasMatch(v);
    if (!ok) return 'Enter a domain like northbridge.edu (without @).';
    return null;
  }
}
