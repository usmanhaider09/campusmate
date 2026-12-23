import 'package:flutter/material.dart';

import '../../core/theme/app_spacing.dart';
import '../../core/utils/link_utils.dart';
import '../../core/widgets/widgets.dart';

/// Shows the 4 steps to put a file online and share its link, with buttons
/// that open Google Drive, Dropbox and OneDrive.
class UploadHelper extends StatelessWidget {
  const UploadHelper({super.key, this.forTeacher = false});

  final bool forTeacher;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final steps = forTeacher
        ? const [
            'Open one of the sites below and upload your PDF.',
            'Open its Share settings and choose "Anyone with the link".',
            'Copy the link.',
            'Come back here and paste it into the file link box.',
          ]
        : const [
            'Open one of the sites below and upload your file (PDF, photo, Word...).',
            'Open its Share settings and choose "Anyone with the link".',
            'Copy the link.',
            'Come back here, paste it in the box, and tap Submit.',
          ];

    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            forTeacher ? 'How to attach a file' : 'How to hand in your work',
            style: theme.textTheme.titleSmall,
          ),
          const SizedBox(height: AppSpacing.sm),
          for (var i = 0; i < steps.length; i++)
            Padding(
              padding: const EdgeInsets.only(bottom: 4),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  SizedBox(
                    width: 22,
                    child: Text('${i + 1}.', style: theme.textTheme.bodyMedium),
                  ),
                  Expanded(
                    child: Text(steps[i], style: theme.textTheme.bodyMedium),
                  ),
                ],
              ),
            ),
          const SizedBox(height: AppSpacing.sm),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final p in linkProviders)
                OutlinedButton.icon(
                  onPressed: () => openLink(context, p.uploadUrl),
                  icon: Icon(p.icon, size: 18),
                  label: Text(p.name),
                ),
            ],
          ),
          const SizedBox(height: AppSpacing.sm),
          Text(
            'Accepted links: Google Drive, Dropbox and OneDrive.',
            style: theme.textTheme.bodySmall,
          ),
        ],
      ),
    );
  }
}
