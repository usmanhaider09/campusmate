import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/models/university.dart';
import '../../data/repositories/university_repository.dart';
import '../../services/preferences_provider.dart';
import '../auth/auth_controller.dart';

/// Light, dark or follow the phone. Saved on this device.
class ThemeModeController extends Notifier<ThemeMode> {
  static const _key = 'theme_mode';

  @override
  ThemeMode build() {
    final saved = ref.read(sharedPreferencesProvider).getString(_key);
    return switch (saved) {
      'light' => ThemeMode.light,
      'dark' => ThemeMode.dark,
      _ => ThemeMode.system,
    };
  }

  Future<void> set(ThemeMode mode) async {
    state = mode;
    await ref.read(sharedPreferencesProvider).setString(_key, mode.name);
  }
}

final themeModeProvider = NotifierProvider<ThemeModeController, ThemeMode>(
  ThemeModeController.new,
);

/// The student's university (null if unknown or inactive).
final myUniversityProvider = FutureProvider<University?>((ref) async {
  final id = ref.watch(
    authControllerProvider.select((s) => s.user?.universityId),
  );
  if (id == null) return null;
  final list = await ref.read(universityRepositoryProvider).fetchActive();
  for (final u in list) {
    if (u.id == id) return u;
  }
  return null;
});
