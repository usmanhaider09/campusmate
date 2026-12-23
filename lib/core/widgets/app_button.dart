import 'package:flutter/material.dart';

import '../theme/app_spacing.dart';

enum AppButtonVariant { primary, secondary, text }

class AppButton extends StatelessWidget {
  const AppButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.icon,
    this.variant = AppButtonVariant.primary,
    this.isLoading = false,
    this.expand = true,
  });

  final String label;
  final VoidCallback? onPressed;
  final IconData? icon;
  final AppButtonVariant variant;
  final bool isLoading;
  final bool expand;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final spinnerColor =
        variant == AppButtonVariant.primary ? scheme.onPrimary : scheme.primary;

    final content = isLoading
        ? SizedBox(
            height: 20,
            width: 20,
            child: CircularProgressIndicator(
              strokeWidth: 2.5,
              color: spinnerColor,
            ),
          )
        : Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (icon != null) ...[
                Icon(icon, size: 20),
                const SizedBox(width: AppSpacing.sm),
              ],
              Flexible(child: Text(label, overflow: TextOverflow.ellipsis)),
            ],
          );

    // While loading, keep the enabled look but ignore taps.
    final VoidCallback? handler =
        isLoading ? () {} : onPressed;

    final Widget button = switch (variant) {
      AppButtonVariant.primary =>
        FilledButton(onPressed: handler, child: content),
      AppButtonVariant.secondary =>
        OutlinedButton(onPressed: handler, child: content),
      AppButtonVariant.text => TextButton(onPressed: handler, child: content),
    };

    return Semantics(
      button: true,
      label: isLoading ? '$label, loading' : label,
      excludeSemantics: true,
      child: expand
          ? SizedBox(width: double.infinity, child: button)
          : button,
    );
  }
}
