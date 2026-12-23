import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/theme/app_shadows.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/theme/hero_colors.dart';
import '../../core/utils/attendance_calculator.dart';
import '../../core/utils/gpa_calculator.dart';
import '../../core/utils/grading_scales.dart';
import '../../core/widgets/widgets.dart';
import '../../data/models/attendance_record.dart';
import '../../data/models/course.dart';
import '../../data/models/grade_record.dart';
import '../auth/auth_controller.dart';
import '../shared/user_avatar.dart';
import '../student/attendance/attendance_providers.dart';
import '../student/attendance/attendance_widgets.dart';
import '../student/courses/course_providers.dart';
import '../student/gpa/gpa_providers.dart';
import 'change_photo_sheet.dart';
import 'settings_providers.dart';

class ProfileScreen extends ConsumerWidget {
  const ProfileScreen({super.key});

  Future<void> _signOut(BuildContext context, WidgetRef ref) async {
    final ok = await showConfirmDialog(
      context,
      title: 'Sign out of CampusMate?',
      message: 'You can sign back in at any time.',
      confirmLabel: 'Sign out',
    );
    if (ok) await ref.read(authControllerProvider.notifier).signOut();
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final hero = HeroColors.of(context);
    final user = ref.watch(authControllerProvider).user;
    if (user == null) return const Scaffold(body: SizedBox.shrink());

    final semester = ref.watch(selectedSemesterProvider);
    final threshold = ref.watch(attendanceThresholdProvider);
    final scale = ref.watch(gradingScaleProvider);
    final university = ref.watch(myUniversityProvider);
    final records =
        ref.watch(attendanceProvider).value ?? const <AttendanceRecord>[];
    final grades = ref.watch(gradesProvider).value ?? const <GradeRecord>[];
    final courses = (ref.watch(coursesProvider).value ?? const <Course>[])
        .where((c) => c.semester == semester)
        .toList();

    final credits = courses.fold<int>(0, (sum, c) => sum + c.creditHours);
    var overall = AttendanceSummary(thresholdPercent: threshold);
    for (final c in courses) {
      overall =
          overall +
          AttendanceSummary.fromRecords(
            records.where((r) => r.courseId == c.id),
            threshold,
          );
    }
    final semGpa = calculateGpa(
      grades.where((g) => g.semester == semester),
      scale,
    );
    final cumGpa = calculateGpa(grades, scale);

    final name = user.name.trim().isEmpty ? 'Student' : user.name.trim();
    final universityName = university.value?.name;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Profile'),
        actions: [
          IconButton(
            tooltip: 'Edit profile',
            icon: const Icon(Icons.edit_outlined),
            onPressed: () => context.push('/student/profile/edit'),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(AppSpacing.md),
        children: staggered(
          [
            AppCard(
              color: hero.background,
              radius: 28,
              padding: const EdgeInsets.all(AppSpacing.lg),
              child: Stack(
                children: [
                  Positioned(
                    right: -50,
                    top: -60,
                    child: Container(
                      height: 170,
                      width: 170,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: hero.circle,
                      ),
                    ),
                  ),
                  SizedBox(
                    width: double.infinity,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Semantics(
                          button: true,
                          label: 'Change profile picture',
                          child: GestureDetector(
                            onTap: () => showChangePhotoSheet(context, ref),
                            child: Stack(
                              children: [
                                UserAvatar(
                                  initial: name[0].toUpperCase(),
                                  size: 72,
                                  color: hero.accent,
                                  onColor: hero.onAccent,
                                  textStyle: theme.textTheme.headlineMedium,
                                  shadows: AppShadows.glow(
                                    Colors.black,
                                    alpha: 0.25,
                                  ),
                                ),
                                Positioned(
                                  right: 0,
                                  bottom: 0,
                                  child: Container(
                                    height: 26,
                                    width: 26,
                                    decoration: BoxDecoration(
                                      shape: BoxShape.circle,
                                      color: hero.soft,
                                    ),
                                    child: Icon(
                                      Icons.photo_camera_outlined,
                                      size: 15,
                                      color: hero.ink,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                        const SizedBox(height: AppSpacing.md),
                        Text(
                          name,
                          style: theme.textTheme.headlineSmall?.copyWith(
                            color: hero.ink,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          user.email,
                          style: theme.textTheme.bodyMedium?.copyWith(
                            color: hero.muted,
                          ),
                        ),
                        const SizedBox(height: AppSpacing.md),
                        Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          children: [
                            _GlassPill(
                              icon: Icons.verified_user_outlined,
                              text: user.role.label,
                            ),
                            if (universityName != null)
                              _GlassPill(
                                icon: Icons.account_balance_outlined,
                                text: universityName,
                              ),
                            if (user.batch.isNotEmpty)
                              _GlassPill(
                                icon: Icons.groups_outlined,
                                text: user.batch,
                              ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            Row(
              children: [
                Expanded(
                  child: _Stat(
                    value: '${courses.length}',
                    label: 'Courses',
                    icon: Icons.menu_book_outlined,
                  ),
                ),
                const SizedBox(width: AppSpacing.md - 4),
                Expanded(
                  child: _Stat(
                    value: '$credits',
                    label: 'Credits',
                    icon: Icons.stars_outlined,
                  ),
                ),
                const SizedBox(width: AppSpacing.md - 4),
                Expanded(
                  child: _Stat(
                    value: formatPercent(overall.percentage),
                    label: 'Attendance',
                    icon: Icons.fact_check_outlined,
                  ),
                ),
              ],
            ),
            if (cumGpa.hasGpa)
              AppCard(
                padding: const EdgeInsets.all(AppSpacing.md + 2),
                onTap: () => context.go('/student/more/gpa'),
                child: Row(
                  children: [
                    Container(
                      height: 46,
                      width: 46,
                      decoration: BoxDecoration(
                        color: scheme.primary.withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: Icon(
                        Icons.calculate_outlined,
                        color: scheme.primary,
                      ),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('GPA & CGPA', style: theme.textTheme.titleSmall),
                          Text(
                            'Semester ${formatGpa(semGpa.gpa)} · Cumulative ${formatGpa(cumGpa.gpa)}',
                            style: theme.textTheme.bodyMedium,
                          ),
                          Text(
                            'Planning estimate, not official.',
                            style: theme.textTheme.labelSmall,
                          ),
                        ],
                      ),
                    ),
                    Icon(Icons.chevron_right, color: scheme.onSurfaceVariant),
                  ],
                ),
              ),
            AppCard(
              padding: const EdgeInsets.all(AppSpacing.md + 4),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text('Details', style: theme.textTheme.titleMedium),
                  const SizedBox(height: AppSpacing.md),
                  _InfoRow(
                    icon: Icons.account_balance_outlined,
                    label: 'University',
                    value: universityName ?? 'Not available',
                  ),
                  const SizedBox(height: AppSpacing.md - 4),
                  _InfoRow(
                    icon: Icons.school_outlined,
                    label: 'Department',
                    value: user.department.isEmpty
                        ? 'Not added'
                        : user.department,
                  ),
                  const SizedBox(height: AppSpacing.md - 4),
                  _InfoRow(
                    icon: Icons.groups_outlined,
                    label: 'Batch',
                    value: user.batch.isEmpty ? 'Not added' : user.batch,
                  ),
                  const SizedBox(height: AppSpacing.md - 4),
                  _InfoRow(
                    icon: Icons.badge_outlined,
                    label: 'Student ID',
                    value: user.studentId.isEmpty
                        ? 'Not added'
                        : user.studentId,
                  ),
                  const SizedBox(height: AppSpacing.md - 4),
                  _InfoRow(
                    icon: Icons.calendar_month_outlined,
                    label: 'Semester',
                    value: semester,
                  ),
                ],
              ),
            ),
            AppButton(
              label: 'Edit profile',
              icon: Icons.edit_outlined,
              onPressed: () => context.push('/student/profile/edit'),
            ),
            AppButton(
              label: 'Settings',
              icon: Icons.settings_outlined,
              variant: AppButtonVariant.secondary,
              onPressed: () => context.push('/student/settings'),
            ),
            AppButton(
              label: 'Sign out',
              variant: AppButtonVariant.text,
              onPressed: () => _signOut(context, ref),
            ),
          ],
          startMs: 40,
          stepMs: 60,
          gap: AppSpacing.md,
        ),
      ),
    );
  }
}

class _GlassPill extends StatelessWidget {
  const _GlassPill({required this.text, required this.icon});

  final String text;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    final hero = HeroColors.of(context);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
      decoration: BoxDecoration(
        color: hero.soft,
        borderRadius: BorderRadius.circular(AppRadius.pill),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 15, color: hero.ink),
          const SizedBox(width: 6),
          Flexible(
            child: Text(
              text,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: Theme.of(context).textTheme.labelMedium
                  ?.copyWith(color: hero.ink, fontWeight: FontWeight.w700),
            ),
          ),
        ],
      ),
    );
  }
}

class _Stat extends StatelessWidget {
  const _Stat({required this.value, required this.label, required this.icon});

  final String value;
  final String label;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return AppCard(
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            height: 34,
            width: 34,
            decoration: BoxDecoration(
              color: scheme.primary.withValues(alpha: 0.12),
              shape: BoxShape.circle,
            ),
            child: Icon(icon, size: 18, color: scheme.primary),
          ),
          const SizedBox(height: 10),
          Text(value, style: theme.textTheme.headlineSmall),
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: theme.textTheme.bodySmall,
          ),
        ],
      ),
    );
  }
}

class _InfoRow extends StatelessWidget {
  const _InfoRow({
    required this.icon,
    required this.label,
    required this.value,
  });

  final IconData icon;
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Row(
      children: [
        Icon(icon, size: 20, color: theme.colorScheme.onSurfaceVariant),
        const SizedBox(width: 12),
        Text(label, style: theme.textTheme.bodyMedium),
        const SizedBox(width: 12),
        Expanded(
          child: Text(
            value,
            textAlign: TextAlign.end,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: theme.textTheme.titleSmall,
          ),
        ),
      ],
    );
  }
}
