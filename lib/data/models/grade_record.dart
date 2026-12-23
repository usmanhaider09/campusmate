import 'package:cloud_firestore/cloud_firestore.dart';

import '../../core/utils/grading_scales.dart';

/// Marks a record as "a whole semester's result typed in directly" (for an
/// old semester whose individual courses the student does not want to enter).
/// It is stored in the same `grades` collection, so no new rules are needed.
const kSemesterSummaryMarker = 'semester-summary';

/// One course's grade, in one semester. It keeps its own copy of the course
/// name, code and credits, so it survives even if the course is deleted.
class GradeRecord {
  const GradeRecord({
    required this.id,
    required this.courseName,
    required this.creditHours,
    required this.semester,
    this.courseCode = '',
    this.courseId,
    this.gradeLabel,
    this.customPoints,
    this.included = true,
    this.isOfficial = false,
  });

  /// A whole semester's result: its GPA ([points]) and total [credits].
  factory GradeRecord.semesterResult({
    required String id,
    required String semester,
    required int credits,
    required double points,
    bool included = true,
  }) {
    return GradeRecord(
      id: id,
      courseName: 'Semester result',
      creditHours: credits,
      semester: semester,
      courseId: kSemesterSummaryMarker,
      customPoints: points,
      included: included,
    );
  }

  final String id;
  final String courseName;
  final String courseCode;

  /// The Courses-tab course this came from, if any.
  final String? courseId;
  final int creditHours;
  final String semester;

  /// A letter from the grading scale, e.g. "A-". Null = not graded.
  final String? gradeLabel;

  /// Grade points typed in directly. Wins over [gradeLabel].
  final double? customPoints;

  /// False for withdrawn, pass/fail or repeated courses.
  final bool included;

  /// True when this grade comes from a university course (the teacher's
  /// marks, worked out on the student's scale). It is built on the fly,
  /// never stored, and cannot be edited by the student.
  final bool isOfficial;

  bool get hasGrade => gradeLabel != null || customPoints != null;

  /// True when this is a whole semester's result, not a single course.
  bool get isSummary => courseId == kSemesterSummaryMarker;

  /// Grade points under [scale], or null if there is no usable grade.
  /// A missing grade is never treated as zero.
  double? pointsIn(GradingScale scale) {
    final custom = customPoints;
    if (custom != null) return custom;
    final label = gradeLabel;
    if (label == null) return null;
    return scale.pointsFor(label);
  }

  String gradeText() {
    final custom = customPoints;
    if (custom != null) return formatPoints(custom);
    return gradeLabel ?? '';
  }

  factory GradeRecord.fromMap(String id, Map<String, dynamic> data) {
    return GradeRecord(
      id: id,
      courseName: (data['courseName'] as String?) ?? '',
      courseCode: (data['courseCode'] as String?) ?? '',
      courseId: data['courseId'] as String?,
      creditHours: (data['creditHours'] as num?)?.toInt() ?? 3,
      semester: (data['semester'] as String?) ?? '',
      gradeLabel: data['gradeLabel'] as String?,
      customPoints: (data['customPoints'] as num?)?.toDouble(),
      included: (data['included'] as bool?) ?? true,
    );
  }

  Map<String, dynamic> toMap() => {
    'courseName': courseName,
    'courseCode': courseCode,
    'courseId': courseId,
    'creditHours': creditHours,
    'semester': semester,
    'gradeLabel': gradeLabel,
    'customPoints': customPoints,
    'included': included,
  };

  /// Same record with a new letter grade (or none) and no custom points.
  GradeRecord withGrade(String? label) => GradeRecord(
    id: id,
    courseName: courseName,
    courseCode: courseCode,
    courseId: courseId,
    creditHours: creditHours,
    semester: semester,
    gradeLabel: label,
    customPoints: null,
    included: included,
    isOfficial: isOfficial,
  );
}

/// Used when saving, to stamp the time.
Map<String, dynamic> newGradeDocument(GradeRecord r) => {
  ...r.toMap(),
  'createdAt': FieldValue.serverTimestamp(),
  'updatedAt': FieldValue.serverTimestamp(),
};
