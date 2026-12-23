import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/utils/attendance_calculator.dart';
import '../../../core/widgets/widgets.dart';
import 'attendance_providers.dart';

/// "90%", "84.2%" or "—" when there is no data.
String formatPercent(double? p) {
  if (p == null) return '—';
  return p == p.roundToDouble() ? '${p.round()}%' : '${p.toStringAsFixed(1)}%';
}

Color levelColor(BuildContext context, AttendanceLevel level) {
  return switch (level) {
    AttendanceLevel.safe => StatusColors.success(context),
    AttendanceLevel.warning => StatusColors.warning(context),
    AttendanceLevel.critical => StatusColors.danger(context),
    AttendanceLevel.noData => Theme.of(context).colorScheme.onSurfaceVariant,
  };
}

BadgeTone levelTone(AttendanceLevel level) => switch (level) {
  AttendanceLevel.safe => BadgeTone.success,
  AttendanceLevel.warning => BadgeTone.warning,
  AttendanceLevel.critical => BadgeTone.danger,
  AttendanceLevel.noData => BadgeTone.neutral,
};

IconData levelIcon(AttendanceLevel level) => switch (level) {
  AttendanceLevel.safe => Icons.check_circle_outline,
  AttendanceLevel.warning => Icons.warning_amber_rounded,
  AttendanceLevel.critical => Icons.error_outline,
  AttendanceLevel.noData => Icons.hourglass_empty,
};

String levelLabel(AttendanceLevel level) => switch (level) {
  AttendanceLevel.safe => 'Safe',
  AttendanceLevel.warning => 'At risk',
  AttendanceLevel.critical => 'Below minimum',
  AttendanceLevel.noData => 'No data',
};

class LevelBadge extends StatelessWidget {
  const LevelBadge({super.key, required this.level});

  final AttendanceLevel level;

  @override
  Widget build(BuildContext context) => StatusBadge(
    label: levelLabel(level),
    tone: levelTone(level),
    icon: levelIcon(level),
  );
}

/// An animated circular progress ring with content in the middle.
class AttendanceRing extends StatelessWidget {
  const AttendanceRing({
    super.key,
    required this.percent,
    required this.color,
    required this.trackColor,
    this.size = 72,
    this.stroke = 8,
    this.child,
  });

  final double? percent;
  final Color color;
  final Color trackColor;
  final double size;
  final double stroke;
  final Widget? child;

  @override
  Widget build(BuildContext context) {
    final target = ((percent ?? 0) / 100).clamp(0.0, 1.0);
    return Semantics(
      label: percent == null
          ? 'No attendance data'
          : 'Attendance ${formatPercent(percent)}',
      child: TweenAnimationBuilder<double>(
        tween: Tween<double>(begin: 0, end: target),
        duration: const Duration(milliseconds: 900),
        curve: Curves.easeOutCubic,
        builder: (context, value, _) => SizedBox(
          width: size,
          height: size,
          child: CustomPaint(
            painter: _RingPainter(
              progress: value,
              color: color,
              trackColor: trackColor,
              stroke: stroke,
            ),
            child: Center(child: child),
          ),
        ),
      ),
    );
  }
}

class _RingPainter extends CustomPainter {
  _RingPainter({
    required this.progress,
    required this.color,
    required this.trackColor,
    required this.stroke,
  });

  final double progress;
  final Color color;
  final Color trackColor;
  final double stroke;

  @override
  void paint(Canvas canvas, Size size) {
    final center = size.center(Offset.zero);
    final radius = (size.shortestSide - stroke) / 2;

    canvas.drawCircle(
      center,
      radius,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = stroke
        ..color = trackColor,
    );

    if (progress <= 0) return;
    canvas.drawArc(
      Rect.fromCircle(center: center, radius: radius),
      -math.pi / 2,
      2 * math.pi * progress,
      false,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = stroke
        ..strokeCap = StrokeCap.round
        ..color = color,
    );
  }

  @override
  bool shouldRepaint(_RingPainter old) =>
      old.progress != progress ||
      old.color != color ||
      old.trackColor != trackColor ||
      old.stroke != stroke;
}

/// Three small counters: attended, missed, cancelled.
class AttendanceStatRow extends StatelessWidget {
  const AttendanceStatRow({super.key, required this.summary});

  final AttendanceSummary summary;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: _StatChip(
            icon: Icons.check_circle_outline,
            value: summary.attended,
            label: 'Attended',
            color: levelColor(context, AttendanceLevel.safe),
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: _StatChip(
            icon: Icons.cancel_outlined,
            value: summary.missed,
            label: 'Missed',
            color: levelColor(context, AttendanceLevel.critical),
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: _StatChip(
            icon: Icons.remove_circle_outline,
            value: summary.cancelled,
            label: 'Cancelled',
            color: Theme.of(context).colorScheme.onSurfaceVariant,
          ),
        ),
      ],
    );
  }
}

class _StatChip extends StatelessWidget {
  const _StatChip({
    required this.icon,
    required this.value,
    required this.label,
    required this.color,
  });

  final IconData icon;
  final int value;
  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.10),
        borderRadius: BorderRadius.circular(AppRadius.md),
      ),
      child: Row(
        children: [
          Icon(icon, size: 18, color: color),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '$value',
                  style: theme.textTheme.titleMedium?.copyWith(
                    color: color,
                    height: 1.1,
                  ),
                ),
                Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.labelSmall,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Sheet where the student chooses the minimum attendance.
Future<void> showThresholdSheet(BuildContext context) {
  final theme = Theme.of(context);
  return showModalBottomSheet<void>(
    context: context,
    useSafeArea: true,
    showDragHandle: true,
    backgroundColor: theme.scaffoldBackgroundColor,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
    ),
    builder: (_) => const _ThresholdSheet(),
  );
}

class _ThresholdSheet extends ConsumerWidget {
  const _ThresholdSheet();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final current = ref.watch(attendanceThresholdProvider);

    return Padding(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.md,
        0,
        AppSpacing.md,
        AppSpacing.lg,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Minimum attendance', style: theme.textTheme.titleLarge),
          const SizedBox(height: 4),
          Text(
            'Most universities require 75%. Check your own rules and set the minimum here.',
            style: theme.textTheme.bodySmall,
          ),
          const SizedBox(height: AppSpacing.md),
          ChoiceChipRow<int>(
            selected: current,
            onSelected: (v) =>
                ref.read(attendanceThresholdProvider.notifier).set(v),
            options: [
              for (final v in const [50, 60, 65, 70, 75, 80, 85, 90])
                ChoiceOption(v, '$v%'),
            ],
          ),
          const SizedBox(height: AppSpacing.md),
          AppButton(
            label: 'Done',
            onPressed: () => Navigator.of(context).pop(),
          ),
        ],
      ),
    );
  }
}
