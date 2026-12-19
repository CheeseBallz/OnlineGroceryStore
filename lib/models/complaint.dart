import 'package:cloud_firestore/cloud_firestore.dart';

/// A support complaint stored at `complaints/{id}`.
class Complaint {
  const Complaint({
    required this.id,
    required this.uid,
    required this.text,
    this.ticketCode = '',
    this.resolved = false,
    this.createdAt,
    this.resolvedAt,
  });

  final String id;
  final String uid;
  final String text;

  /// Stable human-readable ticket code generated once at creation.
  final String ticketCode;

  final bool resolved;
  final DateTime? createdAt;
  final DateTime? resolvedAt;

  /// Ticket code for new complaints, with a legacy fallback for old documents
  /// that were created before ticket codes existed.
  String displayCode(int fallbackNumber) {
    final code = ticketCode.trim();
    return code.isNotEmpty ? code : '#$fallbackNumber';
  }

  factory Complaint.fromMap(String id, Map<String, dynamic> map) {
    return Complaint(
      id: id,
      uid: _string(map['uid']),
      text: _string(map['text']),
      ticketCode: _string(map['ticketCode']),
      resolved: map['resolved'] is bool ? map['resolved'] as bool : false,
      createdAt: _date(map['createdAt']),
      resolvedAt: _date(map['resolvedAt']),
    );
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
