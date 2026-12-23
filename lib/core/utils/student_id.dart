/// Student ID helpers. A student ID is kept in one canonical form:
/// only letters and digits, in capitals ("24-abb cs 0036" -> "24ABBCS0036").
class StudentId {
  const StudentId._();

  static const int minLength = 4;
  static const int maxLength = 30;

  /// Removes spaces, dashes and every other symbol, and uses capitals.
  static String normalize(String raw) =>
      raw.replaceAll(RegExp(r'[^A-Za-z0-9]'), '').toUpperCase();

  /// True when an already normalized ID has an allowed length.
  static bool isValid(String normalized) =>
      normalized.length >= minLength && normalized.length <= maxLength;

  /// The id of the lock document: "{universityId}__{id in lowercase}".
  /// The security rules build exactly the same text.
  static String lockKey(String universityId, String studentId) =>
      '${universityId}__${normalize(studentId).toLowerCase()}';
}
