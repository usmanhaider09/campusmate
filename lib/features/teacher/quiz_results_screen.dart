import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/errors/app_exception.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/utils/time_format.dart';
import '../../core/widgets/widgets.dart';
import '../../data/models/enrollment.dart';
import '../../data/models/quiz.dart';
import '../../data/repositories/course_records_repository.dart';
import '../../data/repositories/quiz_repository.dart';
import '../auth/auth_controller.dart';
import '../shared/quiz_providers.dart';
import 'teacher_providers.dart';

/// The teacher enters every student's marks for one quiz or exam. A student
/// who was absent gets 0.
class QuizResultsScreen extends ConsumerStatefulWidget {
  const QuizResultsScreen({
    super.key,
    required this.courseId,
    required this.quizId,
  });

  final String courseId;
  final String quizId;

  @override
  ConsumerState<QuizResultsScreen> createState() => _QuizResultsScreenState();
}

class _QuizResultsScreenState extends ConsumerState<QuizResultsScreen> {
  final _formKey = GlobalKey<FormState>();
  final Map<String, TextEditingController> _controllers = {};
  final Set<String> _absent = {};
  bool _seeded = false;
  bool _saving = false;

  TextEditingController _ctrl(String uid) =>
      _controllers.putIfAbsent(uid, () => TextEditingController());

  @override
  void dispose() {
    for (final c in _controllers.values) {
      c.dispose();
    }
    super.dispose();
  }

