import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';

import '../models/complaint.dart';
import '../utils/validators.dart';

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

  /// Same as [submitComplaint], also returning the stable ticket code.
  Future<String?> submitComplaintWithCode({
    required String uid,
    required String text,
    Duration timeout = const Duration(seconds: 15),
  }) async {
    await submitComplaint(uid: uid, text: text, timeout: timeout);
    return null;
  }

  Stream<List<Complaint>> watchAllComplaints() =>
      const Stream<List<Complaint>>.empty();

  /// The signed-in customer's own complaint history.
  Stream<List<Complaint>> watchCustomerComplaints(String uid) =>
      const Stream<List<Complaint>>.empty();

  /// Live document stream for an owner/admin viewing one complaint.
  Stream<Complaint?> watchComplaint(String id) => const Stream<Complaint?>.empty();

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
    await _submit(uid: uid, text: text, timeout: timeout);
  }

  @override
  Future<String?> submitComplaintWithCode({
    required String uid,
    required String text,
    Duration timeout = const Duration(seconds: 15),
  }) {
    return _submit(uid: uid, text: text, timeout: timeout);
  }

  Future<String> _submit({
    required String uid,
    required String text,
    required Duration timeout,
  }) async {
    final cleanText = text.trim();
    final validationError = Validators.complaint(cleanText);
    if (validationError != null) {
      throw ComplaintFailure(validationError);
    }

    final ref = _complaints.doc();
    final ticketCode = _ticketCodeFor(ref.id);
    try {
      await ref
          .set({
            'uid': uid,
            'text': cleanText,
            'ticketCode': ticketCode,
            'resolved': false,
            'createdAt': FieldValue.serverTimestamp(),
          })
          .timeout(timeout);
      return ticketCode;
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

  String _ticketCodeFor(String id) {
    final cleaned = id.replaceAll(RegExp(r'[^A-Za-z0-9]'), '').toUpperCase();
    final suffix = cleaned.length >= 8
        ? cleaned.substring(0, 8)
        : cleaned.padRight(8, '0');
    return 'CMP-$suffix';
  }

  List<Complaint> _parse(QuerySnapshot<Map<String, dynamic>> snapshot) {
    final complaints = <Complaint>[];
    for (final doc in snapshot.docs) {
      try {
        complaints.add(Complaint.fromMap(doc.id, doc.data()));
      } catch (_) {
        // Isolate malformed complaint documents from the shared stream.
      }
    }
    return complaints;
  }

  void _sortNewestFirst(List<Complaint> complaints) {
    complaints.sort((a, b) {
      final aDate = a.createdAt;
      final bDate = b.createdAt;
      if (aDate == null && bDate == null) {
        return b.id.compareTo(a.id);
      }
      if (aDate == null) {
        return 1;
      }
      if (bDate == null) {
        return -1;
      }
      return bDate.compareTo(aDate);
    });
  }

  @override
  Stream<List<Complaint>> watchAllComplaints() {
    return _complaints.snapshots().map((snapshot) {
      final complaints = _parse(snapshot);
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
  Stream<List<Complaint>> watchCustomerComplaints(String uid) {
    return _complaints.where('uid', isEqualTo: uid).snapshots().map((snapshot) {
      final complaints = _parse(snapshot);
      _sortNewestFirst(complaints);
      return complaints;
    });
  }

  @override
  Stream<Complaint?> watchComplaint(String id) {
    if (id.trim().isEmpty) {
      return Stream<Complaint?>.value(null);
    }
    return _complaints.doc(id).snapshots().map((doc) {
      final data = doc.data();
      if (!doc.exists || data == null) {
        return null;
      }
      try {
        return Complaint.fromMap(doc.id, data);
      } catch (_) {
        return null;
      }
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
        throw const ComplaintFailure('Only an admin can resolve complaints.');
      }
      throw const ComplaintFailure(
        'Could not mark this complaint resolved. Please retry.',
      );
    }
  }
}
