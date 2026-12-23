import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/constants/app_config.dart';
import '../../core/errors/app_exception.dart';
import '../../data/models/university.dart';
import '../../data/models/user_profile.dart';
import '../../data/repositories/auth_repository.dart';
import '../../data/repositories/user_repository.dart';

class AuthState {
  const AuthState({
    this.isInitialized = false,
    this.user,
    this.emailVerified = false,
  });

  /// False until the app has checked for a saved session (splash screen).
  final bool isInitialized;
  final UserProfile? user;
  final bool emailVerified;
}

class AuthController extends Notifier<AuthState> {
  bool _initializing = false;

  @override
  AuthState build() => const AuthState();

  AuthRepository get _repo => ref.read(authRepositoryProvider);

  Future<void> initialize() async {
    if (state.isInitialized || _initializing) return;
    _initializing = true;

    // Keep the splash visible long enough for its animation to play.
    final minSplash = Future.delayed(const Duration(milliseconds: 1800));
    UserProfile? user;
    try {
      user = await _repo.restoreSession();
    } catch (_) {
      user = null;
    }
    await minSplash;

    state = AuthState(
      isInitialized: true,
      user: user,
      emailVerified: user != null && _repo.isEmailVerified,
    );
    _initializing = false;
  }

  /// Each method returns an error message, or null on success.
  Future<String?> signIn({
    required String email,
    required String password,
  }) async {
    try {
      final user = await _repo.signIn(email: email, password: password);
      state = AuthState(
        isInitialized: true,
        user: user,
        emailVerified: _repo.isEmailVerified,
      );
      return null;
    } on AppException catch (e) {
      return e.message;
    } catch (_) {
      return 'Something went wrong. Please try again.';
    }
  }

  Future<String?> signUp({
    required String name,
    required String email,
    required String password,
    required University university,
    required String department,
    required String studentId,
  }) async {
    try {
      final user = await _repo.signUp(
        name: name,
        email: email,
        password: password,
        university: university,
        department: department,
        studentId: studentId,
      );
      state = AuthState(
        isInitialized: true,
        user: user,
        emailVerified: _repo.isEmailVerified,
      );
      return null;
    } on AppException catch (e) {
      return e.message;
    } catch (_) {
      return 'Something went wrong. Please try again.';
    }
  }

  /// Sends the verification email again. Returns an error or null.
  Future<String?> resendVerification() async {
    try {
      await _repo.sendVerificationEmail();
      return null;
    } on AppException catch (e) {
      return e.message;
    } catch (_) {
      return 'Something went wrong. Please try again.';
    }
  }

  /// Returns null once the email is verified (the router then moves on),
  /// otherwise a message to show the user.
  Future<String?> checkEmailVerified() async {
    try {
      final verified = await _repo.reloadAndCheckVerified();
      if (verified) {
        final current = state.user;
        final updated = current == null
            ? null
            : await _repo.claimInviteIfAny(current);
        state = AuthState(
          isInitialized: true,
          user: updated ?? current,
          emailVerified: true,
        );
        return null;
      }
      return 'Not verified yet. Open the link in your email, then try again.';
    } on AppException catch (e) {
      return e.message;
    } catch (_) {
      return 'Could not check right now. Please try again.';
    }
  }

  /// For signed-in students who have not chosen a university yet.
  Future<String?> chooseUniversity(University university) async {
    final user = state.user;
    if (user == null) return 'Please sign in again.';

    if (AppConfig.enforceUniversityEmailDomain &&
        !university.matchesEmail(user.email)) {
      return 'Use your ${university.emailHint} email address to join ${university.name}.';
    }

    try {
      await ref
          .read(userRepositoryProvider)
          .setUniversity(user.uid, university.id);
      state = AuthState(
        isInitialized: true,
        user: user.copyWith(universityId: university.id),
        emailVerified: state.emailVerified,
      );
      return null;
    } on AppException catch (e) {
      return e.message;
    } catch (_) {
      return 'Something went wrong. Please try again.';
    }
  }

  /// Saves the student's name, department, batch and student ID.
  Future<String?> updateProfile({
    required String name,
    required String department,
    required String batch,
    required String studentId,
  }) async {
    final user = state.user;
    if (user == null) return 'Please sign in again.';
    try {
      await ref
          .read(userRepositoryProvider)
          .updateProfile(
            user.uid,
            name: name,
            department: department,
            batch: batch,
            studentId: studentId,
          );
      state = AuthState(
        isInitialized: true,
        user: user.copyWith(
          name: name,
          department: department,
          batch: batch,
          studentId: studentId,
        ),
        emailVerified: state.emailVerified,
      );
      return null;
    } on AppException catch (e) {
      return e.message;
    } catch (_) {
      return 'Something went wrong. Please try again.';
    }
  }

  Future<String?> sendPasswordReset(String email) async {
    try {
      await _repo.sendPasswordReset(email);
      return null;
    } on AppException catch (e) {
      return e.message;
    } catch (_) {
      return 'Something went wrong. Please try again.';
    }
  }

  Future<void> signOut() async {
    await _repo.signOut();
    state = const AuthState(isInitialized: true);
  }
}

final authControllerProvider = NotifierProvider<AuthController, AuthState>(
  AuthController.new,
);
