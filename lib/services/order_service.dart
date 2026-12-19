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

  /// Sanitized pending-order summaries for riders. Never includes customer PII.
  Stream<List<Order>> watchAvailableOrders() =>
      const Stream<List<Order>>.empty();

  Stream<List<Order>> watchRiderOrders(String uid) =>
      const Stream<List<Order>>.empty();

  Stream<List<Order>> watchAllOrders() => const Stream<List<Order>>.empty();

  /// Live single-order stream used by tracking/receipt and admin sheets.
  Stream<Order?> watchOrder(String orderId) => const Stream<Order?>.empty();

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

/// Firestore implementation at `orders/{trackingId}` with a sanitized
/// `orderPool/{trackingId}` projection for unclaimed rider work.
class FirestoreOrderService implements OrderService {
  FirestoreOrderService(this._firestore);

  /// Maximum number of failed delivery attempts allowed on one order.
  static const int maxDeliveryAttempts = 5;

  final FirebaseFirestore _firestore;

  CollectionReference<Map<String, dynamic>> get _orders =>
      _firestore.collection('orders');

  CollectionReference<Map<String, dynamic>> get _orderPool =>
      _firestore.collection('orderPool');

  @override
  Future<void> placeOrder({
    required Order order,
    Duration timeout = const Duration(seconds: 15),
  }) async {
    final trackingId = order.trackingId.trim();
    if (trackingId.isEmpty) {
      throw const OrderFailure('Could not place your order. Please retry.');
    }

    final ref = _orders.doc(trackingId);
    final poolRef = _orderPool.doc(trackingId);

    try {
      try {
        final existing = await ref.get().timeout(timeout);
        if (existing.exists) {
          _ensureIdempotentOrder(existing, order);
          return;
        }
      } on TimeoutException {
        rethrow;
      } on FirebaseException {
        // A read rule that inspects resource.data can deny a client read of a
        // non-existent document. The write below is create-only under the
        // rules, so a denied preflight read is safe to ignore.
      }

      final data = order.toMap();
      // The server owns timestamps; the client never sends its own clock.
      data['createdAt'] = FieldValue.serverTimestamp();
      data['updatedAt'] = FieldValue.serverTimestamp();

      final poolData = order.toPoolMap();
      poolData['createdAt'] = FieldValue.serverTimestamp();
      poolData['updatedAt'] = FieldValue.serverTimestamp();

      try {
        // The transaction is write-only so the customer never needs read access
        // to a document that does not exist yet. Rules validate both creates
        // atomically with getAfter() on the order.
        await _firestore
            .runTransaction((transaction) async {
              transaction.set(ref, data);
              transaction.set(poolRef, poolData);
            })
            .timeout(timeout);
      } on FirebaseException catch (error) {
        // A concurrent or timed-out first attempt may have created the order
        // after the preflight read. Re-read only when allowed to keep retries
        // idempotent without overwriting an existing order.
        try {
          final existing = await ref.get();
          if (existing.exists) {
            _ensureIdempotentOrder(existing, order);
            return;
          }
        } on FirebaseException {
          // Fall through to the original failure below.
        }
        throw OrderFailure(_message(error, 'Could not place your order.'));
      }
    } on OrderFailure {
      rethrow;
    } on TimeoutException {
      throw const OrderFailure(
        'The order request timed out. Check your connection and try again. '
        'Retrying with the same tracking ID is safe.',
      );
    } catch (_) {
      throw const OrderFailure('Could not place your order. Please retry.');
    }
  }

  void _ensureIdempotentOrder(
    DocumentSnapshot<Map<String, dynamic>> existing,
    Order order,
  ) {
    final data = existing.data();
    final sameOwner = data != null && data['uid'] == order.uid;
    final existingTotal = data?['total'];
    final sameTotal =
        existingTotal is num && existingTotal.toDouble() == order.total;
    // A retry after a timed-out commit is idempotent: the same document
    // (tracking ID) already exists and is not duplicated.
    if (sameOwner && sameTotal) {
      return;
    }
    throw const OrderFailure(
      'This tracking ID is already in use. Please start checkout again.',
    );
  }

  @override
  Stream<List<Order>> watchCustomerOrders(String uid) {
    return _watchOrders(_orders.where('uid', isEqualTo: uid));
  }

