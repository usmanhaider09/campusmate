import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/errors/app_exception.dart';
import '../../core/utils/validators.dart';
import '../../services/firebase_providers.dart';
import '../models/university.dart';

class UniversityRepository {
  UniversityRepository(this._db);

  final FirebaseFirestore _db;

  CollectionReference<Map<String, dynamic>> get _col =>
      _db.collection('universities');

  List<University> _parse(QuerySnapshot<Map<String, dynamic>> snap) {
    final list = snap.docs
        .map((d) => University.fromMap(d.id, d.data()))
        .toList();
    list.sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
    return list;
  }

  /// Active universities, for the signup dropdown.
  Future<List<University>> fetchActive() async {
    try {
      final snap = await _col.get();
      return _parse(snap).where((u) => u.isActive).toList();
    } on FirebaseException catch (e) {
      throw AppException(_message(e));
    }
  }

  /// Every university (active or not), live, for the Super Admin.
  Stream<List<University>> watchAll() => _col.snapshots().map(_parse);

  /// One university, live (null if it does not exist).
  Stream<University?> watchOne(String id) {
    return _col.doc(id).snapshots().map((snap) {
      final data = snap.data();
      if (!snap.exists || data == null) return null;
      return University.fromMap(snap.id, data);
    });
  }

  /// Saves the university's official list of departments.
  Future<void> saveDepartments(
    String universityId,
    List<Department> departments,
  ) async {
    try {
      await _col.doc(universityId).update({
        'departments': [for (final d in departments) d.toMap()],
      });
    } on FirebaseException catch (e) {
      throw AppException(
        e.code == 'permission-denied'
            ? 'The database rejected this request. Publish the latest firestore.rules. Only the admin of this university can change its departments.'
            : _message(e),
      );
    }
  }

  Future<void> create({
    required String name,
    required String emailDomain,
  }) async {
    final domain = Validators.normalizeDomain(emailDomain);
    try {
      final existing = await _col
          .where('emailDomain', isEqualTo: domain)
          .limit(1)
          .get();
      if (existing.docs.isNotEmpty) {
        throw const AppException(
          'A university with this email domain already exists.',
        );
      }
      final uni = University(id: '', name: name.trim(), emailDomain: domain);
      await _col.add(uni.toNewDocument());
    } on FirebaseException catch (e) {
      throw AppException(_message(e));
    }
  }

  Future<void> setActive(String id, bool isActive) async {
    try {
      await _col.doc(id).update({'isActive': isActive});
    } on FirebaseException catch (e) {
      throw AppException(_message(e));
    }
  }

  String _message(FirebaseException e) {
    switch (e.code) {
      case 'permission-denied':
        return 'The database rejected this request. Publish the latest firestore.rules, and make sure your account has the superAdmin role.';
      case 'unavailable':
        return "Can't reach the server. Check your connection and try again.";
      default:
        return 'Database error (${e.code}). Please try again.';
    }
  }
}

final universityRepositoryProvider = Provider<UniversityRepository>((ref) {
  return UniversityRepository(ref.watch(firestoreProvider));
});
