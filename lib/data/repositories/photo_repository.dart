import 'dart:convert';
import 'dart:typed_data';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/errors/app_exception.dart';
import '../../services/firebase_providers.dart';

/// A profile picture is a small JPEG kept as text in userPhotos/{uid}.
/// (Firebase Storage needs a paid plan, so it is not used.)
class PhotoRepository {
  PhotoRepository(this._db);

  final FirebaseFirestore _db;

  /// A picture bigger than this is refused.
  static const maxBytes = 150 * 1024;

  DocumentReference<Map<String, dynamic>> _doc(String uid) =>
      _db.collection('userPhotos').doc(uid);

  Stream<Uint8List?> watch(String uid) {
    return _doc(uid).snapshots().map((snap) {
      final text = snap.data()?['data'];
      if (text is! String || text.isEmpty) return null;
      try {
        return base64Decode(text);
      } catch (_) {
        return null;
      }
    });
  }

  Future<void> save(String uid, Uint8List bytes) async {
    if (bytes.length > maxBytes) {
      throw const AppException(
        'This picture is too big. Choose a smaller one.',
      );
    }
    try {
      await _doc(uid).set({
        'data': base64Encode(bytes),
        'updatedAt': FieldValue.serverTimestamp(),
      });
    } on FirebaseException catch (e) {
      throw AppException(_message(e));
    }
  }

  Future<void> remove(String uid) async {
    try {
      await _doc(uid).delete();
    } on FirebaseException catch (e) {
      throw AppException(_message(e));
    }
  }

  String _message(FirebaseException e) {
    switch (e.code) {
      case 'permission-denied':
        return 'The database rejected this picture. Publish the latest firestore.rules.';
      case 'unavailable':
        return "Can't reach the server. Check your connection and try again.";
      default:
        return 'Could not save the picture (${e.code}).';
    }
  }
}

final photoRepositoryProvider = Provider<PhotoRepository>((ref) {
  return PhotoRepository(ref.watch(firestoreProvider));
});
