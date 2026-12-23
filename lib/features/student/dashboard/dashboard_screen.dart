import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../courses/schedule_providers.dart';
import '../attendance/attendance_providers.dart';
import '../attendance/attendance_sections.dart';
import '../assignments/assignment_providers.dart';
import '../gpa/gpa_providers.dart';
import '../tab_reselect_provider.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_shadows.dart';
import '../../../core/theme/hero_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/utils/date_utils.dart';
import '../../../core/utils/next_class.dart';
import '../../../core/widgets/widgets.dart';
import '../../auth/auth_controller.dart';
import '../../shared/user_avatar.dart';
import '../../../data/models/course.dart';
import '../courses/course_providers.dart';
import 'upcoming_deadlines.dart';
import '../gpa/gpa_sections.dart';
import '../../notifications/notification_bell.dart';
import '../../notifications/official_reminder_sync_provider.dart';

class DashboardScreen extends ConsumerStatefulWidget {
  const DashboardScreen({super.key});

  @override
  ConsumerState<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends ConsumerState<DashboardScreen> {
  Timer? _timer;
  DateTime _now = DateTime.now();
  final _scroll = ScrollController();
  final _refreshKey = GlobalKey<RefreshIndicatorState>();

  @override
  void initState() {
    super.initState();

    // Keeps "in 19 min" and the greeting fresh while the app is open.
    _timer = Timer.periodic(const Duration(seconds: 30), (_) {
      if (mounted) setState(() => _now = DateTime.now());
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    _scroll.dispose();
    super.dispose();
  }

  /// Re-subscribes to the live data and refreshes the clock.
  /// Used by pull-to-refresh and by tapping the Home tab again.
  Future<void> _refresh() async {
    ref.invalidate(coursesProvider);
    ref.invalidate(assignmentsProvider);
    ref.invalidate(attendanceProvider);
    ref.invalidate(gradesProvider);

    if (mounted) setState(() => _now = DateTime.now());

    try {
      await Future.wait<Object?>([
        ref.read(coursesProvider.future),
        ref.read(assignmentsProvider.future),
        ref.read(attendanceProvider.future),
        ref.read(gradesProvider.future),
        // Keeps the spinner visible long enough to be noticed.
        Future<void>.delayed(const Duration(milliseconds: 600)),
      ]).timeout(const Duration(seconds: 8));
    } catch (_) {
      // Offline or slow: keep showing what is already on screen.
    }
  }

  /// Home tab tapped while already on Home: scroll up, then refresh.
  Future<void> _scrollTopAndRefresh() async {
    if (_scroll.hasClients && _scroll.offset > 8) {
      await _scroll.animateTo(
        0,
        duration: const Duration(milliseconds: 450),
        curve: Curves.easeOutCubic,
      );
    }

    if (!mounted) return;
    await _refreshKey.currentState?.show();
  }

  @override
  Widget build(BuildContext context) {
    ref.watch(officialReminderSyncProvider);
    final user = ref.watch(authControllerProvider).user;
    final semester = ref.watch(selectedSemesterProvider);
    final coursesAsync = ref.watch(scheduleCoursesProvider);

    final fullName = (user?.name ?? '').trim();
    final firstName = fullName.isEmpty ? 'there' : fullName.split(' ').first;

    // While refreshing, the provider is loading but still holds its
    // previous value, so the screen keeps showing it (no flicker).
    final List<Widget> sections;

    if (coursesAsync.hasValue) {
      sections = _sections(
        context,
        coursesAsync.value!.where((c) => c.semester == semester).toList(),
      );
    } else if (coursesAsync.hasError) {
      sections = [
        Padding(
          padding: const EdgeInsets.only(top: 40),
          child: EmptyState(
            icon: Icons.cloud_off_outlined,
            title: "Couldn't load your semester",
            message: 'Check your connection and try again.',
            actionLabel: 'Try again',
            onAction: () => ref.invalidate(coursesProvider),
          ),
        ),
      ];
    } else {
      sections = [
        const Padding(
          padding: EdgeInsets.only(top: 80),
          child: LoadingIndicator(),
        ),
      ];
    }

    // Tapping the Home tab again: scroll to the top and refresh.
    ref.listen(tabReselectProvider, (previous, next) {
      if (next.index == 0) _scrollTopAndRefresh();
    });

    return Scaffold(
      body: SafeArea(
        child: RefreshIndicator(
          key: _refreshKey,
          onRefresh: _refresh,
          color: Theme.of(context).colorScheme.primary,
          backgroundColor: Theme.of(context).colorScheme.surface,
          child: ListView(
            controller: _scroll,
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.md + 4,
              AppSpacing.md,
              AppSpacing.md + 4,
              AppSpacing.lg,
            ),
            children: [
              Reveal(
                child: _Header(
                  greeting: greetingFor(_now),
                  name: firstName,
                  dateLine: '${formatLongDate(_now)} · $semester',
                  initial: firstName.isEmpty ? '?' : firstName[0].toUpperCase(),
                  onAvatarTap: () => context.push('/student/profile'),
                ),
              ),
              const SizedBox(height: AppSpacing.lg - 4),
              ...sections,
            ],
          ),
        ),
      ),
    );
  }

  List<Widget> _sections(BuildContext context, List<Course> courses) {
    final today = classesOn(courses, _now);
    final next = nextClass(courses, _now);
    final credits = courses.fold<int>(0, (sum, c) => sum + c.creditHours);

    return staggered(
      [
        _UpNextCard(
          slot: next,
          now: _now,
          hasCourses: courses.isNotEmpty,
          onAddCourse: () => context.push('/student/courses/new'),
          onOpenCourses: () => context.go('/student/courses'),
        ),
        if (courses.isNotEmpty)
          Row(
            children: [
              Expanded(
                child: _StatTile(
                  icon: Icons.menu_book_outlined,
                  value: '${courses.length}',
                  label: 'Courses',
                  tint: AppTints.sky,
                ),
              ),
              const SizedBox(width: AppSpacing.md - 4),
              Expanded(
                child: _StatTile(
                  icon: Icons.stars_outlined,
                  value: '$credits',
                  label: 'Credit hours',
                  tint: AppTints.lavender,
                ),
              ),
              const SizedBox(width: AppSpacing.md - 4),
              Expanded(
                child: _StatTile(
                  icon: Icons.today_outlined,
                  value: '${today.length}',
                  label: 'Classes today',
                  tint: AppTints.butter,
                ),
              ),
            ],
          ),
        _TodaySection(slots: today, now: _now),
        const UpcomingDeadlinesSection(),
        const AttendanceOverviewSection(),
        const GpaOverviewSection(),
        Row(
          children: [
            Expanded(
              child: _ActionTile(
                icon: Icons.add_circle_outline,
                label: 'Add course',
                filled: true,
                onTap: () => context.push('/student/courses/new'),
              ),
            ),
            const SizedBox(width: AppSpacing.md - 4),
            Expanded(
              child: _ActionTile(
                icon: Icons.menu_book_outlined,
                label: 'My courses',
                onTap: () => context.go('/student/courses'),
              ),
            ),
          ],
        ),
      ],
      startMs: 120,
      stepMs: 80,
      gap: AppSpacing.lg - 4,
    );
  }
}

class _Header extends StatelessWidget {
  const _Header({
    required this.greeting,
    required this.name,
    required this.dateLine,
    required this.initial,
    required this.onAvatarTap,
  });

  final String greeting;
  final String name;
  final String dateLine;
  final String initial;
  final VoidCallback onAvatarTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;

    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                '$greeting,',
                style: theme.textTheme.bodyLarge?.copyWith(
                  color: scheme.onSurfaceVariant,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                name,
                style: theme.textTheme.headlineMedium,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
              const SizedBox(height: 6),
              Text(dateLine, style: theme.textTheme.labelMedium),
            ],
          ),
        ),
        const SizedBox(width: AppSpacing.sm),
        const NotificationBell(),
        const SizedBox(width: AppSpacing.sm),
        Semantics(
          button: true,
          label: 'Open profile',
          excludeSemantics: true,
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: onAvatarTap,
            // Same 52 box and 46 circle as the bell, so they line up.
            child: SizedBox(
              height: 52,
              width: 52,
              child: Center(
                child: UserAvatar(
                  initial: initial,
                  size: 46,
                  color: scheme.primary,
                  onColor: scheme.onPrimary,
                  textStyle: theme.textTheme.titleMedium,
                  shadows: AppShadows.glow(scheme.primary, alpha: 0.25),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

// Updated Up Next Card using HeroColors.

class _UpNextCard extends StatelessWidget {
  const _UpNextCard({
    required this.slot,
    required this.now,
    required this.hasCourses,
    required this.onAddCourse,
    required this.onOpenCourses,
  });

  final ClassSlot? slot;
  final DateTime now;
  final bool hasCourses;
  final VoidCallback onAddCourse;
  final VoidCallback onOpenCourses;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final hero = HeroColors.of(context);
    final s = slot;

    if (s == null) {
      final title = hasCourses
          ? 'No classes scheduled yet'
          : "Let's set up your semester";
      final body = hasCourses
          ? 'Add class days and times to your courses and your timetable will appear here.'
          : 'Add your first course to see your classes, deadlines and progress in one place.';

      return _HeroShell(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'GETTING STARTED',
              style: theme.textTheme.labelSmall?.copyWith(
                color: hero.muted,
                letterSpacing: 1.2,
              ),
            ),
            const SizedBox(height: AppSpacing.sm),
            Text(
              title,
              style: theme.textTheme.headlineSmall?.copyWith(color: hero.ink),
            ),
            const SizedBox(height: AppSpacing.sm),
            Text(
              body,
              style: theme.textTheme.bodyMedium?.copyWith(color: hero.muted),
            ),
            const SizedBox(height: AppSpacing.md + 4),
            FilledButton.icon(
              onPressed: hasCourses ? onOpenCourses : onAddCourse,
              icon: Icon(hasCourses ? Icons.edit_calendar : Icons.add),
              label: Text(
                hasCourses ? 'Add class times' : 'Add your first course',
              ),
              style: FilledButton.styleFrom(
                backgroundColor: hero.accent,
                foregroundColor: hero.onAccent,
              ),
            ),
          ],
        ),
      );
    }

    final ongoing = s.isOngoing(now);
    final course = s.course;
    final minsLeft = s.end.difference(now).inMinutes;

    return _HeroShell(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              // A small dot keeps the course's own colour.
              Container(
                height: 10,
                width: 10,
                margin: const EdgeInsets.only(right: 8),
                decoration: BoxDecoration(
                  color: course.color,
                  shape: BoxShape.circle,
                  border: Border.all(color: hero.ink, width: 1.5),
                ),
              ),
              Text(
                ongoing ? 'HAPPENING NOW' : 'UP NEXT',
                style: theme.textTheme.labelSmall?.copyWith(
                  color: hero.muted,
                  letterSpacing: 1.2,
                ),
              ),
              const Spacer(),
              if (!ongoing) _GlassPill(text: untilLabel(s, now)),
            ],
          ),
          const SizedBox(height: AppSpacing.md - 4),
          Text(
            course.name,
            style: theme.textTheme.headlineSmall?.copyWith(color: hero.ink),
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
          ),
          if (course.teacher.isNotEmpty) ...[
            const SizedBox(height: 4),
            Text(
              course.teacher,
              style: theme.textTheme.bodyMedium?.copyWith(color: hero.muted),
            ),
          ],
          const SizedBox(height: AppSpacing.md),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              _GlassPill(icon: Icons.schedule, text: course.timeLabel),
              if (course.room.isNotEmpty)
                _GlassPill(
                  icon: Icons.meeting_room_outlined,
                  text: course.room,
                ),
            ],
          ),
          if (ongoing) ...[
            const SizedBox(height: AppSpacing.md),
            ClipRRect(
              borderRadius: BorderRadius.circular(6),
              child: LinearProgressIndicator(
                value: s.progress(now),
                minHeight: 6,
                color: hero.accent,
                backgroundColor: hero.track,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              minsLeft <= 1 ? 'Ending now' : '$minsLeft min left',
              style: theme.textTheme.labelMedium?.copyWith(color: hero.muted),
            ),
          ],
        ],
      ),
    );
  }
}

