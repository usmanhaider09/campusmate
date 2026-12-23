import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/utils/grading_scales.dart';
import '../../../core/utils/marks_to_grade.dart';
import '../../../data/models/grade_record.dart';
import '../../../data/models/master_course.dart';
import '../../../data/repositories/course_records_repository.dart';
import '../../auth/auth_controller.dart';
import '../university/university_providers.dart';

const kOfficialIdPrefix = 'official:';

/// The student's own official grade in each joined course (courseId -> grade).
final _officialGradeMapProvider =
    StreamProvider.autoDispose<Map<String, OfficialGrade>>((ref) {
      final uid = ref.watch(authControllerProvider).user?.uid;
      final ids = ref.watch(myCourseIdsProvider).value ?? const <String>{};

      final controller = StreamController<Map<String, OfficialGrade>>();
      final latest = <String, OfficialGrade>{};
      final subs = <StreamSubscription<OfficialGrade?>>[];

      void emit() {
        if (!controller.isClosed) controller.add(Map.of(latest));
      }

      emit();
      if (uid != null) {
        final repo = ref.watch(courseRecordsRepositoryProvider);
        for (final id in ids) {
          subs.add(
            repo.watchMyGrade(id, uid).listen((g) {
              if (g == null) {
                latest.remove(id);
              } else {
                latest[id] = g;
              }
              emit();
            }, onError: (Object _) {}),
          );
        }
      }

      ref.onDispose(() {
        for (final s in subs) {
          s.cancel();
        }
        controller.close();
      });
      return controller.stream;
    });

/// A joined university course together with the teacher's grade for it.
class OfficialResult {
  const OfficialResult(this.course, this.grade);

  final MasterCourse course;
  final OfficialGrade grade;
}

final officialResultsProvider = Provider.autoDispose<List<OfficialResult>>((
  ref,
) {
  final courses =
      ref.watch(universityCoursesProvider).value ?? const <MasterCourse>[];
  final grades =
      ref.watch(_officialGradeMapProvider).value ??
      const <String, OfficialGrade>{};
  return [
    for (final c in courses)
      if (grades.containsKey(c.id)) OfficialResult(c, grades[c.id]!),
  ];
});

/// GPA-calculator records built from the teachers' grades, worked out on the
/// student's own [scale]. A course whose grade cannot be worked out on this
/// scale (for example a teacher's letter that is not on it, and no marks) is
/// left out.
List<GradeRecord> officialRecords(
  List<OfficialResult> results,
  GradingScale scale,
) {
  final out = <GradeRecord>[];
  for (final r in results) {
    final converted = resolveGrade(
      teacherGrade: r.grade.grade,
      marks: r.grade.marks,
      outOf: r.grade.outOf,
      scale: scale,
    );
    if (converted == null) continue;
    out.add(
      GradeRecord(
        id: '$kOfficialIdPrefix${r.course.id}',
        courseName: r.course.name,
        courseCode: r.course.code,
        courseId: r.course.id,
        creditHours: r.course.creditHours,
        semester: r.course.semester,
        gradeLabel: converted.label,
        customPoints: converted.points,
        isOfficial: true,
      ),
    );
  }
  return out;
}

String _key(GradeRecord r) =>
    '${r.courseCode.trim().toLowerCase()}|${r.semester.trim().toLowerCase()}';

/// The student's own records plus the official ones. If the student had
/// typed the same course (same code and semester) by hand, the official grade
/// replaces it in the list, so the course is never counted twice. Nothing is
/// deleted from the database.
List<GradeRecord> mergeOfficial(
  List<GradeRecord> stored,
  List<GradeRecord> official,
) {
  if (official.isEmpty) return stored;
  final taken = {
    for (final o in official)
      if (o.courseCode.trim().isNotEmpty) _key(o),
  };
  final kept = stored.where(
    (r) =>
        r.isSummary || r.courseCode.trim().isEmpty || !taken.contains(_key(r)),
  );
  return [...kept, ...official];
}
