import 'package:cloud_firestore/cloud_firestore.dart';

/// Application-level role stored at `roles/{uid}`.
enum UserRole { user, admin, rider }

/// Status of a rider application stored at `riderRequests/{uid}`.
enum RiderApplicationStatus { none, pending, approved, rejected }

/// A rider's application/profile details.
class RiderApplication {
  const RiderApplication({
    required this.uid,
    required this.name,
    required this.email,
    required this.phone,
    required this.cnic,
    required this.licenseNumber,
    required this.vehicleNumber,
    this.status = RiderApplicationStatus.pending,
    this.active = true,
    this.createdAt,
    this.reviewedAt,
  });

  final String uid;
  final String name;
  final String email;
  final String phone;
  final String cnic;
  final String licenseNumber;
  final String vehicleNumber;
  final RiderApplicationStatus status;
  final bool active;
  final DateTime? createdAt;
  final DateTime? reviewedAt;

  factory RiderApplication.fromMap(String uid, Map<String, dynamic> map) {
    return RiderApplication(
      uid: uid,
      name: map['name'] as String? ?? '',
      email: map['email'] as String? ?? '',
      phone: map['phone'] as String? ?? '',
      cnic: map['cnic'] as String? ?? '',
      licenseNumber: map['licenseNumber'] as String? ?? '',
      vehicleNumber: map['vehicleNumber'] as String? ?? '',
      status: _status(map['status'] as String?),
      active: map['active'] as bool? ?? true,
      createdAt: _date(map['createdAt']),
      reviewedAt: _date(map['reviewedAt']),
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'name': name,
      'email': email,
      'phone': phone,
      'cnic': cnic,
      'licenseNumber': licenseNumber,
      'vehicleNumber': vehicleNumber,
      'status': status.name,
      'active': active,
    };
  }

  static RiderApplicationStatus _status(String? value) {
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

  static DateTime? _date(dynamic value) {
    return value is Timestamp ? value.toDate() : null;
  }
}

/// Resolved access for the signed-in account, used by AuthGate.
class UserAccess {
  const UserAccess({
    required this.role,
    this.riderStatus = RiderApplicationStatus.none,
    this.active = true,
  });

  const UserAccess.user()
    : role = UserRole.user,
      riderStatus = RiderApplicationStatus.none,
      active = true;

  final UserRole role;
  final RiderApplicationStatus riderStatus;
  final bool active;

  bool get isAdmin => active && role == UserRole.admin;
  bool get isRider => active && role == UserRole.rider;
  bool get isDisabled => !active;
  bool get isPendingRider =>
      active &&
      role == UserRole.user &&
      riderStatus == RiderApplicationStatus.pending;
  bool get isRejectedRider =>
      active &&
      role == UserRole.user &&
      riderStatus == RiderApplicationStatus.rejected;

  /// A normal customer who is not in the rider pipeline.
  bool get isCustomer =>
      active &&
      role == UserRole.user &&
      riderStatus != RiderApplicationStatus.pending &&
      riderStatus != RiderApplicationStatus.rejected;
}
