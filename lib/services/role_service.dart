import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';

import '../models/role_models.dart';
import '../utils/validators.dart';

/// Friendly failure raised by a [RoleService].
class RoleFailure implements Exception {
  const RoleFailure(this.message);

  final String message;

  @override
  String toString() => message;
}

/// Dependency inversion boundary for roles, rider applications and riders.
abstract class RoleService {
  /// Resolves the current role and rider-application state once.
  Future<UserAccess> resolveAccess(String uid);

  /// Reads one rider application for the rejected-rider reapply flow.
  Future<RiderApplication?> fetchApplication(String uid);

  /// Watches one rider application, including self-managed online status.
  Stream<RiderApplication?> watchApplication(String uid);

  /// Watches role and rider-application documents so AuthGate can react to
  /// approval, rejection or disabling without requiring a logout.
  Stream<UserAccess> watchAccess(String uid);

  /// All rider applications, newest first.
  Stream<List<RiderApplication>> watchApplications();

  /// Approved riders only.
  Stream<List<RiderApplication>> watchApprovedRiders();

  Future<void> approveRider({
    required RiderApplication application,
    required String adminUid,
  });

  Future<void> rejectRider({
    required RiderApplication application,
    required String adminUid,
  });

  Future<void> reapplyRider(RiderApplication application);

  Future<void> setRiderActive({required String uid, required bool active});

  /// Lets an approved rider go online or offline for new delivery work.
  Future<void> setRiderOnline({required String uid, required bool online});
}

/// Firestore implementation of [RoleService].
class FirestoreRoleService implements RoleService {
  FirestoreRoleService(this._firestore);

  final FirebaseFirestore _firestore;

  CollectionReference<Map<String, dynamic>> get _roles =>
      _firestore.collection('roles');
  CollectionReference<Map<String, dynamic>> get _requests =>
      _firestore.collection('riderRequests');

  @override
  Future<UserAccess> resolveAccess(String uid) async {
    try {
      final results = await Future.wait([
        _roles.doc(uid).get(),
        _requests.doc(uid).get(),
      ]);
      return _buildAccess(results[0], results[1]);
    } on FirebaseException {
      throw const RoleFailure(
        'Could not load your account permissions. Check your connection.',
      );
    }
  }

  @override
  Future<RiderApplication?> fetchApplication(String uid) async {
    try {
      final snapshot = await _requests.doc(uid).get();
      if (!snapshot.exists || snapshot.data() == null) {
        return null;
      }
      return RiderApplication.fromMap(uid, snapshot.data()!);
    } on FirebaseException {
      throw const RoleFailure(
        'Could not load your rider application. Check your connection.',
      );
    }
  }

  @override
  Stream<RiderApplication?> watchApplication(String uid) {
    if (uid.trim().isEmpty) {
      return Stream<RiderApplication?>.value(null);
    }
    return _requests.doc(uid).snapshots().map((snapshot) {
      final data = snapshot.data();
      if (!snapshot.exists || data == null) {
        return null;
      }
      try {
        return RiderApplication.fromMap(uid, data);
      } catch (_) {
        return null;
      }
    });
  }

  @override
  Stream<UserAccess> watchAccess(String uid) {
    final controller = StreamController<UserAccess>();
    DocumentSnapshot<Map<String, dynamic>>? roleSnapshot;
    DocumentSnapshot<Map<String, dynamic>>? requestSnapshot;
    var roleReady = false;
    var requestReady = false;

    void emitIfReady() {
      if (!roleReady || !requestReady || controller.isClosed) {
        return;
      }
      controller.add(_buildAccess(roleSnapshot, requestSnapshot));
    }

    final roleSub = _roles
        .doc(uid)
        .snapshots()
        .listen(
          (snapshot) {
            roleSnapshot = snapshot;
            roleReady = true;
            emitIfReady();
          },
          onError: (Object error) {
            if (!controller.isClosed) {
              controller.addError(
                const RoleFailure(
                  'Could not load your account permissions. Check your connection.',
                ),
              );
            }
          },
        );

    final requestSub = _requests
        .doc(uid)
        .snapshots()
        .listen(
          (snapshot) {
            requestSnapshot = snapshot;
            requestReady = true;
            emitIfReady();
          },
          onError: (Object error) {
            if (!controller.isClosed) {
              controller.addError(
                const RoleFailure(
                  'Could not load your rider application. Check your connection.',
                ),
              );
            }
          },
        );

    controller.onCancel = () {
      roleSub.cancel();
      requestSub.cancel();
    };
    return controller.stream;
  }

