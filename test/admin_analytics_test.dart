import 'package:flutter_test/flutter_test.dart';
import 'package:onlinegrocerystore/models/admin_analytics.dart';
import 'package:onlinegrocerystore/models/complaint.dart';
import 'package:onlinegrocerystore/models/order.dart';
import 'package:onlinegrocerystore/models/product.dart';
import 'package:onlinegrocerystore/models/role_models.dart';

void main() {
  test('period starts and store overview metrics use orders placed', () {
    final now = DateTime(2026, 12, 19, 15, 30);

    expect(AnalyticsPeriod.today.startFor(now), DateTime(2026, 12, 19));
    expect(AnalyticsPeriod.last7Days.startFor(now), DateTime(2026, 12, 13));
    expect(AnalyticsPeriod.last30Days.startFor(now), DateTime(2026, 11, 20));
    expect(AnalyticsPeriod.allTime.startFor(now), isNull);

    final orders = [
      _order(
        id: 'today-1',
        uid: 'u1',
        status: OrderStatuses.delivered,
        createdAt: DateTime(2026, 12, 19, 9),
        assignedAt: DateTime(2026, 12, 19, 9, 10),
        deliveredAt: DateTime(2026, 12, 19, 9, 40),
        total: 230,
        deliveryFee: 30,
        distanceKm: 2.5,
        paymentMethod: 'cod',
        customerName: 'Asha',
        riderId: 'r1',
        lineCount: 2,
        weightKg: 2.5,
        items: [
          _item(name: 'Apples', productId: 'p-apple', qty: 2, lineTotal: 100),
          _item(name: 'Milk', productId: 'p-milk', qty: 1, lineTotal: 100),
        ],
      ),
      _order(
        id: 'today-2',
        uid: 'u1',
        status: OrderStatuses.delivered,
        createdAt: DateTime(2026, 12, 19, 14),
        assignedAt: DateTime(2026, 12, 19, 14, 5),
        deliveredAt: DateTime(2026, 12, 19, 14, 35),
        total: 120,
        deliveryFee: 20,
        distanceKm: 4,
        paymentMethod: 'card',
        customerName: 'Asha',
        riderId: 'r1',
        lineCount: 1,
        weightKg: 1.5,
        items: [
          _item(name: 'Milk', productId: 'p-milk', qty: 1, lineTotal: 100),
        ],
      ),
      _order(
        id: 'today-cancelled',
        uid: 'u2',
        status: OrderStatuses.cancelled,
        createdAt: DateTime(2026, 12, 19, 11),
        total: 80,
        deliveryFee: 15,
        customerName: 'Bilal',
      ),
      _order(
        id: 'yesterday',
        uid: 'u3',
        status: OrderStatuses.delivered,
        createdAt: DateTime(2026, 12, 18, 10),
        assignedAt: DateTime(2026, 12, 18, 10, 10),
        deliveredAt: DateTime(2026, 12, 18, 10, 40),
        total: 500,
        deliveryFee: 40,
        distanceKm: 5,
        paymentMethod: 'card',
        customerName: 'Chand',
        riderId: 'r2',
      ),
      _order(
        id: 'ten-days-ago',
        uid: 'u2',
        status: OrderStatuses.delivered,
        createdAt: DateTime(2026, 12, 10, 12),
        deliveredAt: DateTime(2026, 12, 10, 12, 30),
        total: 90,
        deliveryFee: 10,
        paymentMethod: 'cod',
        customerName: 'Bilal',
        riderId: 'r2',
      ),
      _order(
        id: 'old',
        uid: 'u2',
        status: OrderStatuses.delivered,
        createdAt: DateTime(2026, 11, 1, 12),
        deliveredAt: DateTime(2026, 11, 1, 12, 30),
        total: 70,
        deliveryFee: 10,
        paymentMethod: 'cod',
        customerName: 'Bilal',
        riderId: 'r2',
      ),
      _order(
        id: 'undated',
        uid: 'u4',
        status: OrderStatuses.pending,
        total: 60,
        deliveryFee: 10,
      ),
    ];

    final today = AdminAnalytics.fromData(
      orders: orders,
      products: const [],
      riders: const [],
      complaints: const [],
      period: AnalyticsPeriod.today,
      now: now,
    );
    expect(today.ordersPlaced, 3);
    expect(today.deliveredOrders, 2);
    expect(today.cancelledOrders, 1);
    expect(today.pendingOrders, 0);
    expect(today.assignedOrders, 0);
    expect(today.deliveredOrderValue, 350);
    expect(today.deliveryFees, 50);
    expect(today.averageOrderValue, 175);
    expect(today.averageDeliveryFee, 25);
    expect(today.completionRate, closeTo(2 / 3, 0.0001));
    expect(today.cancellationRate, closeTo(1 / 3, 0.0001));
    expect(today.averageLineCount, 1.5);
    expect(today.averageWeightKg, 2.0);
    expect(today.totalUnitsSold, 4);
    expect(today.missingCreatedAtOrders, 1);

    expect(
      today.averageTimeToAssignment,
      const Duration(minutes: 7, seconds: 30),
    );
    expect(
      today.medianTimeToAssignment,
      const Duration(minutes: 7, seconds: 30),
    );
    expect(today.averageDeliveryTime, const Duration(minutes: 30));
    expect(today.medianDeliveryTime, const Duration(minutes: 30));
    expect(today.averageEndToEndTime, const Duration(minutes: 37, seconds: 30));
    expect(today.medianEndToEndTime, const Duration(minutes: 37, seconds: 30));
    expect(today.totalDeliveredDistanceKm, 6.5);
    expect(today.averageDeliveredDistanceKm, 3.25);
    expect(today.distanceBands.map((band) => band.orders), [1, 1, 0]);

    final last7 = AdminAnalytics.fromData(
      orders: orders,
      products: const [],
      riders: const [],
      complaints: const [],
      period: AnalyticsPeriod.last7Days,
      now: now,
    );
    expect(last7.ordersPlaced, 4);
    expect(last7.deliveredOrders, 3);
    expect(last7.deliveredOrderValue, 850);

    final last30 = AdminAnalytics.fromData(
      orders: orders,
      products: const [],
      riders: const [],
      complaints: const [],
      period: AnalyticsPeriod.last30Days,
      now: now,
    );
    expect(last30.ordersPlaced, 5);
    expect(last30.deliveredOrders, 4);
    expect(last30.deliveredOrderValue, 940);

    final allTime = AdminAnalytics.fromData(
      orders: orders,
      products: const [],
      riders: const [],
      complaints: const [],
      period: AnalyticsPeriod.allTime,
      now: now,
    );
    expect(allTime.ordersPlaced, 7);
    expect(allTime.deliveredOrders, 5);
    expect(allTime.deliveredOrderValue, 1010);
    expect(allTime.pendingOrders, 1);
  });

  test('sales insights aggregate products and categories', () {
    final now = DateTime(2026, 12, 19, 15);
    const products = [
      Product(
        id: 'p-apple',
        name: 'Apples',
        price: 50,
        unit: 'kg',
        category: 'Fruits',
      ),
      Product(
        id: 'p-milk',
        name: 'Milk',
        price: 100,
        unit: 'liter',
        category: 'Dairy',
      ),
      Product(
        id: 'p-bread',
        name: 'Bread',
        price: 40,
        unit: 'loaf',
        category: 'Bakery',
      ),
      Product(
        id: 'p-juice',
        name: 'Hidden Juice',
        price: 80,
        unit: 'liter',
        category: 'Beverages',
        active: false,
      ),
    ];
    final firstOrder = _order(
      id: 'a',
      uid: 'u1',
      status: OrderStatuses.delivered,
      createdAt: DateTime(2026, 12, 19, 9),
      total: 230,
      items: [
        _item(name: 'Apples', productId: 'p-apple', qty: 2, lineTotal: 100),
        _item(name: 'Milk', productId: 'p-milk', qty: 1, lineTotal: 100),
      ],
    );
    final secondOrder = _order(
      id: 'b',
      uid: 'u2',
      status: OrderStatuses.delivered,
      createdAt: DateTime(2026, 12, 19, 10),
      total: 220,
      items: [
        _item(name: 'Apples', productId: 'p-apple', qty: 3, lineTotal: 150),
        _item(name: 'Bread', qty: 1, lineTotal: 40),
      ],
    );

    final analytics = AdminAnalytics.fromData(
      orders: [firstOrder, secondOrder],
      products: products,
      riders: const [],
      complaints: const [],
      period: AnalyticsPeriod.today,
      now: now,
    );
    expect(analytics.totalUnitsSold, 7);
    expect(analytics.topProducts.map((entry) => entry.name), [
      'Apples',
      'Milk',
      'Bread',
    ]);
    expect(analytics.topProducts.first.units, 5);
    expect(analytics.topProducts.first.revenue, 250);
    expect(analytics.topProducts.first.orders, 2);

    expect(analytics.topCategories.map((entry) => entry.category), [
      'Fruits',
      'Dairy',
      'Bakery',
    ]);
    expect(analytics.topCategories.first.units, 5);
    expect(analytics.topCategories.first.revenue, 250);
    expect(analytics.topCategories.last.revenue, 40);
  });

  test('delivery performance, riders, backlog and complaints are derived', () {
    final now = DateTime(2026, 12, 19, 12);
    const riders = [
      RiderApplication(
        uid: 'r1',
        name: 'Ayesha',
        email: 'a@example.com',
        phone: '1',
        cnic: '1',
        licenseNumber: '1',
        vehicleNumber: 'V1',
        status: RiderApplicationStatus.approved,
        active: true,
        isOnline: true,
      ),
      RiderApplication(
        uid: 'r2',
        name: 'Bilal',
        email: 'b@example.com',
        phone: '2',
        cnic: '2',
        licenseNumber: '2',
        vehicleNumber: 'V2',
        status: RiderApplicationStatus.approved,
        active: true,
        isOnline: false,
      ),
      RiderApplication(
        uid: 'r3',
        name: 'Disabled rider',
        email: 'c@example.com',
        phone: '3',
        cnic: '3',
        licenseNumber: '3',
        vehicleNumber: 'V3',
        status: RiderApplicationStatus.approved,
        active: false,
        isOnline: true,
      ),
    ];
    final orders = [
      _order(
        id: 'o1',
        uid: 'u1',
        status: OrderStatuses.delivered,
        createdAt: DateTime(2026, 12, 19, 10),
        assignedAt: DateTime(2026, 12, 19, 10, 15),
        deliveredAt: DateTime(2026, 12, 19, 10, 45),
        total: 200,
        distanceKm: 4,
        riderId: 'r1',
        attempts: [
          DeliveryAttempt(
            riderId: 'r1',
            riderName: 'Ayesha',
            reason: 'Customer not answering',
          ),
        ],
      ),
      _order(
        id: 'o2',
        uid: 'u2',
        status: OrderStatuses.delivered,
        createdAt: DateTime(2026, 12, 19, 9),
        assignedAt: DateTime(2026, 12, 19, 9, 5),
        deliveredAt: DateTime(2026, 12, 19, 9, 25),
        total: 150,
        distanceKm: 7,
        riderId: 'r2',
        attempts: const [
          DeliveryAttempt(
            riderId: 'r2',
            riderName: 'Bilal',
            reason: 'Customer not home',
          ),
          DeliveryAttempt(
            riderId: 'r2',
            riderName: 'Bilal',
            reason: 'Customer not home',
          ),
          DeliveryAttempt(riderId: 'r2', riderName: 'Bilal', reason: '   '),
        ],
      ),
      _order(
        id: 'o3',
        uid: 'u3',
        status: OrderStatuses.assigned,
        createdAt: DateTime(2026, 12, 19, 11, 30),
        assignedAt: DateTime(2026, 12, 19, 11, 40),
        riderId: 'r1',
        total: 100,
      ),
      _order(
        id: 'o4',
        uid: 'u4',
        status: OrderStatuses.pending,
        createdAt: DateTime(2026, 12, 19, 10),
        total: 100,
      ),
      _order(
        id: 'o5',
        uid: 'u5',
        status: OrderStatuses.pending,
        createdAt: DateTime(2026, 12, 19, 9),
        total: 100,
      ),
      _order(
        id: 'o6',
        uid: 'u6',
        status: OrderStatuses.assigned,
        createdAt: DateTime(2026, 12, 18, 18),
        assignedAt: DateTime(2026, 12, 18, 18, 10),
        riderId: 'r2',
        total: 100,
      ),
      _order(
        id: 'o7',
        uid: 'u7',
        status: OrderStatuses.pending,
        createdAt: DateTime(2026, 12, 18, 16),
        total: 100,
      ),
    ];
    final complaints = [
      Complaint(
        id: 'c1',
        uid: 'u1',
        text: 'Late delivery',
        resolved: true,
        createdAt: DateTime(2026, 12, 19, 8),
        resolvedAt: DateTime(2026, 12, 19, 9, 30),
      ),
      Complaint(
        id: 'c2',
        uid: 'u2',
        text: 'Missing item',
        createdAt: DateTime(2026, 12, 19, 9),
      ),
      Complaint(
        id: 'c3',
        uid: 'u3',
        text: 'Old resolved',
        resolved: true,
        createdAt: DateTime(2026, 12, 18, 8),
        resolvedAt: DateTime(2026, 12, 18, 8, 30),
      ),
      Complaint(
        id: 'c4',
        uid: 'u4',
        text: 'Old open',
        createdAt: DateTime(2026, 12, 10, 8),
      ),
    ];

    final analytics = AdminAnalytics.fromData(
      orders: orders,
      products: const [],
      riders: riders,
      complaints: complaints,
      period: AnalyticsPeriod.today,
      now: now,
    );

    expect(analytics.ordersPlaced, 5);
    expect(analytics.deliveredOrders, 2);
    expect(analytics.pendingOrders, 2);
    expect(analytics.assignedOrders, 1);
    expect(analytics.deliveredOrderValue, 350);
    expect(analytics.averageOrderValue, 175);
    expect(analytics.completionRate, closeTo(0.4, 0.0001));

    expect(analytics.averageTimeToAssignment, const Duration(minutes: 10));
    expect(analytics.medianTimeToAssignment, const Duration(minutes: 10));
    expect(analytics.averageDeliveryTime, const Duration(minutes: 25));
    expect(analytics.medianDeliveryTime, const Duration(minutes: 25));
    expect(analytics.averageEndToEndTime, const Duration(minutes: 35));
    expect(analytics.medianEndToEndTime, const Duration(minutes: 35));
    expect(analytics.totalDeliveredDistanceKm, 11);
    expect(analytics.averageDeliveredDistanceKm, 5.5);
    expect(analytics.distanceBands.map((band) => band.orders), [0, 1, 1]);

    expect(analytics.failedAttemptOrders, 2);
    expect(analytics.failedAttemptCount, 4);
    expect(analytics.returnReasons.map((entry) => entry.reason), [
      'Customer not home',
      'Customer not answering',
      'No reason recorded',
    ]);
    expect(analytics.returnReasons.map((entry) => entry.count), [2, 1, 1]);

    expect(analytics.riders.map((rider) => rider.name), [
      'Ayesha',
      'Bilal',
      'Disabled rider',
    ]);
    final ayesha = analytics.riders[0];
    expect(ayesha.delivered, 1);
    expect(ayesha.activeDeliveries, 1);
    expect(ayesha.failedAttempts, 1);
    expect(ayesha.distanceKm, 4);
    expect(ayesha.averageDeliveryTime, const Duration(minutes: 30));
    expect(ayesha.active, isTrue);
    expect(ayesha.isOnline, isTrue);
    final bilal = analytics.riders[1];
    expect(bilal.delivered, 1);
    expect(bilal.activeDeliveries, 1);
    expect(bilal.failedAttempts, 3);
    expect(bilal.distanceKm, 7);
    expect(bilal.averageDeliveryTime, const Duration(minutes: 20));
    expect(bilal.isOnline, isFalse);
    expect(analytics.riders.last.active, isFalse);

    expect(analytics.liveOnlineRiders, 1);
    expect(analytics.liveActiveRiders, 2);
    expect(analytics.liveApprovedRiders, 3);
    expect(analytics.liveUnassignedOrders, 3);
    expect(analytics.oldestUnassignedAge, const Duration(hours: 20));
    expect(analytics.liveAssignedOrders, 2);

    expect(analytics.complaintsInPeriod, 2);
    expect(analytics.resolvedComplaintsInPeriod, 1);
    expect(analytics.unresolvedComplaints, 2);
    expect(analytics.averageResolutionTime, const Duration(minutes: 90));
    expect(analytics.complaintsPer100Delivered, 100);
  });

  test('customer insights separate new, returning and repeat buyers', () {
    final now = DateTime(2026, 12, 19, 15);
    final orders = [
      _order(
        id: 'u1-old',
        uid: 'u1',
        status: OrderStatuses.delivered,
        createdAt: DateTime(2026, 11, 1, 10),
        deliveredAt: DateTime(2026, 11, 1, 10, 30),
        total: 100,
        customerName: 'Asha',
      ),
      _order(
        id: 'u1-1',
        uid: 'u1',
        status: OrderStatuses.delivered,
        createdAt: DateTime(2026, 12, 15, 10),
        deliveredAt: DateTime(2026, 12, 15, 10, 30),
        total: 150,
        customerName: 'Asha',
      ),
      _order(
        id: 'u1-2',
        uid: 'u1',
        status: OrderStatuses.delivered,
        createdAt: DateTime(2026, 12, 18, 10),
        deliveredAt: DateTime(2026, 12, 18, 10, 30),
        total: 50,
        customerName: 'Asha',
      ),
      _order(
        id: 'u2-1',
        uid: 'u2',
        status: OrderStatuses.delivered,
        createdAt: DateTime(2026, 12, 16, 10),
        deliveredAt: DateTime(2026, 12, 16, 10, 30),
        total: 300,
        customerName: 'Bilal',
      ),
      _order(
        id: 'u2-2',
        uid: 'u2',
        status: OrderStatuses.delivered,
        createdAt: DateTime(2026, 12, 17, 10),
        deliveredAt: DateTime(2026, 12, 17, 10, 30),
        total: 100,
        customerName: 'Bilal',
      ),
      _order(
        id: 'u3-1',
        uid: 'u3',
        status: OrderStatuses.delivered,
        createdAt: DateTime(2026, 12, 19, 10),
        deliveredAt: DateTime(2026, 12, 19, 10, 30),
        total: 120,
        customerName: 'Chand',
      ),
    ];

    final last7 = AdminAnalytics.fromData(
      orders: orders,
      products: const [],
      riders: const [],
      complaints: const [],
      period: AnalyticsPeriod.last7Days,
      now: now,
    );
    expect(last7.uniqueCustomers, 3);
    expect(last7.newCustomers, 2);
    expect(last7.returningCustomers, 1);
    expect(last7.repeatCustomers, 2);
    expect(last7.repeatPurchaseRate, closeTo(2 / 3, 0.0001));
    expect(last7.averageOrdersPerCustomer, closeTo(5 / 3, 0.0001));
    expect(last7.averageSpendPerCustomer, 240);
    expect(last7.topCustomers.map((customer) => customer.uid), [
      'u2',
      'u1',
      'u3',
    ]);
    expect(last7.topCustomers.first.spend, 400);
    expect(last7.topCustomers.first.orders, 2);

    final today = AdminAnalytics.fromData(
      orders: orders,
      products: const [],
      riders: const [],
      complaints: const [],
      period: AnalyticsPeriod.today,
      now: now,
    );
    expect(today.uniqueCustomers, 1);
    expect(today.newCustomers, 1);
    expect(today.returningCustomers, 0);
    expect(today.repeatCustomers, 0);

    final allTime = AdminAnalytics.fromData(
      orders: orders,
      products: const [],
      riders: const [],
      complaints: const [],
      period: AnalyticsPeriod.allTime,
      now: now,
    );
    expect(allTime.deliveredOrders, 6);
    expect(allTime.uniqueCustomers, 3);
    expect(allTime.newCustomers, 1);
    expect(allTime.returningCustomers, 2);
    expect(allTime.repeatCustomers, 2);
    expect(allTime.averageOrdersPerCustomer, 2);
    expect(allTime.averageSpendPerCustomer, closeTo(820 / 3, 0.0001));
    expect(allTime.topCustomers.first.spend, 400);
    expect(allTime.topCustomers[1].spend, 300);
  });

  test('empty data produces neutral metrics', () {
    final analytics = AdminAnalytics.fromData(
      orders: const [],
      products: const [],
      riders: const [],
      complaints: const [],
      period: AnalyticsPeriod.today,
      now: DateTime(2026, 12, 19, 12),
    );

    expect(analytics.ordersPlaced, 0);
    expect(analytics.deliveredOrders, 0);
    expect(analytics.deliveredOrderValue, 0);
    expect(analytics.averageOrderValue, 0);
    expect(analytics.completionRate, 0);
    expect(analytics.cancellationRate, 0);
    expect(analytics.topProducts, isEmpty);
    expect(analytics.topCategories, isEmpty);
    expect(analytics.topCustomers, isEmpty);
    expect(analytics.averageTimeToAssignment, isNull);
    expect(analytics.averageDeliveryTime, isNull);
    expect(analytics.averageEndToEndTime, isNull);
    expect(analytics.averageResolutionTime, isNull);
    expect(analytics.riders, isEmpty);
    expect(analytics.liveUnassignedOrders, 0);
    expect(analytics.oldestUnassignedAge, isNull);
    expect(analytics.distanceBands.map((band) => band.orders), [0, 0, 0]);
    expect(analytics.complaintsPer100Delivered, 0);
  });
}

