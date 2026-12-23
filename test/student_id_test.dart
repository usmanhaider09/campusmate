import 'package:campusmate/core/utils/student_id.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('normalize', () {
    test('removes spaces, dashes and symbols and uses capitals', () {
      expect(StudentId.normalize('24ABBCS0036'), '24ABBCS0036');
      expect(StudentId.normalize('24-abb cs 0036'), '24ABBCS0036');
      expect(StudentId.normalize('  24_ABB/CS.0036 '), '24ABBCS0036');
    });

    test('an empty or symbol-only text becomes empty', () {
      expect(StudentId.normalize(''), '');
      expect(StudentId.normalize(' - / '), '');
    });
  });

  group('isValid', () {
    test('needs 4 to 30 characters', () {
      expect(StudentId.isValid('ABC'), isFalse);
      expect(StudentId.isValid('ABCD'), isTrue);
      expect(StudentId.isValid('A' * 30), isTrue);
      expect(StudentId.isValid('A' * 31), isFalse);
    });
  });

  group('lockKey', () {
    test('is the same for every way of writing the ID', () {
      final a = StudentId.lockKey('uet', '24ABBCS0036');
      final b = StudentId.lockKey('uet', '24-abb cs-0036');
      expect(a, b);
      expect(a, 'uet__24abbcs0036');
    });

    test('differs between universities', () {
      expect(
        StudentId.lockKey('uet', '24ABBCS0036'),
        isNot(StudentId.lockKey('nust', '24ABBCS0036')),
      );
    });
  });
}
