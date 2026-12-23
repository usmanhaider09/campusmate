import 'package:campusmate/data/models/course.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  Map<String, dynamic> base() => {
    'name': 'Data Structures',
    'code': 'CS201',
    'creditHours': 3,
    'semester': 'Fall 2026',
  };

  test('an old course without a kind is a university course', () {
    final c = Course.fromMap('1', base());
    expect(c.kind, Course.kindUniversity);
    expect(c.isSelfStudy, isFalse);
    expect(c.countsForGpa, isTrue);
  });

  test('a self-study course keeps its kind, has no credits and no GPA', () {
    final c = Course.fromMap('2', {
      ...base(),
      'kind': 'selfStudy',
      'creditHours': 0,
    });
    expect(c.isSelfStudy, isTrue);
    expect(c.countsForGpa, isFalse);
    expect(c.creditHours, 0);
    expect(c.toMap()['kind'], 'selfStudy');
  });

  test('an unknown kind falls back to a university course', () {
    final c = Course.fromMap('3', {...base(), 'kind': 'something'});
    expect(c.kind, Course.kindUniversity);
  });
}
