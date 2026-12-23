import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/errors/app_exception.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/widgets/widgets.dart';
import '../../data/models/university.dart';
import '../../data/repositories/university_repository.dart';

/// Loads the active universities and lets the user pick one from a
/// bottom sheet. Must be placed inside a [Form] so its validator runs
/// together with the other fields.
class UniversityPicker extends ConsumerStatefulWidget {
  const UniversityPicker({super.key, required this.onChanged});

  final ValueChanged<University?> onChanged;

  @override
  ConsumerState<UniversityPicker> createState() => _UniversityPickerState();
}

class _UniversityPickerState extends ConsumerState<UniversityPicker> {
  late Future<List<University>> _future;

  @override
  void initState() {
    super.initState();
    _future = _load();
  }

  Future<List<University>> _load() =>
      ref.read(universityRepositoryProvider).fetchActive();

  void _retry() => setState(() => _future = _load());

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('University', style: theme.textTheme.labelLarge),
        const SizedBox(height: AppSpacing.sm - 2),
        FutureBuilder<List<University>>(
          future: _future,
          builder: (context, snap) {
            if (snap.connectionState != ConnectionState.done) {
              return const AppCard(
                child: Row(
                  children: [
                    SizedBox(
                      height: 18,
                      width: 18,
                      child: CircularProgressIndicator(strokeWidth: 2.5),
                    ),
                    SizedBox(width: AppSpacing.md),
                    Text('Loading universities…'),
                  ],
                ),
              );
            }

            if (snap.hasError) {
              final message = snap.error is AppException
                  ? (snap.error as AppException).message
                  : "Couldn't load universities. Please try again.";
              return Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  ErrorBanner(message: message),
                  TextButton.icon(
                    onPressed: _retry,
                    icon: const Icon(Icons.refresh),
                    label: const Text('Try again'),
                  ),
                ],
              );
            }

            final universities = snap.data ?? const <University>[];
            if (universities.isEmpty) {
              return Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const ErrorBanner(
                    message: 'No universities are available yet. Ask your university to join CampusMate, then try again.',
                  ),
                  TextButton.icon(
                    onPressed: _retry,
                    icon: const Icon(Icons.refresh),
                    label: const Text('Refresh'),
                  ),
                ],
              );
            }

            return _UniversityField(
              universities: universities,
              onChanged: widget.onChanged,
            );
          },
        ),
      ],
    );
  }
}

/// The tappable field shown inside the form. It is a [FormField] so the
/// "Choose your university." error appears like any other field's error.
class _UniversityField extends FormField<University> {
  _UniversityField({
    required List<University> universities,
    required ValueChanged<University?> onChanged,
  }) : super(
         validator: (value) => value == null ? 'Choose your university.' : null,
         builder: (state) {
           final context = state.context;
           final theme = Theme.of(context);
           final scheme = theme.colorScheme;
           final selected = state.value;
           final hasError = state.hasError;
           final shape = RoundedRectangleBorder(
             borderRadius: BorderRadius.circular(AppRadius.md),
             side: BorderSide(
               color: hasError ? scheme.error : scheme.outline,
               width: hasError ? 1.5 : 1,
             ),
           );

           return Column(
             crossAxisAlignment: CrossAxisAlignment.start,
             children: [
               Material(
                 color: scheme.surface,
                 shape: shape,
                 clipBehavior: Clip.antiAlias,
                 child: InkWell(
                   onTap: () async {
                     final picked = await _showUniversitySheet(
                       context,
                       universities,
                       selected,
                     );
                     if (picked != null) {
                       state.didChange(picked);
                       onChanged(picked);
                     }
                   },
                   child: Padding(
                     padding: const EdgeInsets.symmetric(
                       horizontal: AppSpacing.md,
                       vertical: 14,
                     ),
                     child: Row(
                       children: [
                         Icon(
                           Icons.school_outlined,
                           color: selected == null
                               ? scheme.onSurfaceVariant
                               : scheme.primary,
                         ),
                         const SizedBox(width: 12),
                         Expanded(
                           child: Text(
                             selected?.name ?? 'Select your university',
                             maxLines: 2,
                             overflow: TextOverflow.ellipsis,
                             style: selected == null
                                 ? theme.textTheme.bodyMedium?.copyWith(
                                     color: scheme.onSurfaceVariant,
                                   )
                                 : theme.textTheme.bodyMedium?.copyWith(
                                     fontWeight: FontWeight.w600,
                                   ),
                           ),
                         ),
                         const SizedBox(width: 8),
                         Icon(
                           Icons.keyboard_arrow_down_rounded,
                           color: scheme.onSurfaceVariant,
                         ),
                       ],
                     ),
                   ),
                 ),
               ),
               if (hasError)
                 Padding(
                   padding: const EdgeInsets.only(top: 6, left: 4),
                   child: Text(
                     state.errorText!,
                     style: theme.textTheme.bodySmall?.copyWith(
                       color: scheme.error,
                     ),
                   ),
                 ),
             ],
           );
         },
       );
}

