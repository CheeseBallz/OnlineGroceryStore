import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart' hide Order;

import '../models/order.dart';

/// Friendly failure raised by an [OrderService].
class OrderFailure implements Exception {
  const OrderFailure(this.message);

  final String message;

  @override
  String toString() => message;
}

/// Dependency inversion boundary for saving orders.
abstract class OrderService {
  Future<void> placeOrder({
    required Order order,
    Duration timeout = const Duration(seconds: 15),
  });
}

/// Writes one auto-ID document to the `orders` collection.
class FirestoreOrderService implements OrderService {
  FirestoreOrderService(this._firestore);

  final FirebaseFirestore _firestore;

  @override
  Future<void> placeOrder({
    required Order order,
    Duration timeout = const Duration(seconds: 15),
  }) async {
    final data = order.toMap();

    // The server owns the timestamp; the client never sends its own clock.
    data['createdAt'] = FieldValue.serverTimestamp();

    try {
      await _firestore.collection('orders').add(data).timeout(timeout);
    } on TimeoutException {
      throw const OrderFailure(
        'The order request timed out. Check your connection and try again.',
      );
    } on FirebaseException catch (error) {
      switch (error.code) {
        case 'permission-denied':
          throw const OrderFailure(
            'You do not have permission to place this order. Please log in again.',
          );
        case 'unavailable':
          throw const OrderFailure(
            'The store is unreachable right now. Check your connection and try again.',
          );
        default:
          throw const OrderFailure(
            'Could not place your order. Please try again.',
          );
      }
    }
  }
}
