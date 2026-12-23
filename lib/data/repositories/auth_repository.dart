import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/constants/app_config.dart';
import '../../core/constants/user_role.dart';
import '../../core/errors/app_exception.dart';
import '../../core/utils/student_id.dart';
import '../../services/firebase_providers.dart';
import '../models/university.dart';
import '../models/user_profile.dart';
import 'student_id_locks.dart';

class AuthRepository {
  AuthRepository(this._auth, this._db) : _locks = StudentIdLocks(_db);

  final FirebaseAuth _auth;
  final FirebaseFirestore _db;
  final StudentIdLocks _locks;

  bool verificationEmailFailed = false;

  CollectionReference<Map<String, dynamic>> get _users =>
      _db.collection('users');

  bool get isEmailVerified => _auth.currentUser?.emailVerified ?? false;

  /// Called on app start. Returns the saved user, or null if signed out.
  Future<UserProfile?> restoreSession() async {
    final user = await _auth.authStateChanges().first;
    if (user == null) return null;

    // Refresh the account so a verification done in the browser is noticed.
    try {
      await user.reload();
    } on FirebaseAuthException catch (e) {
      const dead = {'user-token-expired', 'user-not-found', 'user-disabled'};
      if (dead.contains(e.code)) {
        await _auth.signOut();
        return null;
      }
      // Offline or temporary problem: continue with the saved session.
    }

    try {
      return await _loadOrCreateProfile(_auth.currentUser ?? user);
    } on AppException {
      return null;
    }
  }

  Future<UserProfile> signIn({
    required String email,
    required String password,
  }) async {
    try {
      final cred = await _auth.signInWithEmailAndPassword(
        email: email.trim(),
        password: password,
      );
      return await _loadOrCreateProfile(cred.user!);
    } on FirebaseAuthException catch (e) {
      throw AppException(_authMessage(e));
    } on FirebaseException catch (e) {
      throw AppException(_dbMessage(e));
    }
  }

  Future<UserProfile> signUp({
    required String name,
    required String email,
    required String password,
    required University university,
    String department = '',
    String studentId = '',
  }) async {
    if (AppConfig.enforceUniversityEmailDomain &&
        !university.matchesEmail(email)) {
      throw AppException(
        'Use your ${university.emailHint} email address to join ${university.name}.',
      );
    }

    // "24-abb cs 0036" and "24ABBCS0036" are the same student ID.
    final cleanStudentId = StudentId.normalize(studentId);
    if (cleanStudentId.isNotEmpty && !StudentId.isValid(cleanStudentId)) {
      throw const AppException(
        'This student ID looks invalid. Use 4 to 30 letters and numbers.',
      );
    }

    // Store the official department name, so "CS" and "Computer Science"
    // never become two departments.
    final cleanDepartment =
        university.resolveDepartment(department) ?? department.trim();

    try {
      final cred = await _auth.createUserWithEmailAndPassword(
        email: email.trim(),
        password: password,
      );
      final user = cred.user!;
      final profile = UserProfile(
        uid: user.uid,
        name: name.trim(),
        email: email.trim(),
        role: UserRole.student,
        universityId: university.id,
        department: cleanDepartment,
        studentId: cleanStudentId,
      );
      try {
        await user.updateDisplayName(name.trim());

        // The profile and the student ID lock are saved together: if
        // another student already holds this ID, nothing is saved.
        final batch = _db.batch();
        batch.set(_users.doc(user.uid), profile.toNewDocument());
        if (cleanStudentId.isNotEmpty) {
          _locks.create(
            batch,
            uid: user.uid,
            universityId: university.id,
            studentId: cleanStudentId,
          );
        }
        await batch.commit();
      } on FirebaseException catch (e) {
        // Remove the half-made account so the person can try again.
        await _discardNewAccount(user);
        if (e.code == 'permission-denied' && cleanStudentId.isNotEmpty) {
          throw AppException(
            'This student ID is already registered at ${university.name}. '
            'If it is yours, contact your university admin. '
            '(If you are sure it is new, publish the latest firestore.rules.)',
          );
        }
        throw AppException(_dbMessage(e));
      }

      // Best effort: if this fails the user can press "Resend" on the
      // verification screen.
      try {
        await user.sendEmailVerification();
        verificationEmailFailed = false;
      } catch (_) {
        verificationEmailFailed = true;
      }

      return profile;
    } on FirebaseAuthException catch (e) {
      throw AppException(_authMessage(e));
    }
  }

  /// Deletes an account whose profile could not be saved.
  Future<void> _discardNewAccount(User user) async {
    try {
      await user.delete();
    } catch (_) {
      await _auth.signOut();
    }
  }

  Future<void> sendVerificationEmail() async {
    final user = _auth.currentUser;
    if (user == null) throw const AppException('Please sign in again.');
    try {
      await user.sendEmailVerification();
      verificationEmailFailed = false;
    } on FirebaseAuthException catch (e) {
      throw AppException(_authMessage(e));
    }
  }