class _HeroShell extends StatelessWidget {
  const _HeroShell({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final hero = HeroColors.of(context);

    return AppCard(
      color: hero.background,
      radius: 28,
      padding: const EdgeInsets.all(AppSpacing.lg - 2),
      child: Stack(
        children: [
          Positioned(
            right: -40,
            top: -50,
            child: Container(
              height: 160,
              width: 160,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: hero.circle,
              ),
            ),
          ),
          Positioned(
            right: 40,
            bottom: -60,
            child: Container(
              height: 110,
              width: 110,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: hero.circle.withValues(alpha: 0.12),
              ),
            ),
          ),
          SizedBox(width: double.infinity, child: child),
        ],
      ),
    );
  }
}

class _GlassPill extends StatelessWidget {
  const _GlassPill({required this.text, this.icon});

  final String text;
  final IconData? icon;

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
          if (icon != null) ...[
            Icon(icon, size: 15, color: hero.ink),
            const SizedBox(width: 6),
          ],
          Text(
            text,
            style: Theme.of(context).textTheme.labelMedium
                ?.copyWith(color: hero.ink, fontWeight: FontWeight.w700),
          ),
        ],
      ),
    );
  }
}

class _StatTile extends StatelessWidget {
  const _StatTile({
    required this.icon,
    required this.value,
    required this.label,
    required this.tint,
  });

