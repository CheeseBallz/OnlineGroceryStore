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

  Order buildOrder({String paymentMethod = 'cod'}) {
    return Order(
      uid: 'user-1',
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
      trackingId: 'TRK1234',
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

  test('writes exactly one pending order with a server timestamp', () async {
    await service.placeOrder(order: buildOrder());

    final snapshot = await firestore.collection('orders').get();
    expect(snapshot.docs, hasLength(1));

    final data = snapshot.docs.single.data();
    expect(data['uid'], 'user-1');
    expect(data['status'], OrderStatuses.pending);
    expect(data['trackingId'], 'TRK1234');
    expect(data['paymentMethod'], 'cod');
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
  });

  test('stores card only as the payment method, never card details', () async {
    await service.placeOrder(order: buildOrder(paymentMethod: 'card'));

    final snapshot = await firestore.collection('orders').get();
    final data = snapshot.docs.single.data();

    expect(data['paymentMethod'], 'card');
    final keys = data.keys.map((key) => key.toLowerCase());
    expect(keys.any((key) => key.contains('card')), isFalse);
    expect(keys.any((key) => key.contains('pin')), isFalse);
    expect(keys.any((key) => key.contains('cvv')), isFalse);
  });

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

    await service.claimOrder(
      orderId: orderId,
      riderId: 'rider-1',
      riderName: 'Rider One',
    );
    data = await orderData(orderId);
    expect(data['status'], OrderStatuses.assigned);
    expect(data['riderId'], 'rider-1');
    expect(data['riderName'], 'Rider One');
  });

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

  test('admin can assign, unassign and cancel an order', () async {
    final orderId = await placeTestOrder();

    await service.adminAssignOrder(
      orderId: orderId,
      riderId: 'rider-1',
      riderName: 'Rider One',
    );
    var data = await orderData(orderId);
    expect(data['status'], OrderStatuses.assigned);
    expect(data['riderId'], 'rider-1');

    await service.adminUnassignOrder(orderId);
    data = await orderData(orderId);
    expect(data['status'], OrderStatuses.pending);
    expect(data['riderId'], isNull);
    expect(data['riderName'], isNull);

    await service.adminCancelOrder(orderId);
    data = await orderData(orderId);
    expect(data['status'], OrderStatuses.cancelled);
    expect(data['cancelledAt'], isA<Timestamp>());
  });
}
