import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/utils/grading_scales.dart';
import '../../../core/widgets/widgets.dart';
import 'gpa_providers.dart';

/// Green for high grades, amber for middle, red for low.
Color gradeColor(BuildContext context, double points, double maxPoints) {
  final fraction = maxPoints <= 0 ? 0.0 : points / maxPoints;
  if (fraction >= 0.75) return StatusColors.success(context);
  if (fraction >= 0.5) return StatusColors.warning(context);
  return StatusColors.danger(context);
}

/// A selectable grade: the letter on top, its points underneath.
class GradeChip extends StatelessWidget {
  const GradeChip({
    super.key,
    required this.option,
    required this.maxPoints,
    required this.selected,
    required this.onTap,
  });

  final GradeOption option;
  final double maxPoints;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final color = gradeColor(context, option.points, maxPoints);

    return Semantics(
      button: true,
      selected: selected,
      label: 'Grade ${option.label}, ${formatPoints(option.points)} points',
      excludeSemantics: true,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          curve: Curves.easeOutCubic,
          width: 72,
          padding: const EdgeInsets.symmetric(vertical: 10),
          decoration: BoxDecoration(
            color: selected ? color.withValues(alpha: 0.14) : scheme.surface,
            borderRadius: BorderRadius.circular(AppRadius.md),
            border: Border.all(
              color: selected ? color : scheme.outline,
              width: selected ? 1.8 : 1,
            ),
          ),
          child: Column(
            children: [
              Text(
                option.label,
                style: theme.textTheme.titleMedium?.copyWith(
                  color: selected ? color : scheme.onSurface,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                formatPoints(option.points),
                style: theme.textTheme.labelSmall,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// What the student picked in [showGradeSheet].
/// A null [label] means "not graded yet".
class GradeChoice {
  const GradeChoice(this.label);

  final String? label;
}

/// A null result means the sheet was dismissed.
Future<GradeChoice?> showGradeSheet(
  BuildContext context, {
  required GradingScale scale,
  String? currentLabel,
  String? title,
}) {
  final theme = Theme.of(context);
  return showModalBottomSheet<GradeChoice>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    showDragHandle: true,
    backgroundColor: theme.scaffoldBackgroundColor,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
    ),
    builder: (sheetContext) => SingleChildScrollView(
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
          Text(title ?? 'Choose grade', style: theme.textTheme.titleLarge),
          const SizedBox(height: 4),
          Text(scale.name, style: theme.textTheme.bodySmall),
          const SizedBox(height: AppSpacing.md),
          Wrap(
            spacing: 10,
            runSpacing: 10,
            children: [
              for (final o in scale.options)
                GradeChip(
                  option: o,
                  maxPoints: scale.maxPoints,
                  selected: o.label == currentLabel,
                  onTap: () =>
                      Navigator.of(sheetContext).pop(GradeChoice(o.label)),
                ),
            ],
          ),
          const SizedBox(height: AppSpacing.md),
          AppButton(
            label: 'Not graded yet',
            icon: Icons.hourglass_empty,
            variant: AppButtonVariant.secondary,
            onPressed: () =>
                Navigator.of(sheetContext).pop(const GradeChoice(null)),
          ),
        ],
      ),
    ),
  );
}

Future<void> showScaleSheet(BuildContext context) {
  final theme = Theme.of(context);
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    showDragHandle: true,
    backgroundColor: theme.scaffoldBackgroundColor,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
    ),
    builder: (_) => const _ScaleSheet(),
  );
}

class _ScaleSheet extends ConsumerStatefulWidget {
  const _ScaleSheet();

  @override
  ConsumerState<_ScaleSheet> createState() => _ScaleSheetState();
}

class _ScaleSheetState extends ConsumerState<_ScaleSheet> {
  late final TextEditingController _max;
  String? _maxError;

  @override
  void initState() {
    super.initState();
    _max = TextEditingController(
      text: formatMax(ref.read(customScaleMaxProvider)),
    );
  }

  @override
  void dispose() {
    _max.dispose();
    super.dispose();
  }

  void _onMaxChanged(String raw) {
    final v = double.tryParse(raw.trim().replaceAll(',', '.'));
    if (v == null || v <= 0 || v > GradingScales.customMaxLimit) {
      setState(() => _maxError = 'Enter a number above 0, up to 100.');
      return;
    }
    setState(() => _maxError = null);
    ref.read(customScaleMaxProvider.notifier).set(v);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final selectedId = ref.watch(gradingScaleIdProvider);
    final isCustom = selectedId == GradingScales.customId;

    return ConstrainedBox(
      constraints: BoxConstraints(
        maxHeight: MediaQuery.of(context).size.height * 0.85,
      ),
      child: Padding(
        padding: EdgeInsets.fromLTRB(
          AppSpacing.md,
          0,
          AppSpacing.md,
          AppSpacing.md + MediaQuery.of(context).viewInsets.bottom,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Grading scale', style: theme.textTheme.titleLarge),
            const SizedBox(height: 4),
            Text(
              'Universities use different scales: grades out of 4, 4.3, 4.5, 5, 10, 12 or 20, or plain percentages. Pick the one your university uses, or make a custom one. Letter grades follow the scale you choose, and a letter that is missing from the new scale is not counted until you update it. Marks you typed in directly stay as you typed them.',
              style: theme.textTheme.bodySmall,
            ),
            const SizedBox(height: AppSpacing.md),
            Flexible(
              child: ListView(
                shrinkWrap: true,
                children: [
                  for (final s in GradingScales.all) ...[
                    SelectableTile(
                      leading: Icon(
                        s.hasLetters
                            ? Icons.grading_outlined
                            : Icons.calculate_outlined,
                        color: theme.colorScheme.primary,
                      ),
                      title: s.name,
                      subtitle: s.summary,
                      selected: s.id == selectedId,
                      onTap: () =>
                          ref.read(gradingScaleIdProvider.notifier).set(s.id),
                    ),
                    const SizedBox(height: 8),
                  ],
                  SelectableTile(
                    leading: Icon(Icons.tune, color: theme.colorScheme.primary),
                    title: 'Custom scale',
                    subtitle:
                        'You choose the highest score, e.g. 12, 20 or 100',
                    selected: isCustom,
                    onTap: () => ref
                        .read(gradingScaleIdProvider.notifier)
                        .set(GradingScales.customId),
                  ),
                  if (isCustom) ...[
                    const SizedBox(height: AppSpacing.md),
                    AppTextField(
                      label: 'Highest possible score',
                      hint: 'e.g. 12',
                      helper: 'Any number above 0, up to 100. You type each mark yourself.',
                      controller: _max,
                      prefixIcon: Icons.numbers,
                      keyboardType: const TextInputType.numberWithOptions(
                        decimal: true,
                      ),
                      onChanged: _onMaxChanged,
                    ),
                    if (_maxError != null)
                      Padding(
                        padding: const EdgeInsets.only(top: 6),
                        child: Text(
                          _maxError!,
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: theme.colorScheme.error,
                          ),
                        ),
                      ),
                  ],
                  const SizedBox(height: 8),
                ],
              ),
            ),
            const SizedBox(height: AppSpacing.sm),
            AppButton(
              label: 'Done',
              onPressed: () => Navigator.of(context).pop(),
            ),
          ],
        ),
      ),
    );
  }
}