  final IconData icon;
  final String value;
  final String label;
  final AppTint tint;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return AppCard(
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            height: 36,
            width: 36,
            decoration: BoxDecoration(
              color: tint.background(context),
              shape: BoxShape.circle,
            ),
            child: Icon(icon, size: 19, color: tint.ink(context)),
          ),
          const SizedBox(height: 12),
          Text(value, style: theme.textTheme.headlineSmall),
          const SizedBox(height: 2),
          Text(
            label,
            style: theme.textTheme.bodySmall,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ],
      ),
    );
  }
}

class _TodaySection extends StatelessWidget {
  const _TodaySection({required this.slots, required this.now});

  final List<ClassSlot> slots;
  final DateTime now;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SectionHeader(
          title: "Today's schedule",
          actionLabel: 'Timetable',
          onAction: () => context.go('/student/more/timetable'),
        ),
        const SizedBox(height: AppSpacing.sm),
        if (slots.isEmpty)
          AppCard(
            padding: const EdgeInsets.all(AppSpacing.lg - 4),
            child: Row(
              children: [
                Container(
                  height: 48,
                  width: 48,
                  decoration: BoxDecoration(
                    color: AppTints.butter.background(context),
                    shape: BoxShape.circle,
                  ),
                  child: Icon(
                    Icons.wb_sunny_outlined,
                    color: AppTints.butter.ink(context),
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'No classes today',
                        style: theme.textTheme.titleSmall,
                      ),
                      const SizedBox(height: 2),
                      Text(
                        'A little breathing room. Use it to get ahead.',
                        style: theme.textTheme.bodySmall,
                      ),
                    ],
                  ),
                ),
              ],
            ),
          )
        else
          for (var i = 0; i < slots.length; i++) ...[
            if (i > 0) const SizedBox(height: 10),
            _ScheduleTile(slot: slots[i], now: now),
          ],
      ],
    );
  }
}

