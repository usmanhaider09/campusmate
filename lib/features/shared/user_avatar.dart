import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/repositories/photo_repository.dart';
import '../auth/auth_controller.dart';

/// The signed-in user's profile picture (null when there is none).
final myPhotoProvider = StreamProvider.autoDispose<Uint8List?>((ref) {
  final uid = ref.watch(authControllerProvider.select((s) => s.user?.uid));
  if (uid == null) return Stream.value(null);
  return ref.watch(photoRepositoryProvider).watch(uid);
});

/// A round avatar: the profile picture, or the first letter of the name on
/// the same coloured circle as before.
class UserAvatar extends ConsumerWidget {
  const UserAvatar({
    super.key,
    required this.initial,
    required this.size,
    required this.color,
    required this.onColor,
    this.textStyle,
    this.shadows,
  });

  final String initial;
  final double size;
  final Color color;
  final Color onColor;
  final TextStyle? textStyle;
  final List<BoxShadow>? shadows;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final photo = ref.watch(myPhotoProvider).value;

    final letter = Text(initial, style: textStyle?.copyWith(color: onColor));

    return Container(
      height: size,
      width: size,
      alignment: Alignment.center,
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: color,
        boxShadow: shadows,
      ),
      child: photo == null
          ? letter
          : Image.memory(
              photo,
              width: size,
              height: size,
              fit: BoxFit.cover,
              gaplessPlayback: true,
              errorBuilder: (context, error, stack) => letter,
            ),
    );
  }
}
