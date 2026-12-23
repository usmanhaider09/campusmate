import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../features/teacher/papers_screen.dart';
import '../features/teacher/course_totals_screen.dart';
import '../features/teacher/grading_weights_screen.dart';
import '../features/admin/manage_departments_screen.dart';
import '../features/student/university/university_course_detail_screen.dart';
import '../features/student/university/university_courses_screen.dart';
import '../features/teacher/students_screen.dart';
import '../features/admin/admin_shell.dart';
import '../features/admin/course_admin_form_screen.dart';
import '../features/admin/courses_admin_screen.dart';
import '../features/admin/users_screen.dart';
import '../features/shared/invites_screen.dart';
import '../features/teacher/teacher_shell.dart';
import '../features/teacher/announcements_screen.dart';
import '../features/teacher/my_courses_screen.dart';
import '../features/teacher/publish_assignment_screen.dart';
import '../features/teacher/teacher_assignments_screen.dart';
import '../features/teacher/teacher_course_screen.dart';
import '../core/constants/user_role.dart';
import '../features/auth/auth_controller.dart';
import '../features/auth/forgot_password_screen.dart';
import '../features/auth/login_screen.dart';
import '../features/auth/select_university_screen.dart';
import '../features/auth/signup_screen.dart';
import '../features/auth/splash_screen.dart';
import '../features/auth/verify_email_screen.dart';
import '../features/notifications/notifications_screen.dart';
import '../features/onboarding/onboarding_controller.dart';
import '../features/onboarding/onboarding_screen.dart';
import '../features/onboarding/welcome_screen.dart';
import '../features/settings/edit_profile_screen.dart';
import '../features/settings/profile_screen.dart';
import '../features/settings/settings_screen.dart';
import '../features/teacher/quizzes_screen.dart';
import '../features/teacher/quiz_form_screen.dart';
import '../features/teacher/quiz_results_screen.dart';
// import '../features/shared/role_placeholder_screen.dart';
import '../features/student/assignments/assignment_detail_screen.dart';
import '../features/student/assignments/assignment_form_screen.dart';
import '../features/student/assignments/assignments_screen.dart';
import '../features/student/attendance/attendance_form_screen.dart';
import '../features/student/attendance/attendance_screen.dart';
import '../features/student/attendance/course_attendance_screen.dart';
import '../features/student/courses/course_detail_screen.dart';
import '../features/student/courses/course_form_screen.dart';
import '../features/student/courses/courses_screen.dart';
import '../features/student/dashboard/dashboard_screen.dart';
import '../features/student/gpa/gpa_screen.dart';
import '../features/student/gpa/grade_form_screen.dart';
import '../features/student/more/more_screen.dart';
import '../features/student/student_shell.dart';
import '../features/student/timetable/timetable_screen.dart';
import '../features/super_admin/create_university_screen.dart';
import '../features/super_admin/universities_screen.dart';
import '../features/student/gpa/semester_result_screen.dart';
import '../features/admin/exams_admin_screen.dart';
import '../features/admin/exam_admin_form_screen.dart';
import '../features/student/exams/exams_screen.dart';

// Added imports
import '../features/teacher/mark_attendance_screen.dart';
import '../features/teacher/enter_grades_screen.dart';
import '../features/admin/departments_screen.dart';
import '../features/admin/semesters_screen.dart';
import '../features/super_admin/platform_stats_screen.dart';
import '../features/teacher/assignment_submissions_screen.dart';
import '../features/student/university/assignment_submit_screen.dart';

/// Pages that should cover the bottom navigation bar (forms, details)
/// are pushed on this root navigator.
final _rootNavigatorKey = GlobalKey<NavigatorState>();

