/// App-wide configuration. Change the name here and it updates everywhere.
class AppConfig {
  AppConfig._();

  static const String appName = 'CampusMate';
  static const String tagline = 'Your semester. In focus.';
  static const String version = '1.0.0';

  /// When true, a student's email must end with their university's domain
  /// (for example @northbridge.edu). Keep false while testing with Gmail
  /// and switch to true before a real release.
static const bool enforceUniversityEmailDomain = true;
}