import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/models/assessment.dart';
import '../../data/repositories/assessment_repository.dart';
import '../auth/auth_controller.dart';

/// Identifies one assignment of one course.
typedef AssignmentKey = ({String courseId, String assignmentId});

/// Every student's hand-in for one assignment (for the teacher).
final submissionsProvider = StreamProvider.autoDispose
    .family<List<Submission>, AssignmentKey>((ref, key) {
      return ref
          .watch(assessmentRepositoryProvider)
          .watchSubmissions(key.courseId, key.assignmentId);
    });

/// The signed-in student's own hand-in for one assignment.
final mySubmissionProvider = StreamProvider.autoDispose
    .family<Submission?, AssignmentKey>((ref, key) {
      final uid = ref.watch(authControllerProvider).user?.uid;
      if (uid == null) return Stream.value(null);
      return ref
          .watch(assessmentRepositoryProvider)
          .watchMySubmission(key.courseId, key.assignmentId, uid);
    });
