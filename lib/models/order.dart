import 'package:cloud_firestore/cloud_firestore.dart';

/// Status values shown to customers and used by rider/admin workflows.
class OrderStatuses {
  OrderStatuses._();

  static const String pending = 'pending';
  static const String assigned = 'assigned';
  static const String delivered = 'delivered';
  static const String cancelled = 'cancelled';
}

/// One item snapshot inside a saved order.
class OrderItem {
  const OrderItem({
    required this.name,
    required this.qty,
    required this.unit,
    required this.unitPrice,
    required this.lineTotal,
    this.productId = '',
    this.weightKg = 0,
  });

  final String name;
  final double qty;
  final String unit;
  final double unitPrice;
  final double lineTotal;
  final String productId;

  /// Hidden shipping weight snapshot for this line, in kilograms.
  final double weightKg;

  Map<String, dynamic> toMap() {
    return {
      'name': name,
      'qty': qty,
      'unit': unit,
      'unitPrice': unitPrice,
      'lineTotal': lineTotal,
      'productId': productId,
      'weightKg': weightKg,
    };
  }

  factory OrderItem.fromMap(Map<String, dynamic> map) {
    return OrderItem(
      name: map['name'] as String? ?? '',
      qty: (map['qty'] as num?)?.toDouble() ?? 0,
      unit: map['unit'] as String? ?? '',
      unitPrice: (map['unitPrice'] as num?)?.toDouble() ?? 0,
      lineTotal: (map['lineTotal'] as num?)?.toDouble() ?? 0,
      productId: map['productId'] as String? ?? '',
      weightKg: (map['weightKg'] as num?)?.toDouble() ?? 0,
    );
  }
}

/// One failed delivery attempt logged by a rider.
class DeliveryAttempt {
  const DeliveryAttempt({
    required this.riderId,
    required this.riderName,
    required this.reason,
    this.at,
  });

  final String riderId;
  final String riderName;
  final String reason;
  final DateTime? at;

  Map<String, dynamic> toMap() {
    return {
      'riderId': riderId,
      'riderName': riderName,
      'reason': reason,
      'at': at == null ? null : Timestamp.fromDate(at!),
    };
  }

  factory DeliveryAttempt.fromMap(Map<String, dynamic> map) {
    final at = map['at'];
    return DeliveryAttempt(
      riderId: map['riderId'] as String? ?? '',
      riderName: map['riderName'] as String? ?? '',
      reason: map['reason'] as String? ?? '',
      at: at is Timestamp ? at.toDate() : null,
    );
  }
}

