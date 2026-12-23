import 'package:flutter/material.dart';

import '../../../core/utils/color_utils.dart';
import '../../../core/utils/next_class.dart';
import '../../../core/utils/timetable_utils.dart';
import '../../../data/models/course.dart';

/// The whole week as a grid of coloured blocks.
/// Overlapping classes sit side by side with a red outline.
class WeekGrid extends StatelessWidget {
  const WeekGrid({
    super.key,
    required this.courses,
    required this.weekStart,
    required this.now,
    required this.onCourseTap,
    required this.onDayTap,
  });

  final List<Course> courses;
  final DateTime weekStart;
  final DateTime now;
  final ValueChanged<Course> onCourseTap;
  final ValueChanged<DateTime> onDayTap;

  static const double _hourHeight = 60;
  static const double _timeWidth = 44;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;

    final hasSaturday = courses.any((c) => c.days.contains(6));
    final hasSunday = courses.any((c) => c.days.contains(7));
    final weekdays = [1, 2, 3, 4, 5, if (hasSaturday) 6, if (hasSunday) 7];

    var earliest = 8 * 60;
    var latest = 17 * 60;
    for (final c in courses) {
      final s = c.startMinutes;
      final e = c.endMinutes;
      if (s == null || e == null) continue;
      if (s < earliest) earliest = s;
      if (e > latest) latest = e;
    }
    final startHour = earliest ~/ 60;
    var endHour = (latest + 59) ~/ 60;
    if (endHour > 24) endHour = 24;
    if (endHour <= startHour) endHour = startHour + 1;
    final hours = endHour - startHour;
    final totalHeight = hours * _hourHeight;

    final today = dateOnly(now);
    final thisWeek = mondayOf(today) == weekStart;
    final todayIndex = thisWeek ? weekdays.indexOf(today.weekday) : -1;

