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

/// Dependency inversion boundary for order placement and lifecycle actions.
///
/// New methods have safe defaults so older test doubles that only implement
/// [placeOrder] keep compiling.
abstract class OrderService {
  Future<void> placeOrder({
    required Order order,
    Duration timeout = const Duration(seconds: 15),
  });

  Stream<List<Order>> watchCustomerOrders(String uid) =>
      const Stream<List<Order>>.empty();

  Stream<List<Order>> watchAvailableOrders() =>
      const Stream<List<Order>>.empty();

  Stream<List<Order>> watchRiderOrders(String uid) =>
      const Stream<List<Order>>.empty();

  Stream<List<Order>> watchAllOrders() => const Stream<List<Order>>.empty();

  Future<void> claimOrder({
    required String orderId,
    required String riderId,
    required String riderName,
  }) => throw UnimplementedError();

  Future<void> returnOrder({
    required String orderId,
    required String riderId,
    required String riderName,
    required String reason,
  }) => throw UnimplementedError();

  Future<void> markDelivered({
    required String orderId,
    required String riderId,
  }) => throw UnimplementedError();

  Future<void> adminAssignOrder({
    required String orderId,
    required String riderId,
    required String riderName,
  }) => throw UnimplementedError();

  Future<void> adminUnassignOrder(String orderId) => throw UnimplementedError();

  Future<void> adminCancelOrder(String orderId) => throw UnimplementedError();
}

/// Firestore implementation at `orders/{autoId}`.
class FirestoreOrderService implements OrderService {
  FirestoreOrderService(this._firestore);

  final FirebaseFirestore _firestore;

  CollectionReference<Map<String, dynamic>> get _orders =>
      _firestore.collection('orders');

  @override
  Future<void> placeOrder({
    required Order order,
    Duration timeout = const Duration(seconds: 15),
  }) async {
    final data = order.toMap();

    // The server owns the timestamp; the client never sends its own clock.
    data['createdAt'] = FieldValue.serverTimestamp();
    data['updatedAt'] = FieldValue.serverTimestamp();

    try {
      await _orders.add(data).timeout(timeout);
    } on TimeoutException {
      throw const OrderFailure(
        'The order request timed out. Check your connection and try again.',
      );
    } on FirebaseException catch (error) {
      throw OrderFailure(_message(error, 'Could not place your order.'));
    }
  }

  @override
  Stream<List<Order>> watchCustomerOrders(String uid) {
    return _watch(_orders.where('uid', isEqualTo: uid));
  }

  @override
  Stream<List<Order>> watchAvailableOrders() {
    return _watch(
      _orders.where('status', isEqualTo: OrderStatuses.pending),
    );
  }

  @override
  Stream<List<Order>> watchRiderOrders(String uid) {
    return _watch(_orders.where('riderId', isEqualTo: uid));
  }

  @override
  Stream<List<Order>> watchAllOrders() {
    return _watch(_orders);
  }

  Stream<List<Order>> _watch(
    Query<Map<String, dynamic>> query,
  ) {
    return query.snapshots().map((snapshot) {
      final orders = snapshot.docs
          .map((doc) => Order.fromMap(doc.id, doc.data()))
          .toList();
      orders.sort((a, b) {
        final aDate = a.createdAt;
        final bDate = b.createdAt;
        if (aDate == null && bDate == null) {
          return b.trackingId.compareTo(a.trackingId);
        }
        if (aDate == null) {
          return 1;
        }
        if (bDate == null) {
          return -1;
        }
        return bDate.compareTo(aDate);
      });
      return orders;
    });
  }

  @override
  Future<void> claimOrder({
    required String orderId,
    required String riderId,
    required String riderName,
  }) async {
    try {
      await _firestore.runTransaction((transaction) async {
        final ref = _orders.doc(orderId);
        final snapshot = await transaction.get(ref);
        if (!snapshot.exists) {
          throw const OrderFailure('This order no longer exists.');
        }
        final order = Order.fromMap(snapshot.id, snapshot.data()!);
        if (!order.canBeClaimed) {
          throw const OrderFailure(
            'Another rider has already accepted this order.',
          );
        }
        if (order.isBlockedFor(riderId)) {
          throw const OrderFailure(
            'You returned this order earlier and cannot accept it again.',
          );
        }
        transaction.update(ref, {
          'status': OrderStatuses.assigned,
          'riderId': riderId,
          'riderName': riderName,
          'assignedAt': FieldValue.serverTimestamp(),
          'updatedAt': FieldValue.serverTimestamp(),
        });
      });
    } on OrderFailure {
      rethrow;
    } on FirebaseException catch (error) {
      throw OrderFailure(
        _message(error, 'Could not accept this order. Please retry.'),
      );
    } catch (_) {
      throw const OrderFailure('Could not accept this order. Please retry.');
    }
  }

  @override
  Future<void> returnOrder({
    required String orderId,
    required String riderId,
    required String riderName,
    required String reason,
  }) async {
    try {
      await _firestore.runTransaction((transaction) async {
        final ref = _orders.doc(orderId);
        final snapshot = await transaction.get(ref);
        if (!snapshot.exists) {
          throw const OrderFailure('This order no longer exists.');
        }
        final order = Order.fromMap(snapshot.id, snapshot.data()!);
        if (order.status != OrderStatuses.assigned ||
            order.riderId != riderId) {
          throw const OrderFailure(
            'This order is no longer assigned to you.',
          );
        }
        final attempt = DeliveryAttempt(
          riderId: riderId,
          riderName: riderName,
          reason: reason.trim(),
          at: DateTime.now(),
        );
        transaction.update(ref, {
          'status': OrderStatuses.pending,
          'riderId': null,
          'riderName': null,
          'assignedAt': null,
          'deliveryAttempts': FieldValue.arrayUnion([attempt.toMap()]),
          'blockedRiderIds': FieldValue.arrayUnion([riderId]),
          'updatedAt': FieldValue.serverTimestamp(),
        });
      });
    } on OrderFailure {
      rethrow;
    } on FirebaseException catch (error) {
      throw OrderFailure(
        _message(error, 'Could not return this order. Please retry.'),
      );
    } catch (_) {
      throw const OrderFailure('Could not return this order. Please retry.');
    }
  }

