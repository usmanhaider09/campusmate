import 'package:flutter/material.dart';

import '../theme/app_colors.dart';
import '../theme/app_spacing.dart';

enum BadgeTone { success, warning, danger, info, neutral }

/// Small pill used for attendance state, priority, overdue, etc.
/// Uses the soft palette tints (mint, butter, rose, sky).
/// Always give it an icon or clear text: never rely on colour alone.
class StatusBadge extends StatelessWidget {
  const StatusBadge({
    super.key,
    required this.label,
    this.tone = BadgeTone.neutral,
    this.icon,
  });

  final String label;
  final BadgeTone tone;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    final AppTint? tint = switch (tone) {
      BadgeTone.success => AppTints.mint,
      BadgeTone.warning => AppTints.butter,
      BadgeTone.danger => AppTints.rose,
      BadgeTone.info => AppTints.sky,
      BadgeTone.neutral => null,
    };

    final Color color =
        tint?.ink(context) ?? theme.colorScheme.onSurfaceVariant;
    final Color background =
        tint?.background(context) ?? color.withValues(alpha: 0.14);

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(AppRadius.pill),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(icon, size: 14, color: color),
            const SizedBox(width: AppSpacing.xs),
          ],
          Text(
            label,
            style: theme.textTheme.labelMedium?.copyWith(
              color: color,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }
}