  @override
  Stream<List<Order>> watchAvailableOrders() {
    return _orderPool
        .where('status', isEqualTo: OrderStatuses.pending)
        .snapshots()
        .map((snapshot) {
          final orders = <Order>[];
          for (final doc in snapshot.docs) {
            final data = doc.data();
            try {
              orders.add(Order.fromPoolMap(doc.id, data));
            } catch (_) {
              // Ignore one malformed pool document; never poison the stream.
            }
          }
          _sortNewestFirst(orders);
          return orders;
        });
  }

  @override
  Stream<List<Order>> watchRiderOrders(String uid) {
    return _watchOrders(_orders.where('riderId', isEqualTo: uid));
  }

  @override
  Stream<List<Order>> watchAllOrders() {
    return _watchOrders(_orders);
  }

  @override
  Stream<Order?> watchOrder(String orderId) {
    if (orderId.trim().isEmpty) {
      return Stream<Order?>.value(null);
    }
    return _orders.doc(orderId).snapshots().map((doc) {
      final data = doc.data();
      if (!doc.exists || data == null) {
        return null;
      }
      try {
        return Order.fromMap(doc.id, data);
      } catch (_) {
        return null;
      }
    });
  }

  Stream<List<Order>> _watchOrders(Query<Map<String, dynamic>> query) {
    return query.snapshots().map((snapshot) {
      final orders = <Order>[];
      for (final doc in snapshot.docs) {
        final data = doc.data();
        try {
          orders.add(Order.fromMap(doc.id, data));
        } catch (_) {
          // Isolate malformed documents so shared order streams stay usable.
        }
      }
      _sortNewestFirst(orders);
      return orders;
    });
  }

  void _sortNewestFirst(List<Order> orders) {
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
  }