final routerProvider = Provider<GoRouter>((ref) {
  // Tells go_router to re-run `redirect` whenever auth or onboarding changes.
  final refresh = ValueNotifier<int>(0);
  ref.listen(authControllerProvider, (previous, next) => refresh.value++);
  ref.listen(onboardingDoneProvider, (previous, next) => refresh.value++);
  ref.onDispose(refresh.dispose);

  return GoRouter(
    navigatorKey: _rootNavigatorKey,
    initialLocation: '/splash',
    refreshListenable: refresh,
    redirect: (context, state) {
      final auth = ref.read(authControllerProvider);
      final location = state.matchedLocation;

      // 1. Still checking for a saved session -> stay on splash.
      if (!auth.isInitialized) {
        return location == '/splash' ? null : '/splash';
      }

      final user = auth.user;
      final isAuthPage =
          location == '/login' ||
          location == '/signup' ||
          location == '/forgot-password';

      // 2. Signed out.
      if (user == null) {
        final onboarded = ref.read(onboardingDoneProvider);
        if (!onboarded) {
          return location == '/onboarding' ? null : '/onboarding';
        }
        if (location == '/onboarding') return '/welcome';
        return (isAuthPage || location == '/welcome') ? null : '/login';
      }

      // 2b. The email must be verified before anything else.
      if (!auth.emailVerified) {
        return location == '/verify-email' ? null : '/verify-email';
      }

      // 3. A student must belong to a university before using the app.
      final needsUniversity =
          user.role == UserRole.student && user.universityId == null;
      if (needsUniversity) {
        return location == '/select-university' ? null : '/select-university';
      }

      // 4. Signed in but on a start screen -> go to the role's home.
      if (location == '/splash' ||
          location == '/onboarding' ||
          location == '/welcome' ||
          location == '/select-university' ||
          location == '/verify-email' ||
          isAuthPage) {
        return user.role.homePath;
      }

      // 5. Role guard: users can only open their own role's area.
      if (!location.startsWith(user.role.homePath)) return user.role.homePath;

      return null;
    },
    routes: [
      GoRoute(
        path: '/splash',
        pageBuilder: (context, state) => _fade(state, const SplashScreen()),
      ),
      GoRoute(
        path: '/onboarding',
        pageBuilder: (context, state) => _fade(state, const OnboardingScreen()),
      ),
      GoRoute(
        path: '/welcome',
        pageBuilder: (context, state) => _fade(state, const WelcomeScreen()),
      ),
      GoRoute(
        path: '/login',
        pageBuilder: (context, state) => _fade(state, const LoginScreen()),
      ),
      GoRoute(
        path: '/signup',
        pageBuilder: (context, state) => _fade(state, const SignupScreen()),
      ),
      GoRoute(
        path: '/forgot-password',
        pageBuilder: (context, state) =>
            _fade(state, const ForgotPasswordScreen()),
      ),
      GoRoute(
        path: '/select-university',
        pageBuilder: (context, state) =>
            _fade(state, const SelectUniversityScreen()),
      ),
      GoRoute(
        path: '/verify-email',
        pageBuilder: (context, state) =>
            _fade(state, const VerifyEmailScreen()),
      ),

      // ---- Student: screens opened from anywhere (cover the tab bar) ----
      GoRoute(
        path: '/student/notifications',
        builder: (context, state) => const NotificationsScreen(),
      ),
      GoRoute(
        path: '/student/profile',
        builder: (context, state) => const ProfileScreen(),
        routes: [
          GoRoute(
            path: 'edit',
            builder: (context, state) => const EditProfileScreen(),
          ),
        ],
      ),
      GoRoute(
        path: '/student/settings',
        builder: (context, state) => const SettingsScreen(),
      ),

      // ---- Student: tabs ----
      StatefulShellRoute.indexedStack(
        builder: (context, state, shell) =>
            StudentShell(navigationShell: shell),
        branches: [
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/student',
                builder: (context, state) => const DashboardScreen(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/student/courses',
                builder: (context, state) => const CoursesScreen(),
                routes: [
                  // "new" must come before ":id".
                  GoRoute(
                    path: 'new',
                    parentNavigatorKey: _rootNavigatorKey,
                    builder: (context, state) => const CourseFormScreen(),
                  ),
                  GoRoute(
                    path: ':id',
                    parentNavigatorKey: _rootNavigatorKey,
                    builder: (context, state) => CourseDetailScreen(
                      courseId: state.pathParameters['id']!,
                    ),
                    routes: [
                      GoRoute(
                        path: 'edit',
                        parentNavigatorKey: _rootNavigatorKey,
                        builder: (context, state) => CourseFormScreen(
                          courseId: state.pathParameters['id'],
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/student/assignments',
                builder: (context, state) => const AssignmentsScreen(),
                routes: [
                  // "new" must come before ":id".
                  GoRoute(
                    path: 'new',
                    parentNavigatorKey: _rootNavigatorKey,
                    builder: (context, state) => AssignmentFormScreen(
                      initialCourseId: state.uri.queryParameters['course'],
                    ),
                  ),
                  GoRoute(
                    path: ':id',
                    parentNavigatorKey: _rootNavigatorKey,
                    builder: (context, state) => AssignmentDetailScreen(
                      assignmentId: state.pathParameters['id']!,
                    ),
                    routes: [
                      GoRoute(
                        path: 'edit',
                        parentNavigatorKey: _rootNavigatorKey,
                        builder: (context, state) => AssignmentFormScreen(
                          assignmentId: state.pathParameters['id'],
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/student/attendance',
                builder: (context, state) => const AttendanceScreen(),
                routes: [
                  GoRoute(
                    path: 'new',
                    parentNavigatorKey: _rootNavigatorKey,
                    builder: (context, state) => AttendanceFormScreen(
                      initialCourseId: state.uri.queryParameters['course'],
                    ),
                  ),
                  GoRoute(
                    path: 'course/:courseId',
                    parentNavigatorKey: _rootNavigatorKey,
                    builder: (context, state) => CourseAttendanceScreen(
                      courseId: state.pathParameters['courseId']!,
                    ),
                  ),
                  GoRoute(
                    path: 'entry/:id/edit',
                    parentNavigatorKey: _rootNavigatorKey,
                    builder: (context, state) => AttendanceFormScreen(
                      recordId: state.pathParameters['id'],
                    ),
                  ),
                ],
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/student/more',
                builder: (context, state) => const MoreScreen(),
                routes: [
                  GoRoute(
                    path: 'timetable',
                    builder: (context, state) => const TimetableScreen(),
                  ),
                  GoRoute(
                    path: 'exams',
                    builder: (context, state) => const ExamsScreen(),
                  ),
                  GoRoute(
                    path: 'university',
                    builder: (context, state) =>
                        const UniversityCoursesScreen(),
                    routes: [
                      GoRoute(
                        path: ':id',
                        parentNavigatorKey: _rootNavigatorKey,
                        builder: (context, state) =>
                            UniversityCourseDetailScreen(
                              courseId: state.pathParameters['id']!,
                            ),
                        routes: [
                          GoRoute(
                            path: 'assignment/:aid',
                            parentNavigatorKey: _rootNavigatorKey,
                            builder: (context, state) => AssignmentSubmitScreen(
                              courseId: state.pathParameters['id']!,
                              assignmentId: state.pathParameters['aid']!,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                  GoRoute(
                    path: 'gpa',
                    builder: (context, state) => const GpaScreen(),
                    routes: [
                      GoRoute(
                        path: 'previous/new',
                        parentNavigatorKey: _rootNavigatorKey,
                        builder: (context, state) =>
                            const SemesterResultScreen(),
                      ),
                      GoRoute(
                        path: 'previous/:id/edit',
                        parentNavigatorKey: _rootNavigatorKey,
                        builder: (context, state) => SemesterResultScreen(
                          recordId: state.pathParameters['id'],
                        ),
                      ),
                      // "new" must come before ":id/edit".
                      GoRoute(
                        path: 'new',
                        parentNavigatorKey: _rootNavigatorKey,
                        builder: (context, state) => const GradeFormScreen(),
                      ),
                      GoRoute(
                        path: ':id/edit',
                        parentNavigatorKey: _rootNavigatorKey,
                        builder: (context, state) => GradeFormScreen(
                          recordId: state.pathParameters['id'],
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ],
          ),
        ],
      ),

      // ---- Teacher / University Admin ----
      GoRoute(
        path: '/teacher',
        builder: (context, state) => const TeacherHomeScreen(),
        routes: [
          GoRoute(
            path: 'courses',
            builder: (context, state) => const MyCoursesScreen(),
            routes: [
              GoRoute(
                path: ':id',
                builder: (context, state) =>
                    TeacherCourseScreen(courseId: state.pathParameters['id']!),
                routes: [
                  GoRoute(
                    path: 'students',
                    builder: (context, state) =>
                        StudentsScreen(courseId: state.pathParameters['id']!),
                  ),

                  // Added Attendance route
                  GoRoute(
                    path: 'attendance',
                    builder: (context, state) => MarkAttendanceScreen(
                      courseId: state.pathParameters['id']!,
                    ),
                  ),

                  // Added Grades route
                  GoRoute(
                    path: 'grades',
                    builder: (context, state) => EnterGradesScreen(
                      courseId: state.pathParameters['id']!,
                    ),
                  ),
                  GoRoute(
                    path: 'quizzes',
                    builder: (context, state) =>
                        QuizzesScreen(courseId: state.pathParameters['id']!),
                    routes: [
                      GoRoute(
                        path: 'new',
                        builder: (context, state) => QuizFormScreen(
                          courseId: state.pathParameters['id']!,
                        ),
                      ),
                      GoRoute(
                        path: ':qid/edit',
                        builder: (context, state) => QuizFormScreen(
                          courseId: state.pathParameters['id']!,
                          quizId: state.pathParameters['qid'],
                        ),
                      ),
                      GoRoute(
                        path: ':qid/results',
                        builder: (context, state) => QuizResultsScreen(
                          courseId: state.pathParameters['id']!,
                          quizId: state.pathParameters['qid']!,
                        ),
                      ),
                    ],
                  ),
                  GoRoute(
                    path: 'papers',
                    builder: (context, state) =>
                        PapersScreen(courseId: state.pathParameters['id']!),
                  ),
                  GoRoute(
                    path: 'total',
                    builder: (context, state) => CourseTotalsScreen(
                      courseId: state.pathParameters['id']!,
                    ),
                    routes: [
                      GoRoute(
                        path: 'weights',
                        builder: (context, state) => GradingWeightsScreen(
                          courseId: state.pathParameters['id']!,
                        ),
                      ),
                    ],
                  ),

                  GoRoute(
                    path: 'announcements',
                    builder: (context, state) => AnnouncementsScreen(
                      courseId: state.pathParameters['id']!,
                    ),
                  ),
                  GoRoute(
                    path: 'assignments',
                    builder: (context, state) => TeacherAssignmentsScreen(
                      courseId: state.pathParameters['id']!,
                    ),
                    routes: [
                      GoRoute(
                        path: 'new',
                        builder: (context, state) => PublishAssignmentScreen(
                          courseId: state.pathParameters['id']!,
                        ),
                      ),
                      GoRoute(
                        path: ':aid/edit',
                        builder: (context, state) => PublishAssignmentScreen(
                          courseId: state.pathParameters['id']!,
                          assignmentId: state.pathParameters['aid'],
                        ),
                      ),
                      GoRoute(
                        path: ':aid/submissions',
                        builder: (context, state) =>
                            AssignmentSubmissionsScreen(
                              courseId: state.pathParameters['id']!,
                              assignmentId: state.pathParameters['aid']!,
                            ),
                      ),
                    ],
                  ),
                ],
              ),
            ],
          ),
        ],
      ),

      GoRoute(
        path: '/admin',
        builder: (context, state) => const AdminHomeScreen(),
        routes: [
          GoRoute(
            path: 'invites',
            builder: (context, state) => const InvitesScreen(),
          ),
          GoRoute(
            path: 'users',
            builder: (context, state) => const UsersScreen(),
          ),

          // Added Departments route
          GoRoute(
            path: 'departments',
            builder: (context, state) => const DepartmentsScreen(),
            routes: [
              GoRoute(
                path: 'manage',
                builder: (context, state) => const ManageDepartmentsScreen(),
              ),
            ],
          ),

          // Added Semesters route
          GoRoute(
            path: 'semesters',
            builder: (context, state) => const SemestersScreen(),
          ),

          GoRoute(
            path: 'exams',
            builder: (context, state) => const ExamsAdminScreen(),
            routes: [
              GoRoute(
                path: 'new',
                builder: (context, state) => const ExamAdminFormScreen(),
              ),
              GoRoute(
                path: ':id/edit',
                builder: (context, state) =>
                    ExamAdminFormScreen(examId: state.pathParameters['id']),
              ),
            ],
          ),

          GoRoute(
            path: 'courses',
            builder: (context, state) => const CoursesAdminScreen(),
            routes: [
              GoRoute(
                path: 'new',
                builder: (context, state) => const CourseAdminFormScreen(),
              ),
              GoRoute(
                path: ':id/edit',
                builder: (context, state) =>
                    CourseAdminFormScreen(courseId: state.pathParameters['id']),
              ),
            ],
          ),
        ],
      ),

      // ---- Super Admin ----
      GoRoute(
        path: '/super-admin',
        builder: (context, state) => const UniversitiesScreen(),
        routes: [
          GoRoute(
            path: 'universities/new',
            builder: (context, state) => const CreateUniversityScreen(),
          ),

          // Added Platform Stats route
          GoRoute(
            path: 'stats',
            builder: (context, state) => const PlatformStatsScreen(),
          ),

          GoRoute(
            path: 'invites',
            builder: (context, state) => const InvitesScreen(),
          ),
        ],
      ),
    ],
  );
});

CustomTransitionPage<void> _fade(GoRouterState state, Widget child) {
  return CustomTransitionPage<void>(
    key: state.pageKey,
    child: child,
    transitionDuration: const Duration(milliseconds: 350),
    transitionsBuilder: (context, animation, secondaryAnimation, child) {
      return FadeTransition(
        opacity: CurvedAnimation(parent: animation, curve: Curves.easeOut),
        child: child,
      );
    },
  );
}
