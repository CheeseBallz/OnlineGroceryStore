import 'package:cloud_firestore/cloud_firestore.dart';

/// The profile document stored at `users/{uid}`.
class UserProfile {
  const UserProfile({
    required this.name,
    required this.email,
    this.username = '',
    this.phone = '',
    this.address = '',
    this.createdAt,
  });

  final String name;
  final String email;
  final String username;

  /// Required before checkout; may be added later from the profile.
  final String phone;

  /// Saved delivery address shown as "Deliver to" on the customer home.
  final String address;

  final DateTime? createdAt;

  factory UserProfile.fromMap(Map<String, dynamic> map) {
    final createdAtValue = map['createdAt'];
    return UserProfile(
      name: map['name'] as String? ?? '',
      email: map['email'] as String? ?? '',
      username: map['username'] as String? ?? '',
      phone: map['phone'] as String? ?? '',
      address: map['address'] as String? ?? '',
      createdAt: createdAtValue is Timestamp ? createdAtValue.toDate() : null,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'name': name,
      'email': email,
      'username': username,
      'phone': phone,
      'address': address,
    };
  }
}