Future<University?> _showUniversitySheet(
  BuildContext context,
  List<University> universities,
  University? selected,
) {
  final theme = Theme.of(context);
  return showModalBottomSheet<University>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    showDragHandle: true,
    backgroundColor: theme.scaffoldBackgroundColor,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
    ),
    builder: (_) => _UniversitySheet(list: universities, selected: selected),
  );
}

class _UniversitySheet extends StatefulWidget {
  const _UniversitySheet({required this.list, required this.selected});

  final List<University> list;
  final University? selected;

  @override
  State<_UniversitySheet> createState() => _UniversitySheetState();
}

class _UniversitySheetState extends State<_UniversitySheet> {
  String _query = '';

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final q = _query.trim().toLowerCase();
    final shown = q.isEmpty
        ? widget.list
        : widget.list
              .where(
                (u) =>
                    u.name.toLowerCase().contains(q) ||
                    u.emailDomain.contains(q),
              )
              .toList();
    final maxHeight = MediaQuery.of(context).size.height * 0.78;
    final keyboard = MediaQuery.of(context).viewInsets.bottom;

    return ConstrainedBox(
      constraints: BoxConstraints(maxHeight: maxHeight),
      child: Padding(
        padding: EdgeInsets.fromLTRB(
          AppSpacing.md,
          0,
          AppSpacing.md,
          AppSpacing.md + keyboard,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Choose your university', style: theme.textTheme.titleLarge),
            const SizedBox(height: 4),
            Text(
              'Select the university you study at.',
              style: theme.textTheme.bodySmall,
            ),
            const SizedBox(height: AppSpacing.md),
            if (widget.list.length > 5) ...[
              TextField(
                onChanged: (v) => setState(() => _query = v),
                decoration: const InputDecoration(
                  hintText: 'Search universities',
                  prefixIcon: Icon(Icons.search),
                ),
              ),
              const SizedBox(height: AppSpacing.md - 4),
            ],
            Flexible(
              child: shown.isEmpty
                  ? Padding(
                      padding: const EdgeInsets.all(AppSpacing.lg),
                      child: Center(
                        child: Text(
                          'No universities match "$_query".',
                          style: theme.textTheme.bodyMedium,
                        ),
                      ),
                    )
                  : ListView.separated(
                      shrinkWrap: true,
                      padding: const EdgeInsets.only(bottom: 4),
                      itemCount: shown.length,
                      separatorBuilder: (context, index) =>
                          const SizedBox(height: 10),
                      itemBuilder: (context, index) {
                        final u = shown[index];
                        return Reveal(
                          key: ValueKey(u.id),
                          delay: Duration(
                            milliseconds: (index < 8 ? index : 8) * 50,
                          ),
                          child: _UniversityTile(
                            university: u,
                            selected: widget.selected?.id == u.id,
                            onTap: () => Navigator.of(context).pop(u),
                          ),
                        );
                      },
                    ),
            ),
          ],
        ),
      ),
    );
  }
}

class _UniversityTile extends StatelessWidget {
  const _UniversityTile({
    required this.university,
    required this.selected,
    required this.onTap,
  });

  final University university;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final isDark = theme.brightness == Brightness.dark;
    final radius = BorderRadius.circular(AppRadius.lg);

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
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: isDark ? 0.25 : 0.06),
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: radius,
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Row(
              children: [
                Container(
                  height: 44,
                  width: 44,
                  decoration: BoxDecoration(
                    color: scheme.primary.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(AppRadius.md),
                  ),
                  child: Icon(
                    Icons.account_balance_outlined,
                    color: scheme.primary,
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(university.name, style: theme.textTheme.titleSmall),
                      const SizedBox(height: 2),
                      Text(
                        university.emailHint,
                        style: theme.textTheme.bodySmall,
                      ),
                    ],
                  ),
                ),
                if (selected) ...[
                  const SizedBox(width: 8),
                  Icon(Icons.check_circle, color: scheme.primary),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}
