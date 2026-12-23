import 'package:flutter/material.dart';

import '../../../core/theme/app_spacing.dart';
import '../../../core/utils/color_utils.dart';
import '../../../data/models/course.dart';

/// Result of the sheet. [id] is null when "All courses" was chosen.
class CoursePick {
  const CoursePick(this.id);

  final String? id;
}

/// Bottom sheet to choose a course. A null result means it was dismissed.
Future<CoursePick?> showCoursePickerSheet(
  BuildContext context, {
  required List<Course> courses,
  required String? selectedId,
  bool includeAll = false,
  String title = 'Choose course',
}) {
  final theme = Theme.of(context);
  final sorted = [...courses]
    ..sort((a, b) {
      final bySemester = b.semester.compareTo(a.semester);
      return bySemester != 0 ? bySemester : a.codeKey.compareTo(b.codeKey);
    });

  return showModalBottomSheet<CoursePick>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    showDragHandle: true,
    backgroundColor: theme.scaffoldBackgroundColor,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
    ),
    builder: (sheetContext) => ConstrainedBox(
      constraints: BoxConstraints(
        maxHeight: MediaQuery.of(sheetContext).size.height * 0.75,
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(
          AppSpacing.md,
          0,
          AppSpacing.md,
          AppSpacing.md,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(title, style: theme.textTheme.titleLarge),
            const SizedBox(height: AppSpacing.md),
            Flexible(
              child: ListView(
                shrinkWrap: true,
                children: [
                  if (includeAll) ...[
                    _Tile(
                      leading: Icon(
                        Icons.layers_outlined,
                        color: theme.colorScheme.primary,
                      ),
                      title: 'All courses',
                      subtitle: 'Show every assignment',
                      selected: selectedId == null,
                      onTap: () =>
                          Navigator.of(sheetContext)
                              .pop(const CoursePick(null)),
                    ),
                    const SizedBox(height: 8),
                  ],
                  for (final c in sorted) ...[
                    _Tile(
                      leading: _CodeBox(course: c),
                      title: c.name,
                      subtitle: '${c.code.toUpperCase()} · ${c.semester}',
                      selected: c.id == selectedId,
                      onTap: () =>
                          Navigator.of(sheetContext).pop(CoursePick(c.id)),
                    ),
                    const SizedBox(height: 8),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    ),
  );
}

class _CodeBox extends StatelessWidget {
  const _CodeBox({required this.course});

  final Course course;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Container(
      height: 40,
      width: 40,
      decoration: BoxDecoration(
        color: course.color.withValues(alpha: 0.16),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Icon(
        Icons.auto_stories_rounded,
        size: 20,
        color: shade(course.color, isDark ? 0.74 : 0.30),
      ),
    );
  }
}

class _Tile extends StatelessWidget {
  const _Tile({
    required this.leading,
    required this.title,
    required this.subtitle,
    required this.selected,
    required this.onTap,
  });

  final Widget leading;
  final String title;
  final String subtitle;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final radius = BorderRadius.circular(AppRadius.md);

    return Container(
      decoration: BoxDecoration(
        color: selected
            ? Color.alphaBlend(
                scheme.primary.withValues(alpha: 0.08),
                scheme.surface,
              )
            : scheme.surface,
        borderRadius: radius,
        border: Border.all(
          color: selected ? scheme.primary : scheme.outline,
          width: selected ? 1.6 : 1,
        ),
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: radius,
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            child: Row(
              children: [
                SizedBox(width: 40, height: 40, child: Center(child: leading)),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        style: theme.textTheme.titleSmall,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      Text(subtitle, style: theme.textTheme.bodySmall),
                    ],
                  ),
                ),
                if (selected) Icon(Icons.check_circle, color: scheme.primary),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
