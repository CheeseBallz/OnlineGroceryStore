import 'package:flutter_test/flutter_test.dart';
import 'package:onlinegrocerystore/models/order.dart';
import 'package:onlinegrocerystore/models/rider_stats.dart';

void main() {
  Order buildOrder({
    required String id,
    required String status,
    double deliveryFee = 100,
    double distanceKm = 2,
    DateTime? assignedAt,
    DateTime? deliveredAt,
  }) {
    return Order(
      id: id,
      uid: 'customer-1',
      items: const [],
      subtotal: 500,
      deliveryFee: deliveryFee,
      total: 500 + deliveryFee,
      paymentMethod: 'cod',
      deliveryAddress: 'House 1, Street 2',
      billingAddress: 'House 1, Street 2',
      distanceKm: distanceKm,
      trackingId: 'TRK${id.padLeft(12, '0')}',
      customerName: 'Customer',
      customerPhone: '03001234567',
      totalWeightKg: 1,
      lineCount: 1,
      status: status,
      assignedAt: assignedAt,
      deliveredAt: deliveredAt,
    );
  }

  final now = DateTime(2026, 12, 19, 15);

  test('empty orders produce zeroed rider statistics', () {
    final stats = RiderStats.fromOrders(const [], now: now);

    expect(stats.delivered, 0);
    expect(stats.active, 0);
    expect(stats.deliveredToday, 0);
    expect(stats.grossDeliveryFees, 0);
    expect(stats.distanceKm, 0);
    expect(stats.averageDeliveryTime, isNull);
    expect(stats.isEmpty, isTrue);
  });

  test('derives delivered, active, today, fees, distance and average time', () {
    final orders = [
      buildOrder(
        id: '1',
        status: OrderStatuses.delivered,
        deliveryFee: 100,
        distanceKm: 2.5,
        assignedAt: now.subtract(const Duration(minutes: 50)),
        deliveredAt: now.subtract(const Duration(minutes: 20)),
      ),
      buildOrder(
        id: '2',
        status: OrderStatuses.delivered,
        deliveryFee: 200,
        distanceKm: 4.5,
        assignedAt: DateTime(2026, 12, 18, 12, 30),
        deliveredAt: DateTime(2026, 12, 18, 13),
      ),
      buildOrder(
        id: '3',
        status: OrderStatuses.assigned,
        deliveryFee: 100,
        distanceKm: 3,
        assignedAt: now.subtract(const Duration(minutes: 5)),
      ),
      buildOrder(id: '4', status: OrderStatuses.pending),
    ];

    final stats = RiderStats.fromOrders(orders, now: now);

    expect(stats.delivered, 2);
    expect(stats.active, 1);
    expect(stats.deliveredToday, 1);
    expect(stats.grossDeliveryFees, 300);
    expect(stats.distanceKm, 7);
    expect(stats.averageDeliveryTime, const Duration(minutes: 30));
    expect(stats.isEmpty, isFalse);
  });

  test('ignores missing or invalid timestamps for average and today', () {
    final orders = [
      buildOrder(
        id: '1',
        status: OrderStatuses.delivered,
        deliveryFee: 100,
        distanceKm: 2,
      ),
      buildOrder(
        id: '2',
        status: OrderStatuses.delivered,
        assignedAt: now,
        deliveredAt: DateTime(2026, 12, 18, 23, 55),
      ),
    ];

    final stats = RiderStats.fromOrders(orders, now: now);

    expect(stats.delivered, 2);
    expect(stats.deliveredToday, 0);
    expect(stats.averageDeliveryTime, isNull);
  });
}
