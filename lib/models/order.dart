import 'package:cloud_firestore/cloud_firestore.dart';

/// Status values shown to customers and used by rider/admin workflows.
class OrderStatuses {
  OrderStatuses._();

  static const String pending = 'pending';
  static const String assigned = 'assigned';
  static const String delivered = 'delivered';
  static const String cancelled = 'cancelled';
}

/// Payment state stored with an order.
///
/// `pending` means cash is still due on delivery. `simulated_paid` records that
/// the in-app card flow completed locally; no real payment is ever charged.
class PaymentStatuses {
  PaymentStatuses._();

  static const String pending = 'pending';
  static const String simulatedPaid = 'simulated_paid';

  static String forMethod(String method) {
    return method == 'card' ? simulatedPaid : pending;
  }

  static String label(String? status) {
    switch (status) {
      case simulatedPaid:
        return 'Card simulation completed (no real charge)';
      case pending:
        return 'Payment due on delivery';
      default:
        return 'Payment status unavailable';
    }
  }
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
      name: _string(map['name']),
      qty: _double(map['qty']),
      unit: _string(map['unit']),
      unitPrice: _double(map['unitPrice']),
      lineTotal: _double(map['lineTotal']),
      productId: _string(map['productId']),
      weightKg: _double(map['weightKg']),
    );
  }

  static String _string(dynamic value) => value is String ? value : '';

  static double _double(dynamic value) {
    return value is num && value.isFinite ? value.toDouble() : 0;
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
    return DeliveryAttempt(
      riderId: _string(map['riderId']),
      riderName: _string(map['riderName']),
      reason: _string(map['reason']),
      at: _date(map['at']),
    );
  }

  static String _string(dynamic value) => value is String ? value : '';

  static DateTime? _date(dynamic value) {
    if (value is Timestamp) {
      return value.toDate();
    }
    if (value is DateTime) {
      return value;
    }
    return null;
  }
}

