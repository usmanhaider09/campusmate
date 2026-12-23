import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/errors/app_exception.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/utils/course_total.dart';
import '../../core/widgets/widgets.dart';
import '../../data/models/grading_weights.dart';
import '../../data/repositories/grading_repository.dart';
import '../auth/auth_controller.dart';
import '../shared/grading_providers.dart';

/// The teacher chooses how much each part of the course counts. The five
/// numbers must add up to 100.
class GradingWeightsScreen extends ConsumerStatefulWidget {
  const GradingWeightsScreen({super.key, required this.courseId});

  final String courseId;

  @override
  ConsumerState<GradingWeightsScreen> createState() =>
      _GradingWeightsScreenState();
}

class _GradingWeightsScreenState extends ConsumerState<GradingWeightsScreen> {
  final Map<TotalPart, TextEditingController> _ctrls = {
    for (final p in TotalPart.values) p: TextEditingController(),
  };
  bool _seeded = false;
  bool _saving = false;

  static const _hints = {
    TotalPart.assignments: 'All marked assignments together',
    TotalPart.quizzes: 'All quizzes together',
    TotalPart.midterm:
        'Only the marks of the midterm paper (set up under Papers)',
    TotalPart.finalExam:
        'Only the marks of the final paper (set up under Papers)',
    TotalPart.attendance: 'Present and late count as attended',
  };

  @override
  void dispose() {
    for (final c in _ctrls.values) {
      c.dispose();
    }
    super.dispose();
  }

  int _value(TotalPart p) => int.tryParse(_ctrls[p]!.text.trim()) ?? 0;

  int get _sum => TotalPart.values.fold(0, (s, p) => s + _value(p));

  void _snack(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  void _useExample() {
    const example = {
      TotalPart.assignments: 20,
      TotalPart.quizzes: 20,
      TotalPart.midterm: 20,
      TotalPart.finalExam: 40,
      TotalPart.attendance: 0,
    };
    setState(() {
      example.forEach((p, v) => _ctrls[p]!.text = '$v');
    });
  }

  Future<void> _save() async {
    FocusScope.of(context).unfocus();
    if (_sum != 100) {
      _snack('The weights must add up to 100. Right now they add up to $_sum.');
      return;
    }
    final user = ref.read(authControllerProvider).user;
    if (user == null) return;

    setState(() => _saving = true);
    try {
      await ref
          .read(gradingRepositoryProvider)
          .saveWeights(
            widget.courseId,
            GradingWeights(
              assignments: _value(TotalPart.assignments).toDouble(),
              quizzes: _value(TotalPart.quizzes).toDouble(),
              midterm: _value(TotalPart.midterm).toDouble(),
              finalExam: _value(TotalPart.finalExam).toDouble(),
              attendance: _value(TotalPart.attendance).toDouble(),
            ),
            user.uid,
          );
      if (!mounted) return;
      _snack('Weights saved');
      context.pop();
    } on AppException catch (e) {
      _snack(e.message);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final weights = ref.watch(gradingWeightsProvider(widget.courseId)).value;

    if (weights == null) {
      return Scaffold(
        appBar: AppBar(title: const Text('Course total weights')),
        body: const LoadingIndicator(),
      );
    }

    if (!_seeded) {
      _seeded = true;
      if (weights.isSet) {
        for (final p in TotalPart.values) {
          _ctrls[p]!.text = weightOf(weights, p).round().toString();
        }
      }
    }

    final sum = _sum;
    final ok = sum == 100;

    return Scaffold(
      appBar: AppBar(title: const Text('Course total weights')),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.md,
            AppSpacing.sm,
            AppSpacing.md,
            AppSpacing.md - 4,
          ),
          child: AppButton(
            label: 'Save weights',
            icon: Icons.check,
            isLoading: _saving,
            onPressed: ok ? _save : null,
          ),
        ),
      ),
      body: ListView(
        keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
        padding: const EdgeInsets.all(AppSpacing.md),
        children: [
          AppCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'How much does each part count?',
                  style: theme.textTheme.titleMedium,
                ),
                const SizedBox(height: AppSpacing.xs),
                Text(
                  'Write a percentage for each part. They must add up to 100. A part you do not use can stay at 0.',
                  style: theme.textTheme.bodySmall,
                ),
                const SizedBox(height: AppSpacing.sm),
                AppButton(
                  label: 'Use an example (20 / 20 / 20 / 40)',
                  variant: AppButtonVariant.text,
                  expand: false,
                  onPressed: _useExample,
                ),
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.md),
          for (final p in TotalPart.values) ...[
            TextFormField(
              controller: _ctrls[p],
              keyboardType: TextInputType.number,
              inputFormatters: [FilteringTextInputFormatter.digitsOnly],
              maxLength: 3,
              onChanged: (_) => setState(() {}),
              decoration: InputDecoration(
                labelText: totalPartLabel(p),
                helperText: _hints[p],
                suffixText: '%',
                counterText: '',
              ),
            ),
            const SizedBox(height: AppSpacing.md - 4),
          ],
          AppCard(
            child: Row(
              children: [
                Expanded(
                  child: Text('Total', style: theme.textTheme.titleMedium),
                ),
                StatusBadge(
                  label: '$sum / 100',
                  tone: ok ? BadgeTone.success : BadgeTone.warning,
                  icon: ok ? Icons.check_circle_outline : Icons.info_outline,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
