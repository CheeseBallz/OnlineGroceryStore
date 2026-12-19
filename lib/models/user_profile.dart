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
    return UserProfile(
      name: _string(map['name']),
      email: _string(map['email']),
      username: _string(map['username']),
      phone: _string(map['phone']),
      address: _string(map['address']),
      createdAt: _date(map['createdAt']),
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

  static String _string(dynamic value) {
    return value is String ? value : '';
  }

  static DateTime? _date(dynamic value) {
    if (value is Timestamp) {
      return value.toDate();
    }
    if (value is DateTime) {
      return value;
    }
    return null;
  }
}
