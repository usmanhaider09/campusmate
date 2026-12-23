import 'package:flutter/material.dart';
import '../../../core/theme/app_colors.dart';

import '../../../core/theme/app_shadows.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/utils/date_utils.dart';
import '../../../core/utils/next_class.dart';
import '../../../core/utils/timetable_utils.dart';
import '../../../core/widgets/widgets.dart';
import '../../../data/models/course.dart';

/// Seven day pills for one week. The selected day is filled and glows;
/// today has an outline; a dot marks days that have classes.
class WeekStrip extends StatelessWidget {
  const WeekStrip({
    super.key,
    required this.weekStart,
    required this.selected,
    required this.today,
    required this.countFor,
    required this.onSelect,
  });

  final DateTime weekStart;
  final DateTime selected;
  final DateTime today;
  final int Function(DateTime day) countFor;
  final ValueChanged<DateTime> onSelect;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        for (var i = 0; i < 7; i++)
          Expanded(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 3),
              child: _DayPill(
                date: addDays(weekStart, i),
                isSelected: addDays(weekStart, i) == selected,
                isToday: addDays(weekStart, i) == today,
                classCount: countFor(addDays(weekStart, i)),
                onTap: () => onSelect(addDays(weekStart, i)),
              ),
            ),
          ),
      ],
    );
  }
}

class _DayPill extends StatelessWidget {
  const _DayPill({
    required this.date,
    required this.isSelected,
    required this.isToday,
    required this.classCount,
    required this.onTap,
  });

  final DateTime date;
  final bool isSelected;
  final bool isToday;
  final int classCount;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final textColor = isSelected ? scheme.onPrimary : scheme.onSurface;