class _ScheduleTile extends StatelessWidget {
  const _ScheduleTile({required this.slot, required this.now});

  final ClassSlot slot;
  final DateTime now;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final course = slot.course;

    final StatusBadge badge;

    if (slot.hasEnded(now)) {
      badge = const StatusBadge(
        label: 'Done',
        icon: Icons.check,
        tone: BadgeTone.neutral,
      );
    } else if (slot.isOngoing(now)) {
      badge = const StatusBadge(
        label: 'Now',
        icon: Icons.play_arrow_rounded,
        tone: BadgeTone.success,
      );
    } else {
      badge = const StatusBadge(
        label: 'Later',
        icon: Icons.schedule,
        tone: BadgeTone.info,
      );
    }

    final detail = [
      if (course.room.isNotEmpty) course.room,
      if (course.teacher.isNotEmpty) course.teacher,
    ].join(' · ');

    return AppCard(
      padding: EdgeInsets.zero,
      child: IntrinsicHeight(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SizedBox(
              width: 68,
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Text(
                    course.startTime ?? '',
                    style: theme.textTheme.titleSmall,
                  ),
                  Text(course.endTime ?? '', style: theme.textTheme.labelSmall),
                ],
              ),
            ),
            Container(
              width: 4,
              margin: const EdgeInsets.symmetric(vertical: 12),
              decoration: BoxDecoration(
                color: course.color,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 14,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      course.name,
                      style: theme.textTheme.titleSmall,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    if (detail.isNotEmpty) ...[
                      const SizedBox(height: 2),
                      Text(
                        detail,
                        style: theme.textTheme.bodySmall,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                  ],
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.only(right: 12),
              child: Center(child: badge),
            ),
          ],
        ),
      ),
    );
  }
}

class _ActionTile extends StatelessWidget {
  const _ActionTile({
    required this.icon,
    required this.label,
    required this.onTap,
    this.filled = false,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final bool filled;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final fg = filled ? scheme.onPrimary : scheme.onSurface;

    return AppCard(
      color: filled ? scheme.primary : null,
      onTap: onTap,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 18),
      child: Row(
        children: [
          Icon(icon, color: filled ? scheme.onPrimary : scheme.primary),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              label,
              style: theme.textTheme.labelLarge?.copyWith(color: fg),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
        ],
      ),
    );
  }
}
