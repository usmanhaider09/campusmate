import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';

import '../../core/errors/app_exception.dart';
import '../../data/repositories/photo_repository.dart';
import '../auth/auth_controller.dart';
import '../shared/user_avatar.dart';

enum _PhotoAction { gallery, camera, remove }

/// Lets the user choose, take or remove their profile picture.
Future<void> showChangePhotoSheet(BuildContext context, WidgetRef ref) async {
  final hasPhoto = ref.read(myPhotoProvider).value != null;

  final action = await showModalBottomSheet<_PhotoAction>(
    context: context,
    showDragHandle: true,
    builder: (context) => SafeArea(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          ListTile(
            leading: const Icon(Icons.photo_library_outlined),
            title: const Text('Choose from gallery'),
            onTap: () => Navigator.of(context).pop(_PhotoAction.gallery),
          ),
          ListTile(
            leading: const Icon(Icons.photo_camera_outlined),
            title: const Text('Take a photo'),
            onTap: () => Navigator.of(context).pop(_PhotoAction.camera),
          ),
          if (hasPhoto)
            ListTile(
              leading: const Icon(Icons.delete_outline),
              title: const Text('Remove picture'),
              onTap: () => Navigator.of(context).pop(_PhotoAction.remove),
            ),
        ],
      ),
    ),
  );
  if (action == null || !context.mounted) return;

  final uid = ref.read(authControllerProvider).user?.uid;
  if (uid == null) return;
  final repo = ref.read(photoRepositoryProvider);
  final messenger = ScaffoldMessenger.of(context);

  void say(String text) => messenger
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(text)));

  try {
    if (action == _PhotoAction.remove) {
      await repo.remove(uid);
      say('Profile picture removed');
      return;
    }

    // A small picture is enough for an avatar, and keeps the database light.
    final file = await ImagePicker().pickImage(
      source: action == _PhotoAction.camera
          ? ImageSource.camera
          : ImageSource.gallery,
      maxWidth: 256,
      maxHeight: 256,
      imageQuality: 70,
    );
    if (file == null) return; // cancelled
    final bytes = await file.readAsBytes();
    await repo.save(uid, bytes);
    say('Profile picture updated');
  } on AppException catch (e) {
    say(e.message);
  } catch (_) {
    say('Could not open the picture. Please try again.');
  }
}
