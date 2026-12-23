import 'package:campusmate/core/utils/semester_utils.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('reads the year from any semester label', () {
    expect(SemesterUtils.yearOf('Fall 2028'), 2028);
    expect(SemesterUtils.yearOf('Spring 2030'), 2030);
    expect(SemesterUtils.yearOf('Semester 5'), isNull);
    expect(SemesterUtils.yearOf('Fall'), isNull);
  });

  test('labels are built from a term and a year', () {
    expect(SemesterUtils.label('Fall', 2028), 'Fall 2028');
    expect(SemesterUtils.terms, ['Spring', 'Summer', 'Fall']);
  });

  test('later years always sort after earlier ones', () {
    expect(
      SemesterUtils.sortKey('Fall 2027'),
      lessThan(SemesterUtils.sortKey('Spring 2028')),
    );
    expect(
      SemesterUtils.sortKey('Spring 2028'),
      lessThan(SemesterUtils.sortKey('Summer 2028')),
    );
    expect(
      SemesterUtils.sortKey('Summer 2028'),
      lessThan(SemesterUtils.sortKey('Fall 2028')),
    );
  });
}