  UserAccess _buildAccess(
    DocumentSnapshot<Map<String, dynamic>>? roleSnapshot,
    DocumentSnapshot<Map<String, dynamic>>? requestSnapshot,
  ) {
    final roleData = roleSnapshot?.data();
    if (roleData != null) {
      final rawRole = roleData['role'];
      final rawActive = roleData['active'];
      final roleName = rawRole is String ? rawRole : null;
      final active = rawActive is bool ? rawActive : true;
      if (roleName == 'admin') {
        return UserAccess(role: UserRole.admin, active: active);
      }
      if (roleName == 'rider') {
        return UserAccess(role: UserRole.rider, active: active);
      }
    }

    final requestData = requestSnapshot?.data();
    if (requestData != null) {
      final rawStatus = requestData['status'];
      final status = _status(rawStatus is String ? rawStatus : null);
      if (status == RiderApplicationStatus.pending) {
        return const UserAccess(
          role: UserRole.user,
          riderStatus: RiderApplicationStatus.pending,
        );
      }
      if (status == RiderApplicationStatus.rejected) {
        return const UserAccess(
          role: UserRole.user,
          riderStatus: RiderApplicationStatus.rejected,
        );
      }
      if (status == RiderApplicationStatus.approved) {
        // The role document is normally written with approval. If it is
        // missing, keep the rider in the pending state instead of granting
        // access by accident.
        return const UserAccess(
          role: UserRole.user,
          riderStatus: RiderApplicationStatus.pending,
        );
      }
    }

    return const UserAccess.user();
  }

  List<RiderApplication> _parseApplications(
    QuerySnapshot<Map<String, dynamic>> snapshot,
  ) {
    final applications = <RiderApplication>[];
    for (final doc in snapshot.docs) {
      try {
        applications.add(RiderApplication.fromMap(doc.id, doc.data()));
      } catch (_) {
        // A malformed application must not break the whole admin stream.
      }
    }
    return applications;
  }

  @override
  Stream<List<RiderApplication>> watchApplications() {
    return _requests.snapshots().map((snapshot) {
      final applications = _parseApplications(snapshot);
      applications.sort((a, b) {
        final aDate = a.createdAt;
        final bDate = b.createdAt;
        if (aDate == null && bDate == null) {
          return a.name.compareTo(b.name);
        }
        if (aDate == null) {
          return 1;
        }
        if (bDate == null) {
          return -1;
        }
        return bDate.compareTo(aDate);
      });
      return applications;
    });
  }

  @override
  Stream<List<RiderApplication>> watchApprovedRiders() {
    return _requests.where('status', isEqualTo: 'approved').snapshots().map((
      snapshot,
    ) {
      final riders = _parseApplications(snapshot);
      riders.sort(
        (a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()),
      );
      return riders;
    });
  }

  @override
  Future<void> approveRider({
    required RiderApplication application,
    required String adminUid,
  }) async {
    try {
      final batch = _firestore.batch();
      batch.set(_roles.doc(application.uid), {
        'role': 'rider',
        'active': true,
        'updatedAt': FieldValue.serverTimestamp(),
      }, SetOptions(merge: true));
      batch.set(_requests.doc(application.uid), {
        'status': 'approved',
        'active': true,
        'isOnline': false,
        'reviewedBy': adminUid,
        'reviewedAt': FieldValue.serverTimestamp(),
        'updatedAt': FieldValue.serverTimestamp(),
      }, SetOptions(merge: true));
      await batch.commit();
    } on FirebaseException catch (error) {
      throw RoleFailure(_message(error, 'Could not approve this rider.'));
    }
  }

  @override
  Future<void> rejectRider({
    required RiderApplication application,
    required String adminUid,
  }) async {
    try {
      await _requests.doc(application.uid).set({
        'status': 'rejected',
        'isOnline': false,
        'reviewedBy': adminUid,
        'reviewedAt': FieldValue.serverTimestamp(),
        'updatedAt': FieldValue.serverTimestamp(),
      }, SetOptions(merge: true));
    } on FirebaseException catch (error) {
      throw RoleFailure(_message(error, 'Could not reject this application.'));
    }
  }