    return Semantics(
      button: true,
      selected: isSelected,
      label:
          '${weekdayName(date.weekday)} ${date.day}${isToday ? ', today' : ''}, ${classCount == 0 ? 'no classes' : '$classCount ${classCount == 1 ? 'class' : 'classes'}'}',
      excludeSemantics: true,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 220),
          curve: Curves.easeOutCubic,
          padding: const EdgeInsets.symmetric(vertical: 10),
          decoration: BoxDecoration(
            color: isSelected ? scheme.primary : scheme.surface,
            borderRadius: BorderRadius.circular(AppRadius.md + 2),
            border: Border.all(
              color: isSelected
                  ? scheme.primary
                  : isToday
                  ? scheme.primary
                  : scheme.outline,
              width: isToday && !isSelected ? 1.6 : 1,
            ),
            boxShadow: isSelected
                ? AppShadows.glow(scheme.primary, alpha: 0.30)
                : null,
          ),
          child: Column(
            children: [
              Text(
                Course.dayShort[date.weekday - 1],
                style: theme.textTheme.labelSmall?.copyWith(
                  color: isSelected
                      ? scheme.onPrimary.withValues(alpha: 0.8)
                      : scheme.onSurfaceVariant,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                '${date.day}',
                style: theme.textTheme.titleMedium?.copyWith(color: textColor),
              ),
              const SizedBox(height: 4),
              Container(
                height: 6,
                width: 6,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: classCount == 0
                      ? Colors.transparent
                      : (isSelected ? scheme.onPrimary : scheme.primary),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// One class in the day list.
class ClassTile extends StatelessWidget {
  const ClassTile({
    super.key,
    required this.slot,
    required this.now,
    required this.isToday,
    required this.isNext,
    required this.overlapsWith,
    required this.onTap,
  });

  final ClassSlot slot;
  final DateTime now;
  final bool isToday;
  final bool isNext;

  /// Codes of classes that overlap this one ("" = no conflict).
  final String overlapsWith;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final course = slot.course;

    final ended = isToday && slot.hasEnded(now);
    final ongoing = isToday && slot.isOngoing(now);
    final minutes = slot.end.difference(slot.start).inMinutes;
    final minsLeft = slot.end.difference(now).inMinutes;

    Widget? badge;
    if (ended) {
      badge = const StatusBadge(
        label: 'Done',
        tone: BadgeTone.neutral,
        icon: Icons.check,
      );
    } else if (ongoing) {
      badge = const StatusBadge(
        label: 'Now',
        tone: BadgeTone.success,
        icon: Icons.play_arrow_rounded,
      );
    } else if (isNext) {
      badge = StatusBadge(
        label: 'Up next · ${untilLabel(slot, now)}',
        tone: BadgeTone.info,
        icon: Icons.schedule,
      );
    }

    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SizedBox(
            width: 54,
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text(course.startTime ?? '', style: theme.textTheme.titleSmall),
                const SizedBox(height: 2),
                Text(course.endTime ?? '', style: theme.textTheme.labelSmall),
              ],
            ),
          ),
          const SizedBox(width: 6),
          Expanded(
            child: Opacity(
              opacity: ended ? 0.6 : 1,
              child: AppCard(
                padding: EdgeInsets.zero,
                onTap: onTap,
                child: IntrinsicHeight(
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Container(width: 5, color: course.color),
                      Expanded(
                        child: Padding(
                          padding: const EdgeInsets.all(14),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Expanded(
                                    child: Text(
                                      course.name,
                                      maxLines: 2,
                                      overflow: TextOverflow.ellipsis,
                                      style: theme.textTheme.titleSmall
                                          ?.copyWith(fontSize: 15),
                                    ),
                                  ),
                                  if (badge != null) ...[
                                    const SizedBox(width: 8),
                                    badge,
                                  ],
                                ],
                              ),
                              const SizedBox(height: 2),
                              Text(
                                '${course.code.toUpperCase()} · ${formatDuration(minutes)}',
                                style: theme.textTheme.labelMedium,
                              ),
                              const SizedBox(height: 8),
                              Wrap(
                                spacing: 14,
                                runSpacing: 4,
                                children: [
                                  if (course.teacher.isNotEmpty)
                                    _Meta(
                                      icon: Icons.person_outline,
                                      text: course.teacher,
                                    ),
                                  if (course.room.isNotEmpty)
                                    _Meta(
                                      icon: Icons.meeting_room_outlined,
                                      text: course.room,
                                    ),
                                ],
                              ),
                              if (ongoing) ...[
                                const SizedBox(height: 10),
                                ClipRRect(
                                  borderRadius: BorderRadius.circular(6),
                                  child: LinearProgressIndicator(
                                    value: slot.progress(now),
                                    minHeight: 6,
                                    color: scheme.primary,
                                    backgroundColor: scheme.outline.withValues(
                                      alpha: 0.5,
                                    ),
                                  ),
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  minsLeft <= 1
                                      ? 'Ending now'
                                      : '$minsLeft min left',
                                  style: theme.textTheme.labelSmall,
                                ),
                              ],
                              if (overlapsWith.isNotEmpty) ...[
                                const SizedBox(height: 10),
                                StatusBadge(
                                  label: 'Overlaps with $overlapsWith',
                                  tone: BadgeTone.danger,
                                  icon: Icons.warning_amber_rounded,
                                ),
                              ],
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _Meta extends StatelessWidget {
  const _Meta({required this.icon, required this.text});

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 16, color: theme.colorScheme.onSurfaceVariant),
        const SizedBox(width: 6),
        Flexible(
          child: Text(
            text,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: theme.textTheme.bodySmall,
          ),
        ),
      ],
    );
  }
}

/// "1h 45m free" between two classes.
class BreakRow extends StatelessWidget {
  const BreakRow({super.key, required this.minutes});

  final int minutes;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final color = theme.colorScheme.onSurfaceVariant;
    return Padding(
      padding: const EdgeInsets.only(left: 60),
      child: Row(
        children: [
          Icon(Icons.hourglass_empty, size: 14, color: color),
          const SizedBox(width: 6),
          Text(
            '${formatDuration(minutes)} free',
            style: theme.textTheme.labelMedium,
          ),
          const SizedBox(width: 10),
          Expanded(child: Divider(color: theme.colorScheme.outline, height: 1)),
        ],
      ),
    );
  }
}

/// A warning listing classes that overlap.
class ConflictBanner extends StatelessWidget {
  const ConflictBanner({super.key, required this.conflicts});

  final List<ScheduleConflict> conflicts;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
      final color = StatusColors.warning(context);
    final n = conflicts.length;

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(AppRadius.md + 2),
        border: Border.all(color: color.withValues(alpha: 0.5)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(Icons.warning_amber_rounded, color: color),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  n == 1 ? '1 class clash' : '$n class clashes',
                  style: theme.textTheme.titleSmall?.copyWith(color: color),
                ),
                const SizedBox(height: 4),
                for (final c in conflicts.take(3))
                  Text(
                    '${c.a.code.toUpperCase()} and ${c.b.code.toUpperCase()} overlap on ${weekdayName(c.weekday)}',
                    style: theme.textTheme.bodySmall,
                  ),
                if (n > 3)
                  Text('and ${n - 3} more', style: theme.textTheme.bodySmall),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
