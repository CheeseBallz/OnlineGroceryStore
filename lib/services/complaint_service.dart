import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';

/// Friendly failure raised by a [ComplaintService].
class ComplaintFailure implements Exception {
  const ComplaintFailure(this.message);

  final String message;

  @override
  String toString() => message;
}

/// Dependency inversion boundary for support complaints.
abstract class ComplaintService {
  Future<void> submitComplaint({
    required String uid,
    required String text,
    Duration timeout = const Duration(seconds: 15),
  });
}

/// Writes one auto-ID document to the `complaints` collection.
class FirestoreComplaintService implements ComplaintService {
  FirestoreComplaintService(this._firestore);

  final FirebaseFirestore _firestore;

  @override
  Future<void> submitComplaint({
    required String uid,
    required String text,
    Duration timeout = const Duration(seconds: 15),
  }) async {
    try {
      await _firestore
          .collection('complaints')
          .add({
            'uid': uid,
            'text': text,
            'createdAt': FieldValue.serverTimestamp(),
          })
          .timeout(timeout);
    } on TimeoutException {
      throw const ComplaintFailure(
        'The request timed out. Check your connection and try again.',
      );
    } on FirebaseException catch (error) {
      switch (error.code) {
        case 'permission-denied':
          throw const ComplaintFailure(
            'You do not have permission to submit this complaint. Please log in again.',
          );
        case 'unavailable':
          throw const ComplaintFailure(
            'The store is unreachable right now. Check your connection and try again.',
          );
        default:
          throw const ComplaintFailure(
            'Could not submit your complaint. Please try again.',
          );
      }
    }
  }
}