  @override
  Future<void> reapplyRider(RiderApplication application) async {
    final name = application.name.trim();
    final email = application.email.trim();
    final phone = Validators.normalizeDigits(application.phone);
    final cnic = Validators.normalizeDigits(application.cnic);
    final licenseNumber = application.licenseNumber.trim();
    final vehicleNumber = application.vehicleNumber.trim();
    final validationError =
        Validators.name(name) ??
        Validators.email(email) ??
        Validators.phone(phone) ??
        Validators.cnic(cnic) ??
        Validators.licenseNumber(licenseNumber) ??
        Validators.vehicleNumber(vehicleNumber);
    if (validationError != null) {
      throw RoleFailure(validationError);
    }
    try {
      await _firestore.runTransaction((transaction) async {
        final ref = _requests.doc(application.uid);
        final snapshot = await transaction.get(ref);
        if (!snapshot.exists) {
          throw const RoleFailure(
            'Your rider application was not found. Please contact support.',
          );
        }
        if (snapshot.data()?['status'] != 'rejected') {
          throw const RoleFailure(
            'Only a rejected application can be re-submitted.',
          );
        }
        // Update only the reviewed application fields; never accept arbitrary
        // keys or replace server-owned timestamps from the client. Phone/CNIC
        // are stored as digits to match the Firestore rules schema.
        transaction.update(ref, {
          'name': name,
          'email': email,
          'phone': phone,
          'cnic': cnic,
          'licenseNumber': licenseNumber,
          'vehicleNumber': vehicleNumber,
          'status': 'pending',
          'active': true,
          'isOnline': false,
          'reviewedBy': null,
          'reviewedAt': null,
          'updatedAt': FieldValue.serverTimestamp(),
        });
      });
    } on RoleFailure {
      rethrow;
    } on FirebaseException catch (error) {
      throw RoleFailure(
        _message(error, 'Could not re-submit your application.'),
      );
    } catch (_) {
      throw const RoleFailure('Could not re-submit your application.');
    }
  }

  @override
  Future<void> setRiderActive({
    required String uid,
    required bool active,
  }) async {
    try {
      final batch = _firestore.batch();
      batch.set(_roles.doc(uid), {
        'active': active,
        'updatedAt': FieldValue.serverTimestamp(),
      }, SetOptions(merge: true));
      batch.set(_requests.doc(uid), {
        'active': active,
        if (!active) 'isOnline': false,
        'updatedAt': FieldValue.serverTimestamp(),
      }, SetOptions(merge: true));
      await batch.commit();
    } on FirebaseException catch (error) {
      throw RoleFailure(
        _message(error, 'Could not change this rider\'s status.'),
      );
    }
  }

  @override
  Future<void> setRiderOnline({
    required String uid,
    required bool online,
  }) async {
    try {
      // Riders cannot go offline while they still have an active delivery.
      // Admin disablement uses setRiderActive instead, so it can still override.
      if (!online) {
        final ordersSnapshot = await _firestore
            .collection('orders')
            .where('riderId', isEqualTo: uid)
            .get();
        final hasActiveDelivery = ordersSnapshot.docs.any(
          (doc) => doc.data()['status'] == 'assigned',
        );
        if (hasActiveDelivery) {
          throw const RoleFailure(
            'Finish or return your active deliveries before going offline.',
          );
        }
      }
      await _requests.doc(uid).update({
        'isOnline': online,
        'updatedAt': FieldValue.serverTimestamp(),
      });
    } on RoleFailure {
      rethrow;
    } on FirebaseException catch (error) {
      if (error.code == 'permission-denied') {
        throw const RoleFailure(
          'Your rider account is not eligible to change availability.',
        );
      }
      if (error.code == 'not-found') {
        throw const RoleFailure(
          'Your rider profile was not found. Please contact support.',
        );
      }
      throw RoleFailure(_message(error, 'Could not update your availability.'));
    } catch (_) {
      throw const RoleFailure('Could not update your availability.');
    }
  }

  RiderApplicationStatus _status(String? value) {
    switch (value) {
      case 'pending':
        return RiderApplicationStatus.pending;
      case 'approved':
        return RiderApplicationStatus.approved;
      case 'rejected':
        return RiderApplicationStatus.rejected;
      default:
        return RiderApplicationStatus.none;
    }
  }

  String _message(FirebaseException error, String fallback) {
    if (error.code == 'permission-denied') {
      return 'Only an admin can perform this action.';
    }
    if (error.code == 'unavailable') {
      return 'The store is unreachable right now. Check your connection.';
    }
    return fallback;
  }
}
