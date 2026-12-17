import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';

import '../models/complaint.dart';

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

  Stream<List<Complaint>> watchAllComplaints() =>
      const Stream<List<Complaint>>.empty();

  Future<void> markResolved(String id) => throw UnimplementedError();
}

/// Firestore implementation at `complaints/{autoId}`.
class FirestoreComplaintService implements ComplaintService {
  FirestoreComplaintService(this._firestore);

  final FirebaseFirestore _firestore;

  CollectionReference<Map<String, dynamic>> get _complaints =>
      _firestore.collection('complaints');

  @override
  Future<void> submitComplaint({
    required String uid,
    required String text,
    Duration timeout = const Duration(seconds: 15),
  }) async {
    try {
      await _complaints
          .add({
            'uid': uid,
            'text': text,
            'resolved': false,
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

  @override
  Stream<List<Complaint>> watchAllComplaints() {
    return _complaints.snapshots().map((snapshot) {
      final complaints = snapshot.docs
          .map((doc) => Complaint.fromMap(doc.id, doc.data()))
          .toList();
      complaints.sort((a, b) {
        if (a.resolved != b.resolved) {
          return a.resolved ? 1 : -1;
        }
        final aDate = a.createdAt;
        final bDate = b.createdAt;
        if (aDate == null && bDate == null) {
          return 0;
        }
        if (aDate == null) {
          return 1;
        }
        if (bDate == null) {
          return -1;
        }
        return bDate.compareTo(aDate);
      });
      return complaints;
    });
  }

  @override
  Future<void> markResolved(String id) async {
    try {
      await _complaints.doc(id).set({
        'resolved': true,
        'resolvedAt': FieldValue.serverTimestamp(),
      }, SetOptions(merge: true));
    } on FirebaseException catch (error) {
      if (error.code == 'permission-denied') {
        throw const ComplaintFailure(
          'Only an admin can resolve complaints.',
        );
      }
      throw const ComplaintFailure(
        'Could not mark this complaint resolved. Please retry.',
      );
    }
  }
}
