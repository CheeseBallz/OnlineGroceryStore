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
      deliveryFee: 500,
      total: 900,
      paymentMethod: paymentMethod,
      deliveryAddress: 'House 1, Street 2',
      billingAddress: 'House 1, Street 2',
      distanceKm: 4.5,
      trackingId: 'TRK1234',
    );
  }

  test('writes exactly one locked order with a server timestamp', () async {
    await service.placeOrder(order: buildOrder());

    final snapshot = await firestore.collection('orders').get();
    expect(snapshot.docs, hasLength(1));

    final data = snapshot.docs.single.data();
    expect(data['uid'], 'user-1');
    expect(data['status'], 'locked');
    expect(data['trackingId'], 'TRK1234');
    expect(data['paymentMethod'], 'cod');
    expect(data['deliveryAddress'], 'House 1, Street 2');
    expect(data['billingAddress'], 'House 1, Street 2');
    expect(data['distanceKm'], 4.5);
    expect(data['subtotal'], 400.0);
    expect(data['deliveryFee'], 500.0);
    expect(data['total'], 900.0);
    expect(data.containsKey('discount'), isFalse);
    expect(data['createdAt'], isA<Timestamp>());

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
}