Order _order({
  required String id,
  required String uid,
  required String status,
  DateTime? createdAt,
  DateTime? assignedAt,
  DateTime? deliveredAt,
  DateTime? cancelledAt,
  double total = 120,
  double deliveryFee = 20,
  double distanceKm = 2,
  String paymentMethod = 'cod',
  String customerName = '',
  String? riderId,
  String? riderName,
  int? lineCount,
  double weightKg = 1,
  List<OrderItem> items = const [],
  List<DeliveryAttempt> attempts = const [],
}) {
  return Order(
    id: id,
    uid: uid,
    trackingId: id,
    items: items,
    subtotal: total - deliveryFee,
    deliveryFee: deliveryFee,
    total: total,
    paymentMethod: paymentMethod,
    deliveryAddress: 'Test address',
    billingAddress: 'Test address',
    distanceKm: distanceKm,
    status: status,
    customerName: customerName,
    riderId: riderId,
    riderName: riderName,
    deliveryAttempts: attempts,
    lineCount: lineCount ?? items.length,
    totalWeightKg: weightKg,
    assignedAt: assignedAt,
    deliveredAt: deliveredAt,
    cancelledAt: cancelledAt,
    createdAt: createdAt,
  );
}

OrderItem _item({
  required String name,
  String productId = '',
  double qty = 1,
  double lineTotal = 0,
  double unitPrice = 0,
  String unit = 'pc',
}) {
  return OrderItem(
    name: name,
    productId: productId,
    qty: qty,
    unit: unit,
    unitPrice: unitPrice,
    lineTotal: lineTotal,
  );
}
