/// A user-friendly error. The message is safe to show on screen.
class AppException implements Exception {
  const AppException(this.message);

  final String message;

  @override
  String toString() => message;
}