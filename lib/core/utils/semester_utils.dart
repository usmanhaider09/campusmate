/// Semester labels such as "Fall 2026".
class SemesterUtils {
  SemesterUtils._();

  static const terms = ['Spring', 'Summer', 'Fall'];

  /// "January – May" etc., shown under each term.
  static String monthsOf(String term) => switch (term) {
    'Spring' => 'January – May',
    'Summer' => 'June – July',
    _ => 'August – December',
  };

  static String label(String term, int year) => '$term $year';

  /// Spring: Jan-May, Summer: Jun-Jul, Fall: Aug-Dec.
  static String currentLabel([DateTime? now]) {
    final d = now ?? DateTime.now();
    final term = d.month >= 8
        ? 'Fall'
        : d.month >= 6
        ? 'Summer'
        : 'Spring';
    return '$term ${d.year}';
  }

  /// The year in a label like "Fall 2028", or null if it has none.
  static int? yearOf(String label) {
    final parts = label.trim().split(RegExp(r'\s+'));
    if (parts.length < 2) return null;
    final year = int.tryParse(parts.last);
    if (year == null || year < 1900 || year > 3000) return null;
    return year;
  }

  /// Orders semesters in time: year x 10 + term (Spring 1, Summer 2, Fall 3).
  /// Labels it cannot read get 0.
  static int sortKey(String label) {
    final parts = label.trim().split(RegExp(r'\s+'));
    if (parts.length < 2) return 0;
    final year = int.tryParse(parts.last);
    if (year == null) return 0;
    final term = switch (parts.first.toLowerCase()) {
      'spring' => 1,
      'summer' => 2,
      'fall' || 'autumn' => 3,
      _ => 0,
    };
    return year * 10 + term;
  }
}