  @override
  Future<void> markDelivered({
    required String orderId,
    required String riderId,
  }) async {
    try {
      await _firestore.runTransaction((transaction) async {
        final ref = _orders.doc(orderId);
        final snapshot = await transaction.get(ref);
        if (!snapshot.exists) {
          throw const OrderFailure('This order no longer exists.');
        }
        final order = Order.fromMap(snapshot.id, snapshot.data()!);
        if (order.status != OrderStatuses.assigned ||
            order.riderId != riderId) {
          throw const OrderFailure(
            'This order is no longer assigned to you.',
          );
        }
        transaction.update(ref, {
          'status': OrderStatuses.delivered,
          'deliveredAt': FieldValue.serverTimestamp(),
          'updatedAt': FieldValue.serverTimestamp(),
        });
      });
    } on OrderFailure {
      rethrow;
    } on FirebaseException catch (error) {
      throw OrderFailure(
        _message(error, 'Could not mark this order delivered. Please retry.'),
      );
    } catch (_) {
      throw const OrderFailure(
        'Could not mark this order delivered. Please retry.',
      );
    }
  }

  @override
  Future<void> adminAssignOrder({
    required String orderId,
    required String riderId,
    required String riderName,
  }) async {
    try {
      await _firestore.runTransaction((transaction) async {
        final ref = _orders.doc(orderId);
        final snapshot = await transaction.get(ref);
        if (!snapshot.exists) {
          throw const OrderFailure('This order no longer exists.');
        }
        final order = Order.fromMap(snapshot.id, snapshot.data()!);
        if (order.status == OrderStatuses.delivered ||
            order.status == OrderStatuses.cancelled) {
          throw const OrderFailure(
            'Delivered or cancelled orders cannot be reassigned.',
          );
        }
        transaction.update(ref, {
          'status': OrderStatuses.assigned,
          'riderId': riderId,
          'riderName': riderName,
          'assignedAt': FieldValue.serverTimestamp(),
          'updatedAt': FieldValue.serverTimestamp(),
        });
      });
    } on OrderFailure {
      rethrow;
    } on FirebaseException catch (error) {
      throw OrderFailure(
        _message(error, 'Could not assign this order. Please retry.'),
      );
    } catch (_) {
      throw const OrderFailure('Could not assign this order. Please retry.');
    }
  }

  @override
  Future<void> adminUnassignOrder(String orderId) async {
    try {
      await _firestore.runTransaction((transaction) async {
        final ref = _orders.doc(orderId);
        final snapshot = await transaction.get(ref);
        if (!snapshot.exists) {
          throw const OrderFailure('This order no longer exists.');
        }
        final order = Order.fromMap(snapshot.id, snapshot.data()!);
        if (order.status == OrderStatuses.delivered ||
            order.status == OrderStatuses.cancelled) {
          throw const OrderFailure(
            'Delivered or cancelled orders cannot be unassigned.',
          );
        }
        transaction.update(ref, {
          'status': OrderStatuses.pending,
          'riderId': null,
          'riderName': null,
          'assignedAt': null,
          'updatedAt': FieldValue.serverTimestamp(),
        });
      });
    } on OrderFailure {
      rethrow;
    } on FirebaseException catch (error) {
      throw OrderFailure(
        _message(error, 'Could not unassign this order. Please retry.'),
      );
    } catch (_) {
      throw const OrderFailure('Could not unassign this order. Please retry.');
    }
  }

  @override
  Future<void> adminCancelOrder(String orderId) async {
    try {
      await _firestore.runTransaction((transaction) async {
        final ref = _orders.doc(orderId);
        final snapshot = await transaction.get(ref);
        if (!snapshot.exists) {
          throw const OrderFailure('This order no longer exists.');
        }
        final order = Order.fromMap(snapshot.id, snapshot.data()!);
        if (order.status == OrderStatuses.delivered) {
          throw const OrderFailure('Delivered orders cannot be cancelled.');
        }
        transaction.update(ref, {
          'status': OrderStatuses.cancelled,
          'riderId': null,
          'riderName': null,
          'assignedAt': null,
          'cancelledAt': FieldValue.serverTimestamp(),
          'updatedAt': FieldValue.serverTimestamp(),
        });
      });
    } on OrderFailure {
      rethrow;
    } on FirebaseException catch (error) {
      throw OrderFailure(
        _message(error, 'Could not cancel this order. Please retry.'),
      );
    } catch (_) {
      throw const OrderFailure('Could not cancel this order. Please retry.');
    }
  }

  String _message(FirebaseException error, String fallback) {
    switch (error.code) {
      case 'permission-denied':
        return 'You do not have permission to perform this action.';
      case 'unavailable':
        return 'The store is unreachable right now. Check your connection.';
      case 'not-found':
        return 'This order no longer exists.';
      default:
        return fallback;
    }
  }
}