  @override
  Future<void> claimOrder({
    required String orderId,
    required String riderId,
    required String riderName,
  }) async {
    final cleanName = riderName.trim();
    if (cleanName.isEmpty) {
      throw const OrderFailure('Could not verify your rider profile.');
    }
    final ref = _orders.doc(orderId);
    try {
      // Rules intentionally deny riders read access to full pending orders
      // (only the sanitized pool is readable). Try a preflight read so local
      // fakes and already-assigned orders can return friendly errors; when the
      // real rules deny that read, fall through to the atomic write-only claim.
      DocumentSnapshot<Map<String, dynamic>>? snapshot;
      try {
        snapshot = await ref.get();
      } on FirebaseException catch (error) {
        if (error.code != 'permission-denied') {
          rethrow;
        }
      }
      if (snapshot != null) {
        if (!snapshot.exists) {
          throw const OrderFailure('This order no longer exists.');
        }
        final order = Order.fromMap(snapshot.id, snapshot.data()!);
        if (!order.canBeClaimed) {
          throw const OrderFailure(
            'Another rider has already accepted this order.',
          );
        }
        if (order.deliveryAttempts.length >= maxDeliveryAttempts) {
          throw const OrderFailure(
            'This order has reached the maximum number of delivery attempts.',
          );
        }
      }

      // No transaction reads: Firestore rules atomically verify the order is
      // still pending, under the attempt cap, and owned by this rider, while
      // getAfter() verifies the matching pool deletion.
      await _firestore.runTransaction((transaction) async {
        transaction.update(ref, {
          'status': OrderStatuses.assigned,
          'riderId': riderId,
          'riderName': cleanName,
          'assignedAt': FieldValue.serverTimestamp(),
          'updatedAt': FieldValue.serverTimestamp(),
        });
        transaction.delete(_orderPool.doc(orderId));
      });
    } on OrderFailure {
      rethrow;
    } on FirebaseException catch (error) {
      if (error.code == 'permission-denied') {
        throw const OrderFailure('This order is no longer available to claim.');
      }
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
    final cleanReason = reason.trim();
    final cleanName = riderName.trim();
    if (cleanReason.isEmpty || cleanReason.length > 300) {
      throw const OrderFailure(
        'Please provide a return reason between 1 and 300 characters.',
      );
    }
    if (cleanName.isEmpty) {
      throw const OrderFailure('Could not verify your rider profile.');
    }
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
          throw const OrderFailure('This order is no longer assigned to you.');
        }
        if (order.deliveryAttempts.length >= maxDeliveryAttempts) {
          throw const OrderFailure(
            'This order has reached the maximum number of delivery attempts.',
          );
        }
        // Store the rider name that rules saw when the order was assigned (and
        // that is compared in the return-attempt rule). Fall back to the
        // caller-supplied profile name only if the order has no stored name.
        final storedName = (order.riderName ?? '').trim();
        final attemptName = storedName.isNotEmpty ? storedName : cleanName;
        final attempt = DeliveryAttempt(
          riderId: riderId,
          riderName: attemptName,
          reason: cleanReason,
          at: DateTime.now(),
        );
        final republishPool =
            order.deliveryAttempts.length + 1 < maxDeliveryAttempts;
        final poolRef = _orderPool.doc(orderId);
        final poolSnapshot = republishPool
            ? await transaction.get(poolRef)
            : null;
        transaction.update(ref, {
          'status': OrderStatuses.pending,
          'riderId': null,
          'riderName': null,
          'assignedAt': null,
          'deliveryAttempts': FieldValue.arrayUnion([attempt.toMap()]),
          'updatedAt': FieldValue.serverTimestamp(),
        });
        if (republishPool) {
          final poolData = order.toPoolMap();
          poolData['createdAt'] = poolSnapshot!.exists
              ? (poolSnapshot.data()?['createdAt'] ??
                    FieldValue.serverTimestamp())
              : FieldValue.serverTimestamp();
          poolData['updatedAt'] = FieldValue.serverTimestamp();
          transaction.set(poolRef, poolData);
        }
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
          throw const OrderFailure('This order is no longer assigned to you.');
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
    final cleanRiderId = riderId.trim();
    final cleanName = riderName.trim();
    if (cleanRiderId.isEmpty || cleanName.isEmpty) {
      throw const OrderFailure('Choose an approved, online rider first.');
    }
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
        // Read the rider's live approval and availability in the same
        // transaction as the assignment. Firestore retries if either changes
        // before commit, so an offline rider can never be assigned.
        final riderRef = _firestore
            .collection('riderRequests')
            .doc(cleanRiderId);
        final roleRef = _firestore.collection('roles').doc(cleanRiderId);
        final riderSnapshot = await transaction.get(riderRef);
        final roleSnapshot = await transaction.get(roleRef);
        if (!riderSnapshot.exists || !roleSnapshot.exists) {
          throw const OrderFailure('That rider is no longer available.');
        }
        final rider = riderSnapshot.data()!;
        final role = roleSnapshot.data()!;
        final approvedAndActive =
            rider['status'] == 'approved' &&
            rider['active'] == true &&
            role['role'] == 'rider' &&
            role['active'] == true;
        if (!approvedAndActive) {
          throw const OrderFailure(
            'That rider is no longer approved and active.',
          );
        }
        if (rider['isOnline'] != true) {
          final storedName = rider['name'];
          final label = storedName is String && storedName.trim().isNotEmpty
              ? storedName.trim()
              : cleanName;
          throw OrderFailure(
            '$label is offline. Only online riders can be assigned.',
          );
        }
        transaction.update(ref, {
          'status': OrderStatuses.assigned,
          'riderId': cleanRiderId,
          'riderName': cleanName,
          'assignedAt': FieldValue.serverTimestamp(),
          'updatedAt': FieldValue.serverTimestamp(),
        });
        transaction.delete(_orderPool.doc(orderId));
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
        if (order.status != OrderStatuses.assigned) {
          throw const OrderFailure('This order is not currently assigned.');
        }
        final republishPool =
            order.deliveryAttempts.length < maxDeliveryAttempts;
        final poolRef = _orderPool.doc(orderId);
        final poolSnapshot = republishPool
            ? await transaction.get(poolRef)
            : null;
        transaction.update(ref, {
          'status': OrderStatuses.pending,
          'riderId': null,
          'riderName': null,
          'assignedAt': null,
          'updatedAt': FieldValue.serverTimestamp(),
        });
        if (republishPool) {
          final poolData = order.toPoolMap();
          poolData['createdAt'] = poolSnapshot!.exists
              ? (poolSnapshot.data()?['createdAt'] ??
                    FieldValue.serverTimestamp())
              : FieldValue.serverTimestamp();
          poolData['updatedAt'] = FieldValue.serverTimestamp();
          transaction.set(poolRef, poolData);
        }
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
        if (order.status == OrderStatuses.cancelled) {
          throw const OrderFailure('This order is already cancelled.');
        }
        transaction.update(ref, {
          'status': OrderStatuses.cancelled,
          'riderId': null,
          'riderName': null,
          'assignedAt': null,
          'cancelledAt': FieldValue.serverTimestamp(),
          'updatedAt': FieldValue.serverTimestamp(),
        });
        transaction.delete(_orderPool.doc(orderId));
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
