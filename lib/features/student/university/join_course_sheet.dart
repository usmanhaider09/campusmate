import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/errors/app_exception.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/widgets/widgets.dart';
import '../../../data/models/master_course.dart';
import '../../../data/repositories/enrollment_repository.dart';
import '../../auth/auth_controller.dart';

/// Opens the "Join a course" sheet and confirms with a snackbar.
Future<void> showJoinCourseSheet(BuildContext context) async {
  final joined = await showModalBottomSheet<MasterCourse>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (_) => const _JoinSheet(),
  );
  if (joined != null && context.mounted) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('Joined ${joined.code.toUpperCase()}')),
    );
  }
}

class _JoinSheet extends ConsumerStatefulWidget {
  const _JoinSheet();

  @override
  ConsumerState<_JoinSheet> createState() => _JoinSheetState();
}

class _JoinSheetState extends ConsumerState<_JoinSheet> {
  final _code = TextEditingController();
  bool _loading = false;
  String? _error;

  @override
  void dispose() {
    _code.dispose();
    super.dispose();
  }

  Future<void> _join() async {
    final me = ref.read(authControllerProvider).user;
    if (me == null) return;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final course = await ref
          .read(enrollmentRepositoryProvider)
          .joinByCode(code: _code.text, student: me);
      if (mounted) Navigator.of(context).pop(course);
    } on AppException catch (e) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = e.message;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(
          AppSpacing.lg,
          AppSpacing.sm,
          AppSpacing.lg,
          AppSpacing.lg,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text('Join a course', style: theme.textTheme.titleLarge),
            const SizedBox(height: AppSpacing.sm),
            Text(
              'Enter the 6-character code your teacher shared.',
              style: theme.textTheme.bodyMedium,
            ),
            const SizedBox(height: AppSpacing.md),
            if (_error != null) ...[
              ErrorBanner(message: _error!),
              const SizedBox(height: AppSpacing.md),
            ],
            AppTextField(
              label: 'Join code',
              hint: 'e.g. K7M2QX',
              controller: _code,
              prefixIcon: Icons.key_outlined,
              textCapitalization: TextCapitalization.characters,
              textInputAction: TextInputAction.done,
              maxLength: 6,
            ),
            const SizedBox(height: AppSpacing.md),
            AppButton(
              label: 'Join course',
              isLoading: _loading,
              onPressed: _join,
            ),
          ],
        ),
      ),
    );
  }
}