import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/errors/app_exception.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/utils/time_format.dart';
import '../../core/widgets/widgets.dart';
import '../../data/models/quiz.dart';
import '../../data/repositories/course_records_repository.dart';
import '../../data/repositories/quiz_repository.dart';
import '../auth/auth_controller.dart';
import '../shared/quiz_providers.dart';

/// Create a quiz (no [quizId]) or change an existing one. The midterm and
/// final papers are set up on the Papers screen instead.
class QuizFormScreen extends ConsumerStatefulWidget {
  const QuizFormScreen({super.key, required this.courseId, this.quizId});

  final String courseId;
  final String? quizId;

  @override
  ConsumerState<QuizFormScreen> createState() => _QuizFormScreenState();
}

class _QuizFormScreenState extends ConsumerState<QuizFormScreen> {
  final _formKey = GlobalKey<FormState>();
  final _title = TextEditingController();
  final _marks = TextEditingController(text: '10');
  late DateTime _date = _today();

  bool _loading = false;
  bool _prefilled = false;
  String? _error;

  bool get _isEditing => widget.quizId != null;

  static DateTime _today() {
    final n = DateTime.now();
    return DateTime(n.year, n.month, n.day);
  }

  @override
  void dispose() {
    _title.dispose();
    _marks.dispose();
    super.dispose();
  }

  void _prefill(Quiz q) {
    _title.text = q.title;
    _marks.text = formatMarks(q.maxMarks);
    _date = DateTime(q.date.year, q.date.month, q.date.day);
  }

  String? _validateMarks(String? v) {
    final n = double.tryParse((v ?? '').trim());
    if (n == null || n <= 0) return 'Enter the total marks (more than 0).';
    if (n > 1000) return 'That is too many marks.';
    return null;
  }

  Future<void> _pickDate() async {
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: _date,
      firstDate: DateTime(now.year - 1),
      lastDate: DateTime(now.year + 2),
      helpText: 'Quiz date',
    );
    if (picked != null) setState(() => _date = picked);
  }

  Future<void> _save() async {
    FocusScope.of(context).unfocus();
    if (!_formKey.currentState!.validate()) return;
    final me = ref.read(authControllerProvider).user;
    if (me == null) return;

    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      await ref
          .read(quizRepositoryProvider)
          .saveQuiz(
            courseId: widget.courseId,
            id: widget.quizId ?? '',
            title: _title.text.trim(),
            date: _date,
            maxMarks: double.parse(_marks.text.trim()),
            authorId: me.uid,
          );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(_isEditing ? 'Changes saved' : 'Quiz created')),
      );
      context.pop();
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

    if (_isEditing && !_prefilled) {
      final quizzes = ref.watch(quizzesProvider(widget.courseId));
      if (quizzes.hasError) {
        return Scaffold(
          appBar: AppBar(title: const Text('Edit quiz')),
          body: const EmptyState(
            icon: Icons.cloud_off_outlined,
            title: "Couldn't load this quiz",
            message: 'Check your connection and try again.',
          ),
        );
      }
      final list = quizzes.value;
      if (list == null) {
        return Scaffold(
          appBar: AppBar(title: const Text('Edit quiz')),
          body: const LoadingIndicator(),
        );
      }
      final found = list.where((q) => q.id == widget.quizId);
      if (found.isEmpty) {
        return Scaffold(
          appBar: AppBar(title: const Text('Edit quiz')),
          body: const EmptyState(
            icon: Icons.search_off,
            title: 'Quiz not found',
            message: 'It may have been deleted.',
          ),
        );
      }
      _prefill(found.first);
      _prefilled = true;
    }

    return Scaffold(
      appBar: AppBar(title: Text(_isEditing ? 'Edit quiz' : 'New quiz')),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.md,
            AppSpacing.sm,
            AppSpacing.md,
            AppSpacing.md - 4,
          ),
          child: AppButton(
            label: _isEditing ? 'Save changes' : 'Create quiz',
            isLoading: _loading,
            onPressed: _save,
          ),
        ),
      ),
      body: SingleChildScrollView(
        keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
        padding: const EdgeInsets.all(AppSpacing.md),
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 560),
            child: Form(
              key: _formKey,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (_error != null) ...[
                    ErrorBanner(message: _error!),
                    const SizedBox(height: AppSpacing.md),
                  ],
                  AppCard(
                    padding: const EdgeInsets.all(AppSpacing.md + 4),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        AppTextField(
                          label: 'Quiz name',
                          hint: 'e.g. Quiz 1',
                          controller: _title,
                          prefixIcon: Icons.quiz_outlined,
                          textCapitalization: TextCapitalization.sentences,
                          textInputAction: TextInputAction.next,
                          maxLength: 120,
                          validator: (v) => (v == null || v.trim().isEmpty)
                              ? 'Enter a name for this quiz.'
                              : null,
                        ),
                        const SizedBox(height: AppSpacing.md),
                        AppTextField(
                          label: 'Total marks',
                          hint: 'e.g. 10',
                          controller: _marks,
                          prefixIcon: Icons.grade_outlined,
                          keyboardType: const TextInputType.numberWithOptions(
                            decimal: true,
                          ),
                          validator: _validateMarks,
                        ),
                        const SizedBox(height: AppSpacing.md),
                        Text('Date', style: theme.textTheme.labelLarge),
                        const SizedBox(height: AppSpacing.sm),
                        InkWell(
                          borderRadius: BorderRadius.circular(AppRadius.md),
                          onTap: _pickDate,
                          child: InputDecorator(
                            decoration: const InputDecoration(
                              prefixIcon: Icon(Icons.event_outlined),
                            ),
                            child: Text(
                              formatFullDate(_date),
                              style: theme.textTheme.bodyMedium,
                            ),
                          ),
                        ),
                        const SizedBox(height: AppSpacing.sm),
                        Text(
                          'This is a quiz. It counts in the "Quizzes" part of the course total. The midterm and final papers are set up under Papers.',
                          style: theme.textTheme.bodySmall,
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}