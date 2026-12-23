import 'package:flutter/material.dart';

import '../theme/app_shadows.dart';
import '../theme/app_spacing.dart';

/// Elevated card with layered shadow. When [onTap] is set it also
/// shrinks slightly while pressed.
class AppCard extends StatefulWidget {
  const AppCard({
    super.key,
    required this.child,
    this.onTap,
    this.padding = const EdgeInsets.all(AppSpacing.md),
    this.color,
    this.elevated = true,
    this.radius = AppRadius.lg + 4,
  });

  final Widget child;
  final VoidCallback? onTap;
  final EdgeInsetsGeometry padding;

  /// Override for hero cards (e.g. AppColors.primaryDeep).
  final Color? color;
  final bool elevated;
  final double radius;

  @override
  State<AppCard> createState() => _AppCardState();
}

class _AppCardState extends State<AppCard> {
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final radius = BorderRadius.circular(widget.radius);

    Widget content = Padding(padding: widget.padding, child: widget.child);
    if (widget.onTap != null) {
      content = Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: widget.onTap,
          borderRadius: radius,
          onHighlightChanged: (value) => setState(() => _pressed = value),
          child: content,
        ),
      );
    }

    return AnimatedScale(
      scale: _pressed ? 0.98 : 1,
      duration: const Duration(milliseconds: 120),
      curve: Curves.easeOut,
      child: Container(
        clipBehavior: Clip.antiAlias,
        decoration: BoxDecoration(
          color: widget.color ?? scheme.surface,
          borderRadius: radius,
          border: Border.all(color: scheme.outline.withValues(alpha: 0.7)),
          boxShadow: widget.elevated ? AppShadows.soft(context) : null,
        ),
        child: content,
      ),
    );
  }
}