    return LayoutBuilder(
      builder: (context, constraints) {
        final colWidth = (constraints.maxWidth - _timeWidth) / weekdays.length;

        final children = <Widget>[];

        // Hour lines and labels.
        for (var h = 0; h <= hours; h++) {
          final top = h * _hourHeight;
          children.add(
            Positioned(
              top: top,
              left: _timeWidth,
              right: 0,
              child: Container(
                height: 1,
                color: scheme.outline.withValues(alpha: 0.5),
              ),
            ),
          );
          children.add(
            Positioned(
              top: h == 0 ? 0 : top - 7,
              left: 0,
              width: _timeWidth - 6,
              child: Text(
                '${(startHour + h).toString().padLeft(2, '0')}:00',
                textAlign: TextAlign.end,
                style: theme.textTheme.labelSmall,
              ),
            ),
          );
        }

        // Highlight today's column.
        if (todayIndex != -1) {
          children.add(
            Positioned(
              top: 0,
              left: _timeWidth + todayIndex * colWidth,
              width: colWidth,
              height: totalHeight,
              child: Container(color: scheme.primary.withValues(alpha: 0.06)),
            ),
          );
        }

        // Class blocks.
        for (var di = 0; di < weekdays.length; di++) {
          final date = addDays(weekStart, weekdays[di] - 1);
          final slots = classesOn(courses, date);
          final lanes = layoutLanes(slots);
          final flags = overlapFlags(slots);

          for (var i = 0; i < slots.length; i++) {
            final slot = slots[i];
            final startMin = slot.course.startMinutes!;
            final endMin = slot.course.endMinutes!;
            final top = (startMin - startHour * 60) / 60 * _hourHeight;
            final height = (endMin - startMin) / 60 * _hourHeight - 2;
            final laneWidth = (colWidth - 4) / lanes[i].laneCount;
            final left =
                _timeWidth + di * colWidth + 2 + lanes[i].lane * laneWidth;

            children.add(
              Positioned(
                top: top + 1,
                left: left,
                width: laneWidth - (lanes[i].laneCount > 1 ? 2 : 0),
                height: height,
                child: _Block(
                  slot: slot,
                  height: height,
                  width: laneWidth,
                  conflict: flags[i],
                  onTap: () => onCourseTap(slot.course),
                ),
              ),
            );
          }
        }

        // "Now" line on today's column.
        if (todayIndex != -1) {
          final nowMin = now.hour * 60 + now.minute;
          if (nowMin >= startHour * 60 && nowMin <= endHour * 60) {
            final top = (nowMin - startHour * 60) / 60 * _hourHeight;
            children.add(
              Positioned(
                top: top - 4,
                left: _timeWidth + todayIndex * colWidth,
                width: colWidth,
                child: IgnorePointer(
                  child: Row(
                    children: [
                      Container(
                        height: 8,
                        width: 8,
                        decoration: BoxDecoration(
                          color: scheme.error,
                          shape: BoxShape.circle,
                        ),
                      ),
                      Expanded(child: Container(height: 2, color: scheme.error)),
                    ],
                  ),
                ),
              ),
            );
          }
        }

        return Column(
          children: [
            Row(
              children: [
                const SizedBox(width: _timeWidth),
                for (final wd in weekdays)
                  SizedBox(
                    width: colWidth,
                    child: _DayHeader(
                      date: addDays(weekStart, wd - 1),
                      isToday: addDays(weekStart, wd - 1) == today,
                      onTap: () => onDayTap(addDays(weekStart, wd - 1)),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 8),
            SizedBox(
              height: totalHeight,
              child: Stack(clipBehavior: Clip.none, children: children),
            ),
          ],
        );
      },
    );
  }
}

class _DayHeader extends StatelessWidget {
  const _DayHeader({
    required this.date,
    required this.isToday,
    required this.onTap,
  });

  final DateTime date;
  final bool isToday;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;

    return Semantics(
      button: true,
      label: 'Open ${Course.dayLong[date.weekday - 1]} ${date.day}',
      excludeSemantics: true,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: Column(
          children: [
            Text(Course.dayShort[date.weekday - 1],
                style: theme.textTheme.labelSmall),
            const SizedBox(height: 4),
            Container(
              height: 28,
              width: 28,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: isToday ? scheme.primary : Colors.transparent,
              ),
              child: Text(
                '${date.day}',
                style: theme.textTheme.labelLarge?.copyWith(
                  color: isToday ? scheme.onPrimary : scheme.onSurface,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Block extends StatelessWidget {
  const _Block({
    required this.slot,
    required this.height,
    required this.width,
    required this.conflict,
    required this.onTap,
  });

  final ClassSlot slot;
  final double height;
  final double width;
  final bool conflict;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final course = slot.course;
    final label = theme.textTheme.labelSmall?.copyWith(
      color: Colors.white,
      fontWeight: FontWeight.w800,
      height: 1.2,
    );

    return Semantics(
      button: true,
      label: '${course.name}, ${course.timeLabel}${conflict ? ', overlaps another class' : ''}',
      excludeSemantics: true,
      child: GestureDetector(
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.all(5),
          decoration: BoxDecoration(
            color: shade(course.color, 0.34),
            borderRadius: BorderRadius.circular(10),
            border: conflict
                ? Border.all(color: theme.colorScheme.error, width: 1.6)
                : null,
          ),
          child: ClipRect(
            child: OverflowBox(
              alignment: Alignment.topLeft,
              minHeight: 0,
              maxHeight: double.infinity,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    course.code.toUpperCase(),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: label,
                  ),
                  if (height >= 46)
                    Text(
                      course.startTime ?? '',
                      style: label?.copyWith(
                        fontWeight: FontWeight.w500,
                        color: Colors.white70,
                      ),
                    ),
                  if (height >= 66 && width >= 60 && course.room.isNotEmpty)
                    Text(
                      course.room,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: label?.copyWith(
                        fontWeight: FontWeight.w500,
                        color: Colors.white70,
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}