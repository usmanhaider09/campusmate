import 'package:flutter/material.dart';

import '../../../core/theme/app_spacing.dart';
import '../../../core/utils/format_utils.dart';
import '../../../core/utils/semester_utils.dart';
import '../../../core/widgets/widgets.dart';

/// Bottom sheet to choose any semester, in any year.
/// [counts] is how many courses the student has in each semester.
/// Returns the label, e.g. "Fall 2028", or null if dismissed.
Future<String?> showSemesterSheet(
  BuildContext context, {
  required String selected,
  required Map<String, int> counts,
}) {
  final theme = Theme.of(context);
  return showModalBottomSheet<String>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    showDragHandle: true,
    backgroundColor: theme.scaffoldBackgroundColor,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
    ),
    builder: (_) => _SemesterSheet(selected: selected, counts: counts),
  );
}

class _SemesterSheet extends StatefulWidget {
  const _SemesterSheet({required this.selected, required this.counts});

  final String selected;
  final Map<String, int> counts;

  @override
  State<_SemesterSheet> createState() => _SemesterSheetState();
}

class _SemesterSheetState extends State<_SemesterSheet> {
  static const _minYear = 2000;
  static const _maxYear = 2100;

  late int _year;

  @override
  void initState() {
    super.initState();
    final y = SemesterUtils.yearOf(widget.selected) ?? DateTime.now().year;
    _year = y.clamp(_minYear, _maxYear);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;

    // Semesters that already have courses, plus the one currently chosen.
    final yours =
        <String>{
          for (final e in widget.counts.entries)
            if (e.value > 0) e.key,
          widget.selected,
        }.toList()..sort(
          (a, b) =>
              SemesterUtils.sortKey(b).compareTo(SemesterUtils.sortKey(a)),
        );

    return ConstrainedBox(
      constraints: BoxConstraints(
        maxHeight: MediaQuery.of(context).size.height * 0.88,
      ),
      child: SingleChildScrollView(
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
            Text('Choose semester', style: theme.textTheme.titleLarge),
            const SizedBox(height: 4),
            Text(
              'Each semester keeps its own courses. Pick any year.',
              style: theme.textTheme.bodySmall,
            ),
            if (yours.isNotEmpty) ...[
              const SizedBox(height: AppSpacing.md),
              Text(
                'YOUR SEMESTERS',
                style: theme.textTheme.labelSmall?.copyWith(letterSpacing: 1.2),
              ),
              const SizedBox(height: 8),
              for (final label in yours) ...[
                SelectableTile(
                  leading: Icon(
                    Icons.event_note_outlined,
                    color: scheme.primary,
                  ),
                  title: label,
                  subtitle: (widget.counts[label] ?? 0) == 0
                      ? 'No courses yet'
                      : plural(widget.counts[label]!, 'course'),
                  selected: label == widget.selected,
                  onTap: () => Navigator.of(context).pop(label),
                ),
                const SizedBox(height: 8),
              ],
            ],
            const SizedBox(height: AppSpacing.sm),
            Text(
              'ANY OTHER SEMESTER',
              style: theme.textTheme.labelSmall?.copyWith(letterSpacing: 1.2),
            ),
            const SizedBox(height: 8),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 4),
              decoration: BoxDecoration(
                color: scheme.surface,
                borderRadius: BorderRadius.circular(AppRadius.md),
                border: Border.all(color: scheme.outline),
              ),
              child: Row(
                children: [
                  IconButton(
                    tooltip: 'Previous year',
                    icon: const Icon(Icons.chevron_left),
                    onPressed: _year > _minYear
                        ? () => setState(() => _year--)
                        : null,
                  ),
                  Expanded(
                    child: Center(
                      child: AnimatedSwitcher(
                        duration: const Duration(milliseconds: 200),
                        child: Text(
                          '$_year',
                          key: ValueKey(_year),
                          style: theme.textTheme.headlineSmall,
                        ),
                      ),
                    ),
                  ),
                  IconButton(
                    tooltip: 'Next year',
                    icon: const Icon(Icons.chevron_right),
                    onPressed: _year < _maxYear
                        ? () => setState(() => _year++)
                        : null,
                  ),
                ],
              ),
            ),
            const SizedBox(height: 10),
            for (final term in SemesterUtils.terms) ...[
              SelectableTile(
                leading: Icon(switch (term) {
                  'Spring' => Icons.local_florist_outlined,
                  'Summer' => Icons.wb_sunny_outlined,
                  _ => Icons.park_outlined,
                }, color: scheme.primary),
                title: SemesterUtils.label(term, _year),
                subtitle: SemesterUtils.monthsOf(term),
                selected: SemesterUtils.label(term, _year) == widget.selected,
                onTap: () =>
                    Navigator.of(context).pop(SemesterUtils.label(term, _year)),
              ),
              const SizedBox(height: 8),
            ],
          ],
        ),
      ),
    );
  }
}
