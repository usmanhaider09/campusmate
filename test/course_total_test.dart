import 'package:flutter_test/flutter_test.dart';

// If your app is not called "campusmate", change this name to the one on the
// first line of pubspec.yaml ("name: ...").
import 'package:campusmate/core/utils/course_total.dart';
import 'package:campusmate/data/models/grading_weights.dart';

void main() {
  const weights = GradingWeights(
    assignments: 10,
    quizzes: 10,
    midterm: 25,
    finalExam: 50,
    attendance: 5,
  );

  test('only marked work counts, and the rest is listed as not marked', () {
    final total = computeCourseTotal(
      weights: weights,
      attendancePercent: 100,
      inputs: {
        TotalPart.assignments: const PartInput(
          items: [ItemLine(label: 'Assignment 1', marks: 8, maxMarks: 10)],
        ),
        TotalPart.quizzes: const PartInput(
          items: [ItemLine(label: 'Quiz 1', marks: 9, maxMarks: 10)],
        ),
        // The midterm paper exists, but has no marks yet.
        TotalPart.midterm: const PartInput(
          items: [ItemLine(label: 'Midterm paper', maxMarks: 30)],
        ),
      },
    );

    expect(total.pointsSoFar, closeTo(22, 0.001)); // 8 + 9 + 5
    expect(total.coveredWeight, 25);
    expect(total.percent, closeTo(88, 0.001)); // 22 of the 25 marked
    expect(total.isComplete, isFalse);
    expect(total.notMarked.map((p) => p.part).toList(), [
      TotalPart.midterm,
      TotalPart.finalExam,
    ]);
  });

  test('the final paper counts only its own marks', () {
    final total = computeCourseTotal(
      weights: weights,
      attendancePercent: null,
      inputs: {
        TotalPart.finalExam: const PartInput(
          items: [ItemLine(label: 'Final paper', marks: 30, maxMarks: 40)],
        ),
      },
    );
    expect(total.pointsSoFar, closeTo(37.5, 0.001)); // 75% of 50
    expect(total.coveredWeight, 50);
  });

  test('an absent student gets 0 and it counts', () {
    final total = computeCourseTotal(
      weights: weights,
      attendancePercent: null,
      inputs: {
        TotalPart.quizzes: const PartInput(
          items: [
            ItemLine(label: 'Quiz 1', marks: 0, maxMarks: 10, absent: true),
          ],
        ),
      },
    );
    expect(total.pointsSoFar, 0);
    expect(total.coveredWeight, 10); // the quiz part is marked (with 0)
    expect(total.percent, 0);
  });

  test('an assignment with no total marks is not counted', () {
    final total = computeCourseTotal(
      weights: weights,
      attendancePercent: null,
      inputs: {
        TotalPart.assignments: const PartInput(
          items: [ItemLine(label: 'Assignment 1', marks: 8)],
        ),
      },
    );
    expect(total.percent, isNull);
  });
}
