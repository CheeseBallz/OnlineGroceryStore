import 'package:cloud_firestore/cloud_firestore.dart' hide Order;
import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:onlinegrocerystore/models/order.dart';
import 'package:onlinegrocerystore/services/order_service.dart';

void main() {
  late FakeFirebaseFirestore firestore;
  late FirestoreOrderService service;

  setUp(() {
    firestore = FakeFirebaseFirestore();
    service = FirestoreOrderService(firestore);
  });

  const trackingId = 'TRK123456789012';

  Order buildOrder({String paymentMethod = 'cod', String uid = 'user-1'}) {
    return Order(
      uid: uid,
      items: const [
        OrderItem(
          name: 'apple',
          qty: 2,
          unit: 'kg',
          unitPrice: 200,
          lineTotal: 400,
        ),
      ],
      subtotal: 400,
      deliveryFee: 200,
      total: 600,
      paymentMethod: paymentMethod,
      deliveryAddress: 'House 1, Street 2',
      billingAddress: 'House 1, Street 2',
      distanceKm: 4.5,
      trackingId: trackingId,
      customerName: 'Test Customer',
      customerPhone: '03001234567',
      deliveryLat: 33.71,
      deliveryLng: 73.02,
      totalWeightKg: 2,
      lineCount: 1,
    );
  }

  Future<String> placeTestOrder({String paymentMethod = 'cod'}) async {
    await service.placeOrder(order: buildOrder(paymentMethod: paymentMethod));
    final snapshot = await firestore.collection('orders').get();
    return snapshot.docs.single.id;
  }

  Future<Map<String, dynamic>> orderData(String id) async {
    final snapshot = await firestore.collection('orders').doc(id).get();
    return snapshot.data()!;
  }

  Future<void> setRiderStatus(
    String riderId, {
    String status = 'approved',
    bool active = true,
    bool isOnline = true,
    String role = 'rider',
    bool roleActive = true,
  }) async {
    await firestore.collection('riderRequests').doc(riderId).set({
      'name': 'Rider One',
      'status': status,
      'active': active,
      'isOnline': isOnline,
    });
    await firestore.collection('roles').doc(riderId).set({
      'role': role,
      'active': roleActive,
    });
  }

  test('writes exactly one pending order with a server timestamp', () async {
    await service.placeOrder(order: buildOrder());

    final snapshot = await firestore.collection('orders').get();
    expect(snapshot.docs, hasLength(1));

    final data = snapshot.docs.single.data();
    expect(snapshot.docs.single.id, trackingId);
    expect(data['uid'], 'user-1');
    expect(data['status'], OrderStatuses.pending);
    expect(data['trackingId'], trackingId);
    expect(data['paymentMethod'], 'cod');
    expect(data['paymentStatus'], PaymentStatuses.pending);
    expect(data['deliveryAddress'], 'House 1, Street 2');
    expect(data['billingAddress'], 'House 1, Street 2');
    expect(data['distanceKm'], 4.5);
    expect(data['subtotal'], 400.0);
    expect(data['deliveryFee'], 200.0);
    expect(data['total'], 600.0);
    expect(data['customerName'], 'Test Customer');
    expect(data['customerPhone'], '03001234567');
    expect(data['blockedRiderIds'], isEmpty);
    expect(data.containsKey('discount'), isFalse);
    expect(data['createdAt'], isA<Timestamp>());
    expect(data['updatedAt'], isA<Timestamp>());

    final items = data['items'] as List<dynamic>;
    expect(items, hasLength(1));
    final item = items.single as Map<String, dynamic>;
    expect(item['name'], 'apple');
    expect(item['qty'], 2.0);
    expect(item['unit'], 'kg');
    expect(item['unitPrice'], 200.0);
    expect(item['lineTotal'], 400.0);

    final pool = await firestore.collection('orderPool').doc(trackingId).get();
    expect(pool.exists, isTrue);
    final poolData = pool.data()!;
    expect(poolData.keys.toSet(), {
      'trackingId',
      'status',
      'deliveryFee',
      'total',
      'distanceKm',
      'lineCount',
      'createdAt',
      'updatedAt',
    });
    expect(poolData['trackingId'], trackingId);
    expect(poolData['status'], OrderStatuses.pending);
    expect(poolData['deliveryFee'], 200.0);
    expect(poolData['total'], 600.0);
    expect(poolData['distanceKm'], 4.5);
    expect(poolData['lineCount'], 1);
  });

  test('stores card only as the payment method, never card details', () async {
    await service.placeOrder(order: buildOrder(paymentMethod: 'card'));

    final snapshot = await firestore.collection('orders').get();
    final data = snapshot.docs.single.data();

    expect(data['paymentMethod'], 'card');
    expect(data['paymentStatus'], PaymentStatuses.simulatedPaid);
    final keys = data.keys.map((key) => key.toLowerCase());
    expect(keys.any((key) => key.contains('card')), isFalse);
    expect(keys.any((key) => key.contains('pin')), isFalse);
    expect(keys.any((key) => key.contains('cvv')), isFalse);
  });

  test('repeating the same placement is idempotent', () async {
    await service.placeOrder(order: buildOrder());
    final first = await firestore.collection('orders').doc(trackingId).get();

    await service.placeOrder(order: buildOrder());

    final orders = await firestore.collection('orders').get();
    expect(orders.docs, hasLength(1));
    final second = await firestore.collection('orders').doc(trackingId).get();
    expect(second.data()!['createdAt'], first.data()!['createdAt']);
    expect(second.data()!['total'], 600.0);

    await expectLater(
      service.placeOrder(order: buildOrder(uid: 'user-2')),
      throwsA(isA<OrderFailure>()),
    );
    final unchanged = await firestore
        .collection('orders')
        .doc(trackingId)
        .get();
    expect(unchanged.data()!['uid'], 'user-1');
  });

  test(
    'available orders stream exposes only sanitized pool summaries',
    () async {
      await service.placeOrder(order: buildOrder());

      final available = await service.watchAvailableOrders().first;
      expect(available, hasLength(1));
      final summary = available.single;
      expect(summary.isSummary, isTrue);
      expect(summary.trackingId, trackingId);
      expect(summary.status, OrderStatuses.pending);
      expect(summary.total, 600.0);
      expect(summary.deliveryFee, 200.0);
      expect(summary.subtotal, 400.0);
      expect(summary.customerName, isEmpty);
      expect(summary.customerPhone, isEmpty);
      expect(summary.deliveryAddress, isEmpty);
      expect(summary.billingAddress, isEmpty);
      expect(summary.items, isEmpty);

      await service.claimOrder(
        orderId: trackingId,
        riderId: 'rider-1',
        riderName: 'Rider One',
      );
      expect(await service.watchAvailableOrders().first, isEmpty);
    },
  );

  test(
    'first rider claims atomically and a second claim is rejected',
    () async {
      final orderId = await placeTestOrder();

      await service.claimOrder(
        orderId: orderId,
        riderId: 'rider-1',
        riderName: 'Rider One',
      );

      var data = await orderData(orderId);
      expect(data['status'], OrderStatuses.assigned);
      expect(data['riderId'], 'rider-1');
      expect(data['riderName'], 'Rider One');
      expect(data['assignedAt'], isA<Timestamp>());

      await expectLater(
        service.claimOrder(
          orderId: orderId,
          riderId: 'rider-2',
          riderName: 'Rider Two',
        ),
        throwsA(isA<OrderFailure>()),
      );

      data = await orderData(orderId);
      expect(data['status'], OrderStatuses.assigned);
      expect(data['riderId'], 'rider-1');
    },
  );

  test('returned order logs the attempt and can be accepted again', () async {
    final orderId = await placeTestOrder();

    await service.claimOrder(
      orderId: orderId,
      riderId: 'rider-1',
      riderName: 'Rider One',
    );
    await service.returnOrder(
      orderId: orderId,
      riderId: 'rider-1',
      riderName: 'Rider One',
      reason: 'Customer unavailable',
    );

    var data = await orderData(orderId);
    expect(data['status'], OrderStatuses.pending);
    expect(data['riderId'], isNull);
    expect(data['riderName'], isNull);
    expect(data['assignedAt'], isNull);
    expect(data['blockedRiderIds'], isEmpty);

    final attempts = data['deliveryAttempts'] as List<dynamic>;
    expect(attempts, hasLength(1));
    final attempt = attempts.single as Map<String, dynamic>;
    expect(attempt['riderId'], 'rider-1');
    expect(attempt['riderName'], 'Rider One');
    expect(attempt['reason'], 'Customer unavailable');
    expect(attempt['at'], isA<Timestamp>());

    final republishedPool = await firestore
        .collection('orderPool')
        .doc(orderId)
        .get();
    expect(republishedPool.exists, isTrue);
    expect(republishedPool.data()!['trackingId'], orderId);
    expect(republishedPool.data()!['status'], OrderStatuses.pending);
    expect(republishedPool.data()!.containsKey('deliveryAttempts'), isFalse);

    await service.claimOrder(
      orderId: orderId,
      riderId: 'rider-1',
      riderName: 'Rider One',
    );
    data = await orderData(orderId);
    expect(data['status'], OrderStatuses.assigned);
    expect(data['riderId'], 'rider-1');
    expect(data['riderName'], 'Rider One');
    expect(
      (await firestore.collection('orderPool').doc(orderId).get()).exists,
      isFalse,
    );
  });

  test(
    'orders stop accepting claims after the maximum return attempts',
    () async {
      final orderId = await placeTestOrder();

      for (var i = 0; i < FirestoreOrderService.maxDeliveryAttempts; i++) {
        await service.claimOrder(
          orderId: orderId,
          riderId: 'rider-1',
          riderName: 'Rider One',
        );
        await service.returnOrder(
          orderId: orderId,
          riderId: 'rider-1',
          riderName: 'Rider One',
          reason: 'Attempt ${i + 1}',
        );
      }

      final data = await orderData(orderId);
      expect(data['status'], OrderStatuses.pending);
      expect(
        data['deliveryAttempts'],
        hasLength(FirestoreOrderService.maxDeliveryAttempts),
      );
      expect(
        (await firestore.collection('orderPool').doc(orderId).get()).exists,
        isFalse,
      );
      await expectLater(
        service.claimOrder(
          orderId: orderId,
          riderId: 'rider-2',
          riderName: 'Rider Two',
        ),
        throwsA(
          isA<OrderFailure>().having(
            (failure) => failure.message,
            'message',
            contains('maximum number of delivery attempts'),
          ),
        ),
      );
    },
  );

  test('another rider can also accept a returned order', () async {
    final orderId = await placeTestOrder();

    await service.claimOrder(
      orderId: orderId,
      riderId: 'rider-1',
      riderName: 'Rider One',
    );
    await service.returnOrder(
      orderId: orderId,
      riderId: 'rider-1',
      riderName: 'Rider One',
      reason: 'Vehicle issue',
    );
    await service.claimOrder(
      orderId: orderId,
      riderId: 'rider-2',
      riderName: 'Rider Two',
    );

    final data = await orderData(orderId);
    expect(data['status'], OrderStatuses.assigned);
    expect(data['riderId'], 'rider-2');
    expect(data['riderName'], 'Rider Two');
    expect(data['deliveryAttempts'], hasLength(1));
  });

  test('assigned rider can mark delivered but not return afterwards', () async {
    final orderId = await placeTestOrder();
    await service.claimOrder(
      orderId: orderId,
      riderId: 'rider-1',
      riderName: 'Rider One',
    );

    await service.markDelivered(orderId: orderId, riderId: 'rider-1');

    final data = await orderData(orderId);
    expect(data['status'], OrderStatuses.delivered);
    expect(data['riderId'], 'rider-1');
    expect(data['deliveredAt'], isA<Timestamp>());

    await expectLater(
      service.returnOrder(
        orderId: orderId,
        riderId: 'rider-1',
        riderName: 'Rider One',
        reason: 'Too late',
      ),
      throwsA(isA<OrderFailure>()),
    );
    await expectLater(
      service.adminCancelOrder(orderId),
      throwsA(isA<OrderFailure>()),
    );
  });

  test(
    'admin assignment rejects an offline rider without changing the order',
    () async {
      final orderId = await placeTestOrder();
      await setRiderStatus('rider-1', isOnline: false);

      await expectLater(
        service.adminAssignOrder(
          orderId: orderId,
          riderId: 'rider-1',
          riderName: 'Rider One',
        ),
        throwsA(
          isA<OrderFailure>().having(
            (failure) => failure.message,
            'message',
            contains('offline'),
          ),
        ),
      );

      var data = await orderData(orderId);
      expect(data['status'], OrderStatuses.pending);
      expect(data['riderId'], isNull);
      expect(
        (await firestore.collection('orderPool').doc(orderId).get()).exists,
        isTrue,
      );

      await setRiderStatus('rider-1', status: 'pending');
      await expectLater(
        service.adminAssignOrder(
          orderId: orderId,
          riderId: 'rider-1',
          riderName: 'Rider One',
        ),
        throwsA(
          isA<OrderFailure>().having(
            (failure) => failure.message,
            'message',
            contains('no longer approved and active'),
          ),
        ),
      );
      data = await orderData(orderId);
      expect(data['status'], OrderStatuses.pending);
      expect(data['riderId'], isNull);
    },
  );

  test('admin can assign, unassign and cancel an order', () async {
    final orderId = await placeTestOrder();
    await setRiderStatus('rider-1');

    await service.adminAssignOrder(
      orderId: orderId,
      riderId: 'rider-1',
      riderName: 'Rider One',
    );
    var data = await orderData(orderId);
    expect(data['status'], OrderStatuses.assigned);
    expect(data['riderId'], 'rider-1');

    expect(
      (await firestore.collection('orderPool').doc(orderId).get()).exists,
      isFalse,
    );

    await service.adminUnassignOrder(orderId);
    data = await orderData(orderId);
    expect(data['status'], OrderStatuses.pending);
    expect(data['riderId'], isNull);
    expect(data['riderName'], isNull);
    final unassignedPool = await firestore
        .collection('orderPool')
        .doc(orderId)
        .get();
    expect(unassignedPool.exists, isTrue);
    expect(unassignedPool.data()!['status'], OrderStatuses.pending);

    await service.adminCancelOrder(orderId);
    data = await orderData(orderId);
    expect(data['status'], OrderStatuses.cancelled);
    expect(data['cancelledAt'], isA<Timestamp>());
    expect(
      (await firestore.collection('orderPool').doc(orderId).get()).exists,
      isFalse,
    );
  });
}