/// A saved order document at `orders/{trackingId}`.
///
/// `createdAt` is deliberately not part of [toMap]; the service adds
/// `FieldValue.serverTimestamp()` so the timestamp comes from the server.
/// [isSummary] marks the sanitized, pre-claim rider-pool projection created by
/// [Order.fromPoolMap]; it intentionally contains no customer PII or items.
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
    this.paymentStatus,
    this.isSummary = false,
  });

  final String id;
  final String uid;
  final List<OrderItem> items;
  final double subtotal;
  final double deliveryFee;
  final double total;

  /// Either `cod` or `card`. No card details are ever stored.
  final String paymentMethod;

  /// Stored payment state; defaults from [paymentMethod] when omitted.
  final String? paymentStatus;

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

  /// Legacy field kept readable for old order documents. Returned orders are
  /// available to every rider, so this list no longer blocks claims.
  final List<String> blockedRiderIds;

  final DateTime? assignedAt;
  final DateTime? deliveredAt;
  final DateTime? cancelledAt;
  final DateTime? createdAt;

  /// True for the redacted `orderPool` projection shown before a rider claims
  /// an order. Full details are loaded only after assignment.
  final bool isSummary;

  String get effectivePaymentStatus =>
      paymentStatus ?? PaymentStatuses.forMethod(paymentMethod);

  bool get canBeClaimed =>
      status == OrderStatuses.pending && (riderId == null || riderId!.isEmpty);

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
      paymentStatus: paymentStatus,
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
      isSummary: isSummary,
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
      'paymentStatus': effectivePaymentStatus,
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

  /// Sanitized projection written to `orderPool/{orderId}`. This must never
  /// include customer identity, phone, addresses, coordinates or items.
  Map<String, dynamic> toPoolMap() {
    return {
      'trackingId': trackingId,
      'status': OrderStatuses.pending,
      'deliveryFee': deliveryFee,
      'total': total,
      'distanceKm': distanceKm,
      'lineCount': lineCount,
    };
  }

  factory Order.fromMap(String id, Map<String, dynamic> map) {
    final paymentMethod = _string(map['paymentMethod']);
    final rawPaymentStatus = map['paymentStatus'];
    return Order(
      id: id,
      uid: _string(map['uid']),
      items: _mapList(map['items']).map(OrderItem.fromMap).toList(),
      subtotal: _double(map['subtotal']),
      deliveryFee: _double(map['deliveryFee']),
      total: _double(map['total']),
      paymentMethod: paymentMethod,
      paymentStatus: rawPaymentStatus is String && rawPaymentStatus.isNotEmpty
          ? rawPaymentStatus
          : PaymentStatuses.forMethod(paymentMethod),
      deliveryAddress: _string(map['deliveryAddress']),
      billingAddress: _string(map['billingAddress']),
      distanceKm: _double(map['distanceKm']),
      trackingId: _string(map['trackingId']),
      customerName: _string(map['customerName']),
      customerPhone: _string(map['customerPhone']),
      deliveryLat: _double(map['deliveryLat']),
      deliveryLng: _double(map['deliveryLng']),
      totalWeightKg: _double(map['totalWeightKg']),
      lineCount: _int(map['lineCount']),
      status: _string(map['status'], OrderStatuses.pending),
      riderId: _nullableString(map['riderId']),
      riderName: _nullableString(map['riderName']),
      deliveryAttempts: _mapList(
        map['deliveryAttempts'],
      ).map(DeliveryAttempt.fromMap).toList(),
      blockedRiderIds: _stringList(map['blockedRiderIds']),
      assignedAt: _date(map['assignedAt']),
      deliveredAt: _date(map['deliveredAt']),
      cancelledAt: _date(map['cancelledAt']),
      createdAt: _date(map['createdAt']),
    );
  }

  /// Parses a redacted rider-pool summary. Malformed values fall back safely.
  factory Order.fromPoolMap(String id, Map<String, dynamic> map) {
    final total = _double(map['total']);
    final deliveryFee = _double(map['deliveryFee']);
    final subtotal = total - deliveryFee;
    return Order(
      id: id,
      uid: '',
      items: const <OrderItem>[],
      subtotal: subtotal < 0 ? 0 : subtotal,
      deliveryFee: deliveryFee,
      total: total,
      paymentMethod: '',
      paymentStatus: null,
      deliveryAddress: '',
      billingAddress: '',
      distanceKm: _double(map['distanceKm']),
      trackingId: _string(map['trackingId']),
      lineCount: _int(map['lineCount']),
      status: _string(map['status'], OrderStatuses.pending),
      createdAt: _date(map['createdAt']),
      isSummary: true,
    );
  }

  static String _string(dynamic value, [String fallback = '']) {
    return value is String ? value : fallback;
  }

  static String? _nullableString(dynamic value) {
    return value is String && value.isNotEmpty ? value : null;
  }

  static double _double(dynamic value, [double fallback = 0]) {
    return value is num && value.isFinite ? value.toDouble() : fallback;
  }

  static int _int(dynamic value, [int fallback = 0]) {
    return value is num && value.isFinite ? value.toInt() : fallback;
  }

  static List<Map<String, dynamic>> _mapList(dynamic value) {
    if (value is! List) {
      return const <Map<String, dynamic>>[];
    }
    final maps = <Map<String, dynamic>>[];
    for (final entry in value) {
      if (entry is Map) {
        try {
          maps.add(Map<String, dynamic>.from(entry));
        } catch (_) {
          // Ignore malformed entries so one bad element cannot poison a stream.
        }
      }
    }
    return maps;
  }

  static List<String> _stringList(dynamic value) {
    if (value is! List) {
      return const <String>[];
    }
    return value.whereType<String>().toList(growable: false);
  }

  static DateTime? _date(dynamic value) {
    if (value is Timestamp) {
      return value.toDate();
    }
    if (value is DateTime) {
      return value;
    }
    return null;
  }
}
