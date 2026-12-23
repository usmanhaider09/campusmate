import 'package:campusmate/core/utils/gpa_calculator.dart';
import 'package:campusmate/core/utils/grading_scales.dart';
import 'package:campusmate/core/utils/semester_utils.dart';
import 'package:campusmate/data/models/grade_record.dart';
import 'package:flutter_test/flutter_test.dart';

GradeRecord rec(
  String name,
  int credits, {
  String? grade,
  double? custom,
  String semester = 'Fall 2026',
  bool included = true,
}) {
  return GradeRecord(
    id: name,
    courseName: name,
    creditHours: credits,
    semester: semester,
    gradeLabel: grade,
    customPoints: custom,
    included: included,
  );
}

void main() {
  const std = GradingScales.standard;

  group('weighted GPA', () {
    test('credit hours weight each grade', () {
      // A(4.0)x3 + B+(3.3)x3 + A-(3.7)x3 + B(3.0)x3 + A(4.0)x2 = 50.0 over 14
      final r = calculateGpa([
        rec('a', 3, grade: 'A'),
        rec('b', 3, grade: 'B+'),
        rec('c', 3, grade: 'A-'),
        rec('d', 3, grade: 'B'),
        rec('e', 2, grade: 'A'),
      ], std);
      expect(r.credits, 14);
      expect(r.qualityPoints, closeTo(50.0, 1e-9));
      expect(r.gpa, closeTo(50.0 / 14, 1e-9));
      expect(formatGpa(r.gpa), '3.57');
    });

    test('a heavier course moves the GPA more', () {
      final r = calculateGpa([
        rec('light', 1, grade: 'A'),
        rec('heavy', 4, grade: 'C'),
      ], std);
      expect(r.gpa, closeTo((4.0 * 1 + 2.0 * 4) / 5, 1e-9));
    });
  });

  group('missing and excluded data', () {
    test('a course with no grade is not counted and not treated as zero', () {
      final r = calculateGpa([
        rec('graded', 3, grade: 'A'),
        rec('waiting', 3),
      ], std);
      expect(r.gpa, 4.0);
      expect(r.credits, 3);
      expect(r.ungraded.map((g) => g.id), ['waiting']);
    });

    test('a course turned off is excluded', () {
      final r = calculateGpa([
        rec('kept', 3, grade: 'B'),
        rec('withdrawn', 3, grade: 'F', included: false),
      ], std);
      expect(r.gpa, 3.0);
      expect(r.excluded.map((g) => g.id), ['withdrawn']);
    });

    test('zero counted credits gives no GPA instead of dividing by zero', () {
      final r = calculateGpa([rec('waiting', 3)], std);
      expect(r.hasGpa, isFalse);
      expect(r.gpa, isNull);
      expect(formatGpa(r.gpa), '—');
      expect(calculateGpa(const [], std).gpa, isNull);
    });
  });

  group('grading scales', () {
    test('the same letter means different points on different scales', () {
      final records = [rec('x', 3, grade: 'B')];
      expect(calculateGpa(records, GradingScales.standard).gpa, 3.0);
      expect(calculateGpa(records, GradingScales.ten).gpa, 6.0);
    });

    test('thirds scale uses 3.67 for A-', () {
      final r = calculateGpa([rec('x', 3, grade: 'A-')], GradingScales.thirds);
      expect(r.gpa, closeTo(3.67, 1e-9));
    });

    test('a letter missing from the scale is not counted', () {
      final r = calculateGpa([rec('x', 3, grade: 'A-')], GradingScales.whole);
      expect(r.hasGpa, isFalse);
      expect(r.ungraded, hasLength(1));
    });

    test('custom grade points win over the letter', () {
      final r = calculateGpa([rec('x', 3, grade: 'B', custom: 3.45)], std);
      expect(r.gpa, closeTo(3.45, 1e-9));
    });
  });

  group('CGPA across semesters', () {
    test('adds up every semester by credits, oldest first', () {
      final records = [
        rec('later', 3, grade: 'B', semester: 'Fall 2026'),
        rec('earlier', 3, grade: 'A', semester: 'Fall 2025'),
      ];
      final breakdown = semesterBreakdown(records, std);
      expect(breakdown.map((s) => s.semester), ['Fall 2025', 'Fall 2026']);
      expect(breakdown.first.result.gpa, 4.0);
      expect(breakdown.last.result.gpa, 3.0);
      // (12 + 9) / 6
      expect(calculateGpa(records, std).gpa, closeTo(3.5, 1e-9));
    });

    test('semesters sort by time, not alphabetically', () {
      final labels = ['Fall 2026', 'Spring 2027', 'Spring 2026', 'Summer 2026']
        ..sort(
          (a, b) =>
              SemesterUtils.sortKey(a).compareTo(SemesterUtils.sortKey(b)),
        );
      expect(labels, [
        'Spring 2026',
        'Summer 2026',
        'Fall 2026',
        'Spring 2027',
      ]);
    });
  });

  group('formatting', () {
    test('points are shown without noise', () {
      expect(formatPoints(4.0), '4.0');
      expect(formatPoints(3.7), '3.7');
      expect(formatPoints(3.67), '3.67');
      expect(formatPoints(50.25), '50.25');
    });
  });
}
