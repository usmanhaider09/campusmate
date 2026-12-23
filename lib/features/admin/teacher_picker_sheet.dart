import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/constants/user_role.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/widgets/widgets.dart';
import '../../data/models/user_profile.dart';
import 'admin_providers.dart';

class TeacherChoice {
  const TeacherChoice(this.id, this.name) : invite = false;
  const TeacherChoice.invite() : id = null, name = '', invite = true;

  final String? id;
  final String name;

  /// "Invite a teacher" was tapped instead of choosing someone.
  final bool invite;
}

/// Lets an admin choose a teacher of their university for a course.
Future<TeacherChoice?> showTeacherPickerSheet(
  BuildContext context,
  WidgetRef ref, {
  String? currentId,
}) {
  final users = ref.read(universityUsersProvider);
  final teachers = (users.value ?? <UserProfile>[])
      .where((u) => u.role == UserRole.teacher && u.isActive)
      .toList();
  final loadFailed = users.hasError;

  return showModalBottomSheet<TeacherChoice>(
    context: context,
    showDragHandle: true,
    isScrollControlled: true,
    builder: (context) {
      final theme = Theme.of(context);
      return SafeArea(
        child: ConstrainedBox(
          constraints: BoxConstraints(
            maxHeight: MediaQuery.sizeOf(context).height * 0.7,
          ),
          child: ListView(
            shrinkWrap: true,
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.md,
              0,
              AppSpacing.md,
              AppSpacing.md,
            ),
            children: [
              Padding(
                padding: const EdgeInsets.all(AppSpacing.sm),
                child: Text(
                  'Assign a teacher',
                  style: theme.textTheme.titleLarge,
                ),
              ),
              ListTile(
                leading: const Icon(Icons.person_off_outlined),
                title: const Text('No teacher yet'),
                selected: currentId == null,
                trailing: currentId == null ? const Icon(Icons.check) : null,
                onTap: () =>
                    Navigator.of(context).pop(const TeacherChoice(null, '')),
              ),
              if (teachers.isEmpty)
                Padding(
                  padding: const EdgeInsets.all(AppSpacing.md),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        loadFailed
                            ? "Couldn't load teachers. Publish the latest firestore.rules and try again."
                            : 'No teachers in your university yet. Invite a teacher by email. After they sign up and verify their email, they will appear here.',
                        style: theme.textTheme.bodySmall,
                      ),
                      if (!loadFailed) ...[
                        const SizedBox(height: AppSpacing.md),
                        AppButton(
                          label: 'Invite a teacher',
                          icon: Icons.person_add_alt_1_outlined,
                          variant: AppButtonVariant.secondary,
                          onPressed: () =>
                              Navigator.of(context)
                                  .pop(const TeacherChoice.invite()),
                        ),
                      ],
                    ],
                  ),
                ),
              for (final t in teachers)
                ListTile(
                  leading: const Icon(Icons.person_outline),
                  title: Text(t.name.isEmpty ? t.email : t.name),
                  subtitle: Text(t.email),
                  selected: currentId == t.uid,
                  trailing: currentId == t.uid ? const Icon(Icons.check) : null,
                  onTap: () => Navigator.of(context).pop(
                    TeacherChoice(t.uid, t.name.isEmpty ? t.email : t.name),
                  ),
                ),
            ],
          ),
        ),
      );
    },
  );
}