/// A saved order document at `orders/{autoId}`.
///
/// `createdAt` is deliberately not part of [toMap]; the service adds
/// `FieldValue.serverTimestamp()` so the timestamp comes from the server.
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
    this.id = '',
    this.customerName = '',
    this.customerPhone = '',
    this.deliveryLat = 0,
    this.deliveryLng = 0,
    this.totalWeightKg = 0,
    this.lineCount = 0,
    this.status = OrderStatuses.pending,
    this.riderId,
    this.riderName,
    this.deliveryAttempts = const <DeliveryAttempt>[],
    this.blockedRiderIds = const <String>[],
    this.assignedAt,
    this.deliveredAt,
    this.cancelledAt,
    this.createdAt,
  });

  final String id;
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

  final String customerName;
  final String customerPhone;
  final double deliveryLat;
  final double deliveryLng;

  /// Hidden weight and distinct-line snapshot used for the delivery surcharge.
  final double totalWeightKg;
  final int lineCount;

  /// One of [OrderStatuses.pending], assigned, delivered or cancelled.
  final String status;

  final String? riderId;
  final String? riderName;
  final List<DeliveryAttempt> deliveryAttempts;

  /// Riders who returned this order and may not claim it again.
  final List<String> blockedRiderIds;

  final DateTime? assignedAt;
  final DateTime? deliveredAt;
  final DateTime? cancelledAt;
  final DateTime? createdAt;

  bool get canBeClaimed =>
      status == OrderStatuses.pending && (riderId == null || riderId!.isEmpty);

  bool isBlockedFor(String riderId) {
    return blockedRiderIds.contains(riderId) ||
        deliveryAttempts.any((attempt) => attempt.riderId == riderId);
  }

  Order copyWith({
    String? id,
    String? status,
    String? riderId,
    bool clearRider = false,
    String? riderName,
    List<DeliveryAttempt>? deliveryAttempts,
    DateTime? assignedAt,
    bool clearAssignedAt = false,
    DateTime? deliveredAt,
    DateTime? cancelledAt,
  }) {
    return Order(
      id: id ?? this.id,
      uid: uid,
      items: items,
      subtotal: subtotal,
      deliveryFee: deliveryFee,
      total: total,
      paymentMethod: paymentMethod,
      deliveryAddress: deliveryAddress,
      billingAddress: billingAddress,
      distanceKm: distanceKm,
      trackingId: trackingId,
      customerName: customerName,
      customerPhone: customerPhone,
      deliveryLat: deliveryLat,
      deliveryLng: deliveryLng,
      totalWeightKg: totalWeightKg,
      lineCount: lineCount,
      status: status ?? this.status,
      riderId: clearRider ? null : (riderId ?? this.riderId),
      riderName: clearRider ? null : (riderName ?? this.riderName),
      deliveryAttempts: deliveryAttempts ?? this.deliveryAttempts,
      blockedRiderIds: blockedRiderIds,
      assignedAt: clearAssignedAt ? null : (assignedAt ?? this.assignedAt),
      deliveredAt: deliveredAt ?? this.deliveredAt,
      cancelledAt: cancelledAt ?? this.cancelledAt,
      createdAt: createdAt,
    );
  }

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
      'customerName': customerName,
      'customerPhone': customerPhone,
      'deliveryLat': deliveryLat,
      'deliveryLng': deliveryLng,
      'totalWeightKg': totalWeightKg,
      'lineCount': lineCount,
      'status': status,
      'riderId': riderId,
      'riderName': riderName,
      'deliveryAttempts': deliveryAttempts
          .map((attempt) => attempt.toMap())
          .toList(),
      'blockedRiderIds': blockedRiderIds,
    };
  }

  factory Order.fromMap(String id, Map<String, dynamic> map) {
    final itemValues = map['items'] as List<dynamic>? ?? <dynamic>[];
    final attemptValues =
        map['deliveryAttempts'] as List<dynamic>? ?? <dynamic>[];
    return Order(
      id: id,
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
      customerName: map['customerName'] as String? ?? '',
      customerPhone: map['customerPhone'] as String? ?? '',
      deliveryLat: (map['deliveryLat'] as num?)?.toDouble() ?? 0,
      deliveryLng: (map['deliveryLng'] as num?)?.toDouble() ?? 0,
      totalWeightKg: (map['totalWeightKg'] as num?)?.toDouble() ?? 0,
      lineCount: (map['lineCount'] as num?)?.toInt() ?? 0,
      status: map['status'] as String? ?? OrderStatuses.pending,
      riderId: map['riderId'] as String?,
      riderName: map['riderName'] as String?,
      deliveryAttempts: attemptValues
          .map(
            (attempt) => DeliveryAttempt.fromMap(
              Map<String, dynamic>.from(attempt as Map<dynamic, dynamic>),
            ),
          )
          .toList(),
      blockedRiderIds:
          (map['blockedRiderIds'] as List<dynamic>?)
              ?.map((value) => value.toString())
              .toList() ??
          const <String>[],
      assignedAt: _date(map['assignedAt']),
      deliveredAt: _date(map['deliveredAt']),
      cancelledAt: _date(map['cancelledAt']),
      createdAt: _date(map['createdAt']),
    );
  }

  static DateTime? _date(dynamic value) {
    return value is Timestamp ? value.toDate() : null;
  }
}
