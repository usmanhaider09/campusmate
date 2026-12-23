import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/errors/app_exception.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/utils/time_format.dart';
import '../../core/widgets/widgets.dart';
import '../../data/models/course_content.dart';
import '../../data/repositories/course_content_repository.dart';
import '../auth/auth_controller.dart';
import 'teacher_providers.dart';

/// Announcements of one course: post a new one or delete an old one.
class AnnouncementsScreen extends ConsumerWidget {
  const AnnouncementsScreen({super.key, required this.courseId});

  final String courseId;

  Future<void> _newPost(BuildContext context) async {
    final posted = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (_) => _PostSheet(courseId: courseId),
    );
    if (posted == true && context.mounted) {
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('Announcement posted')));
    }
  }

  Future<void> _delete(
    BuildContext context,
    WidgetRef ref,
    Announcement post,
  ) async {
    final ok = await showConfirmDialog(
      context,
      title: 'Delete this announcement?',
      message: 'Students will no longer see "${post.title}".',
      confirmLabel: 'Delete',
      destructive: true,
    );
    if (!ok || !context.mounted) return;
    try {
      await ref
          .read(courseContentRepositoryProvider)
          .deleteAnnouncement(courseId, post.id);
    } on AppException catch (e) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(e.message)));
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final posts = ref.watch(announcementsProvider(courseId));
    final course = courseById(ref.watch(myCoursesProvider).value, courseId);

    return Scaffold(
      appBar: AppBar(title: const Text('Announcements')),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _newPost(context),
        icon: const Icon(Icons.edit_outlined),
        label: const Text('New'),
      ),
      body: posts.when(
        loading: () => const LoadingIndicator(),
        error: (error, stack) => const EmptyState(
          icon: Icons.cloud_off_outlined,
          title: "Couldn't load announcements",
          message: 'Check your connection, and that the latest firestore.rules are published.',
        ),
        data: (list) => ListView(
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.md + 4,
            AppSpacing.md,
            AppSpacing.md + 4,
            96,
          ),
          children: [
            if (course != null) ...[
              Text(
                '${course.code.toUpperCase()} · ${course.name}',
                style: theme.textTheme.labelLarge,
              ),
              const SizedBox(height: AppSpacing.md),
            ],
            if (list.isEmpty)
              const EmptyState(
                icon: Icons.campaign_outlined,
                title: 'No announcements yet',
                message: 'Tap New to share news with everyone enrolled in this course.',
              )
            else
              for (var i = 0; i < list.length; i++) ...[
                Reveal(
                  key: ValueKey(list[i].id),
                  delay: Duration(milliseconds: (i < 8 ? i : 8) * 40),
                  child: _PostCard(
                    post: list[i],
                    onDelete: () => _delete(context, ref, list[i]),
                  ),
                ),
                const SizedBox(height: AppSpacing.md - 4),
              ],
          ],
        ),
      ),
    );
  }
}

class _PostCard extends StatelessWidget {
  const _PostCard({required this.post, required this.onDelete});

  final Announcement post;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final tint = AppTints.butter;
    final created = post.createdAt;

    return AppCard(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            height: 40,
            width: 40,
            decoration: BoxDecoration(
              color: tint.background(context),
              shape: BoxShape.circle,
            ),
            child: Icon(Icons.campaign_outlined, color: tint.ink(context)),
          ),
          const SizedBox(width: AppSpacing.md - 2),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(post.title, style: theme.textTheme.titleMedium),
                const SizedBox(height: 2),
                Text(
                  created == null
                      ? 'Posting...'
                      : '${formatShortDate(created)} · ${formatTime(created)}',
                  style: theme.textTheme.bodySmall,
                ),
                const SizedBox(height: AppSpacing.sm),
                Text(post.body, style: theme.textTheme.bodyMedium),
              ],
            ),
          ),
          IconButton(
            tooltip: 'Delete announcement',
            icon: const Icon(Icons.delete_outline),
            onPressed: onDelete,
          ),
        ],
      ),
    );
  }
}

class _PostSheet extends ConsumerStatefulWidget {
  const _PostSheet({required this.courseId});

  final String courseId;

  @override
  ConsumerState<_PostSheet> createState() => _PostSheetState();
}

class _PostSheetState extends ConsumerState<_PostSheet> {
  final _title = TextEditingController();
  final _body = TextEditingController();
  bool _loading = false;
  String? _error;

  @override
  void dispose() {
    _title.dispose();
    _body.dispose();
    super.dispose();
  }

  Future<void> _post() async {
    final me = ref.read(authControllerProvider).user;
    if (me == null) return;
    final title = _title.text.trim();
    final body = _body.text.trim();
    if (title.isEmpty || body.isEmpty) {
      setState(() => _error = 'Write a title and a message.');
      return;
    }
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      await ref
          .read(courseContentRepositoryProvider)
          .postAnnouncement(
            courseId: widget.courseId,
            title: title,
            body: body,
            authorId: me.uid,
            authorName: me.name,
          );
      if (mounted) Navigator.of(context).pop(true);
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
            Text('New announcement', style: theme.textTheme.titleLarge),
            const SizedBox(height: AppSpacing.md),
            if (_error != null) ...[
              ErrorBanner(message: _error!),
              const SizedBox(height: AppSpacing.md),
            ],
            AppTextField(
              label: 'Title',
              hint: 'e.g. Class moved to Room B 204',
              controller: _title,
              prefixIcon: Icons.title,
              textCapitalization: TextCapitalization.sentences,
              textInputAction: TextInputAction.next,
              maxLength: 120,
            ),
            const SizedBox(height: AppSpacing.md),
            AppTextField(
              label: 'Message',
              hint: 'What should students know?',
              controller: _body,
              prefixIcon: Icons.notes,
              textCapitalization: TextCapitalization.sentences,
              maxLines: 5,
              maxLength: 1500,
            ),
            const SizedBox(height: AppSpacing.lg),
            AppButton(
              label: 'Post announcement',
              icon: Icons.send_outlined,
              isLoading: _loading,
              onPressed: _post,
            ),
          ],
        ),
      ),
    );
  }
}