  /// Refreshes the account and returns whether the email is now verified.
  Future<bool> reloadAndCheckVerified() async {
    final user = _auth.currentUser;
    if (user == null) return false;
    try {
      await user.reload();
    } on FirebaseAuthException catch (e) {
      throw AppException(_authMessage(e));
    }
    return _auth.currentUser?.emailVerified ?? false;
  }

  Future<void> sendPasswordReset(String email) async {
    try {
      await _auth.sendPasswordResetEmail(email: email.trim());
    } on FirebaseAuthException catch (e) {
      // Do not reveal whether an account exists for this email.
      if (e.code == 'user-not-found') return;
      throw AppException(_authMessage(e));
    }
  }

  Future<void> signOut() => _auth.signOut();

  /// Loads users/{uid}. If the document is missing (for example a signup
  /// that stopped half way) a normal student profile is created.
  Future<UserProfile> _loadOrCreateProfile(User user) async {
    final ref = _users.doc(user.uid);
    final snap = await ref.get();

    if (!snap.exists) {
      final fallbackName = (user.displayName?.trim().isNotEmpty ?? false)
          ? user.displayName!.trim()
          : (user.email ?? '').split('@').first;
      final profile = UserProfile(
        uid: user.uid,
        name: fallbackName,
        email: user.email ?? '',
        role: UserRole.student,
      );
      await ref.set(profile.toNewDocument());
      return profile;
    }

    final profile = UserProfile.fromMap(user.uid, snap.data()!);
    if (!profile.isActive) {
      await _auth.signOut();
      throw const AppException(
        'This account has been suspended. Contact your university admin.',
      );
    }

    // Older accounts get their student ID lock now (best effort).
    final ensured = await _locks.ensureForExisting(profile);
    return claimInviteIfAny(ensured);
  }

  /// If an admin invited this (verified) email as a teacher or university
  /// admin, applies that role. Safe to call any time: it returns the same
  /// profile when there is nothing to claim or the claim is not allowed.
  Future<UserProfile> claimInviteIfAny(UserProfile profile) async {
    if (profile.role != UserRole.student) return profile;
    final user = _auth.currentUser;
    if (user == null || !user.emailVerified) return profile;
    final email = (user.email ?? profile.email).trim().toLowerCase();
    if (email.isEmpty) return profile;

    try {
      // The security rules read "email_verified" from the sign-in token, so
      // refresh it in case the email was verified a moment ago.
      await user.getIdToken(true);

      final inviteRef = _db.collection('invites').doc(email);
      final data = (await inviteRef.get()).data();
      if (data == null || data['status'] != 'pending') return profile;

      final role = UserRole.fromValue(data['role'] as String?);
      final universityId = data['universityId'] as String?;
      if (role == UserRole.student ||
          role == UserRole.superAdmin ||
          universityId == null) {
        return profile;
      }

      final batch = _db.batch();
      batch.update(_users.doc(profile.uid), {
        'role': role.value,
        'universityId': universityId,
        'updatedAt': FieldValue.serverTimestamp(),
      });
      batch.update(inviteRef, {
        'status': 'claimed',
        'claimedBy': profile.uid,
        'claimedAt': FieldValue.serverTimestamp(),
      });
      await batch.commit();

      final fresh = (await _users.doc(profile.uid).get()).data();
      return fresh == null ? profile : UserProfile.fromMap(profile.uid, fresh);
    } on FirebaseException {
      // No invite, offline, or not allowed: carry on as a student.
      return profile;
    }
  }

  String _authMessage(FirebaseAuthException e) {
    switch (e.code) {
      case 'invalid-credential':
      case 'invalid-login-credentials':
      case 'wrong-password':
      case 'user-not-found':
        return 'The email or password is incorrect. Check both and try again, or reset your password.';
      case 'invalid-email':
        return 'Enter a valid email, e.g. you@university.edu.';
      case 'email-already-in-use':
        return 'An account with this email already exists. Try signing in instead.';
      case 'weak-password':
        return 'That password is too weak. Use 8+ characters, a number and a symbol.';
      case 'user-disabled':
        return 'This account has been disabled. Contact your university admin.';
      case 'too-many-requests':
        return 'Too many attempts. Please wait a few minutes and try again.';
      case 'network-request-failed':
        return 'No internet connection. Check your connection and try again.';
      case 'operation-not-allowed':
        return 'Email sign-in is not enabled for this project yet.';
      default:
        return 'Something went wrong (${e.code}). Please try again.';
    }
  }

  String _dbMessage(FirebaseException e) {
    switch (e.code) {
      case 'permission-denied':
        return 'The database rejected this request. Publish the latest firestore.rules in the Firebase console.';
      case 'unavailable':
        return "Can't reach the server. Check your connection and try again.";
      default:
        return 'Database error (${e.code}). Please try again.';
    }
  }
}

final authRepositoryProvider = Provider<AuthRepository>((ref) {
  return AuthRepository(
    ref.watch(firebaseAuthProvider),
    ref.watch(firestoreProvider),
  );
});
