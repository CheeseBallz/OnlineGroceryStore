import 'package:cloud_firestore/cloud_firestore.dart';

/// A support complaint stored at `complaints/{id}`.
class Complaint {
  const Complaint({
    required this.id,
    required this.uid,
    required this.text,
    this.resolved = false,
    this.createdAt,
    this.resolvedAt,
  });

  final String id;
  final String uid;
  final String text;
  final bool resolved;
  final DateTime? createdAt;
  final DateTime? resolvedAt;

  factory Complaint.fromMap(String id, Map<String, dynamic> map) {
    return Complaint(
      id: id,
      uid: map['uid'] as String? ?? '',
      text: map['text'] as String? ?? '',
      resolved: map['resolved'] as bool? ?? false,
      createdAt: _date(map['createdAt']),
      resolvedAt: _date(map['resolvedAt']),
    );
  }

  static DateTime? _date(dynamic value) {
    return value is Timestamp ? value.toDate() : null;
  }
}