  void _snack(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  String? _validate(String? v, double max) {
    final text = (v ?? '').trim();
    if (text.isEmpty) return null;
    final n = double.tryParse(text);
    if (n == null) return 'Number';
    if (n < 0) return 'Min 0';
    if (n > max) return 'Max ${formatMarks(max)}';
    return null;
  }

  Future<void> _save(List<Enrollment> students) async {
    FocusScope.of(context).unfocus();
    if (!(_formKey.currentState?.validate() ?? false)) {
      _snack('Please fix the marks shown in red.');
      return;
    }
    final user = ref.read(authControllerProvider).user;
    if (user == null) return;

    final marks = <String, double?>{};
    final names = <String, String>{};
    final absent = <String>{};
    for (final s in students) {
      final uid = s.studentUid;
      names[uid] = s.studentName;
      if (_absent.contains(uid)) {
        absent.add(uid);
        marks[uid] = 0;
      } else {
        final text = _ctrl(uid).text.trim();
        marks[uid] = text.isEmpty ? null : double.parse(text);
      }
    }

    setState(() => _saving = true);
    try {
      await ref
          .read(quizRepositoryProvider)
          .saveResults(
            courseId: widget.courseId,
            quizId: widget.quizId,
            marks: marks,
            absent: absent,
            names: names,
            gradedBy: user.uid,
          );
      _snack('Marks saved');
    } on AppException catch (e) {
      _snack(e.message);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final key = (courseId: widget.courseId, quizId: widget.quizId);
    final quizzes = ref.watch(quizzesProvider(widget.courseId));
    final students = ref.watch(enrollmentsProvider(widget.courseId));
    final results = ref.watch(quizResultsProvider(key));

    if (quizzes.hasError || students.hasError || results.hasError) {
      return Scaffold(
        appBar: AppBar(title: const Text('Marks')),
        body: const EmptyState(
          icon: Icons.cloud_off_outlined,
          title: "Couldn't load this quiz",
          message: 'Check your connection, and that the latest firestore.rules are published.',
        ),
      );
    }
    if (quizzes.value == null ||
        students.value == null ||
        results.value == null) {
      return Scaffold(
        appBar: AppBar(title: const Text('Marks')),
        body: const LoadingIndicator(),
      );
    }

    final found = quizzes.value!.where((q) => q.id == widget.quizId);
    if (found.isEmpty) {
      return Scaffold(
        appBar: AppBar(title: const Text('Marks')),
        body: const EmptyState(
          icon: Icons.search_off,
          title: 'Quiz not found',
          message: 'It may have been deleted.',
        ),
      );
    }
    final quiz = found.first;
    final list = students.value!;

    // Fill the boxes once with the marks that were already saved.
    if (!_seeded) {
      _seeded = true;
      for (final r in results.value!) {
        if (r.absent) {
          _absent.add(r.studentUid);
        } else {
          _ctrl(r.studentUid).text = formatMarks(r.marks);
        }
      }
    }

    var entered = 0;
    var total = 0.0;
    for (final s in list) {
      if (_absent.contains(s.studentUid)) {
        entered++;
        continue;
      }
      final n = double.tryParse(_ctrl(s.studentUid).text.trim());
      if (n != null) {
        entered++;
        total += n;
      }
    }
    final average = entered == 0 ? null : total / entered;

    return Scaffold(
      appBar: AppBar(title: Text(quizKindLabel(quiz.kind))),
      bottomNavigationBar: list.isEmpty
          ? null
          : SafeArea(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(
                  AppSpacing.md,
                  AppSpacing.sm,
                  AppSpacing.md,
                  AppSpacing.md - 4,
                ),
                child: AppButton(
                  label: 'Save marks',
                  icon: Icons.check,
                  isLoading: _saving,
                  onPressed: () => _save(list),
                ),
              ),
            ),
      body: list.isEmpty
          ? const EmptyState(
              icon: Icons.groups_outlined,
              title: 'No students yet',
              message: 'Students appear here once they join this course.',
            )
          : Form(
              key: _formKey,
              child: ListView(
                keyboardDismissBehavior:
                    ScrollViewKeyboardDismissBehavior.onDrag,
                padding: const EdgeInsets.all(AppSpacing.md),
                children: [
                  AppCard(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(quiz.title, style: theme.textTheme.titleLarge),
                        const SizedBox(height: 4),
                        Text(
                          '${quizKindLabel(quiz.kind)} · ${formatShortDate(quiz.date)} · out of ${formatMarks(quiz.maxMarks)}',
                          style: theme.textTheme.bodySmall,
                        ),
                        const SizedBox(height: AppSpacing.sm),
                        Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          children: [
                            StatusBadge(
                              label: '$entered of ${list.length} entered',
                              tone: entered == list.length
                                  ? BadgeTone.success
                                  : BadgeTone.neutral,
                              icon: Icons.edit_note,
                            ),
                            if (average != null)
                              StatusBadge(
                                label: 'Average ${average.toStringAsFixed(1)}',
                                tone: BadgeTone.info,
                                icon: Icons.bar_chart,
                              ),
                          ],
                        ),
                        const SizedBox(height: AppSpacing.sm),
                        Text(
                          'Tap Absent for a student who did not come. They get 0 marks.',
                          style: theme.textTheme.bodySmall,
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: AppSpacing.md),
                  for (final s in list) ...[
                    _studentCard(theme, s, quiz),
                    const SizedBox(height: AppSpacing.md - 4),
                  ],
                ],
              ),
            ),
    );
  }

  Widget _studentCard(ThemeData theme, Enrollment s, Quiz quiz) {
    final isAbsent = _absent.contains(s.studentUid);
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            s.studentName.trim().isEmpty
                ? 'Unnamed student'
                : s.studentName.trim(),
            style: theme.textTheme.titleSmall,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
          if (s.studentNumber.isNotEmpty)
            Text(s.studentNumber, style: theme.textTheme.bodySmall),
          const SizedBox(height: AppSpacing.sm),
          Row(
            children: [
              FilterChip(
                label: const Text('Absent'),
                avatar: const Icon(Icons.person_off_outlined, size: 18),
                selected: isAbsent,
                onSelected: (v) => setState(() {
                  if (v) {
                    _absent.add(s.studentUid);
                  } else {
                    _absent.remove(s.studentUid);
                  }
                }),
              ),
              const Spacer(),
              SizedBox(
                width: 130,
                child: TextFormField(
                  controller: _ctrl(s.studentUid),
                  enabled: !isAbsent,
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                  ),
                  textAlign: TextAlign.center,
                  decoration: InputDecoration(
                    hintText: isAbsent ? '0' : '—',
                    isDense: true,
                    suffixText: '/ ${formatMarks(quiz.maxMarks)}',
                  ),
                  onChanged: (_) => setState(() {}),
                  validator: (v) =>
                      isAbsent ? null : _validate(v, quiz.maxMarks),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
