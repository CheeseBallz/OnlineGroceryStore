import 'package:cloud_firestore/cloud_firestore.dart';

/// One item snapshot inside a saved order.
class OrderItem {
  const OrderItem({
    required this.name,
    required this.qty,
    required this.unit,
    required this.unitPrice,
    required this.lineTotal,
  });

  final String name;
  final double qty;
  final String unit;
  final double unitPrice;
  final double lineTotal;

  Map<String, dynamic> toMap() {
    return {
      'name': name,
      'qty': qty,
      'unit': unit,
      'unitPrice': unitPrice,
      'lineTotal': lineTotal,
    };
  }

  factory OrderItem.fromMap(Map<String, dynamic> map) {
    return OrderItem(
      name: map['name'] as String? ?? '',
      qty: (map['qty'] as num?)?.toDouble() ?? 0,
      unit: map['unit'] as String? ?? '',
      unitPrice: (map['unitPrice'] as num?)?.toDouble() ?? 0,
      lineTotal: (map['lineTotal'] as num?)?.toDouble() ?? 0,
    );
  }
}

/// A locked order document saved at `orders/{autoId}`.
///
/// `createdAt` is deliberately not part of [toMap]; `FirestoreOrderService`
/// adds `FieldValue.serverTimestamp()` so the timestamp comes from the server.
class Order {
  const Order({
    required this.uid,
    required this.items,
    required this.subtotal,
    required this.deliveryFee,
    required this.total,
    required this.paymentMethod,
    required this.deliveryAddress,
    required this.billingAddress,
    required this.distanceKm,
    required this.trackingId,
    this.status = 'locked',
    this.createdAt,
  });

  final String uid;
  final List<OrderItem> items;
  final double subtotal;
  final double deliveryFee;
  final double total;

  /// Either `cod` or `card`. No card details are ever stored.
  final String paymentMethod;

  final String deliveryAddress;
  final String billingAddress;
  final double distanceKm;
  final String trackingId;

  /// Always `locked` for orders created by this app.
  final String status;

  final DateTime? createdAt;

  Map<String, dynamic> toMap() {
    return {
      'uid': uid,
      'items': items.map((item) => item.toMap()).toList(),
      'subtotal': subtotal,
      'deliveryFee': deliveryFee,
      'total': total,
      'paymentMethod': paymentMethod,
      'deliveryAddress': deliveryAddress,
      'billingAddress': billingAddress,
      'distanceKm': distanceKm,
      'trackingId': trackingId,
      'status': status,
    };
  }

  factory Order.fromMap(Map<String, dynamic> map) {
    final itemValues = map['items'] as List<dynamic>? ?? <dynamic>[];
    final createdAtValue = map['createdAt'];
    return Order(
      uid: map['uid'] as String? ?? '',
      items: itemValues
          .map(
            (item) => OrderItem.fromMap(
              Map<String, dynamic>.from(item as Map<dynamic, dynamic>),
            ),
          )
          .toList(),
      subtotal: (map['subtotal'] as num?)?.toDouble() ?? 0,
      deliveryFee: (map['deliveryFee'] as num?)?.toDouble() ?? 0,
      total: (map['total'] as num?)?.toDouble() ?? 0,
      paymentMethod: map['paymentMethod'] as String? ?? '',
      deliveryAddress: map['deliveryAddress'] as String? ?? '',
      billingAddress: map['billingAddress'] as String? ?? '',
      distanceKm: (map['distanceKm'] as num?)?.toDouble() ?? 0,
      trackingId: map['trackingId'] as String? ?? '',
      status: map['status'] as String? ?? 'locked',
      createdAt: createdAtValue is Timestamp ? createdAtValue.toDate() : null,
    );
  }
}
