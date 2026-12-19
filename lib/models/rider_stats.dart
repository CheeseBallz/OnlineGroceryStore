import 'order.dart';

/// Live delivery statistics derived from the orders assigned to one rider.
///
/// The rider order stream keeps delivered orders, so these values can be
/// calculated without an extra statistics collection. Returned orders are not
/// included because returning an order clears its rider assignment.
class RiderStats {
  const RiderStats({
    required this.delivered,
    required this.active,
    required this.deliveredToday,
    required this.grossDeliveryFees,
    required this.distanceKm,
    required this.averageDeliveryTime,
  });

  final int delivered;
  final int active;
  final int deliveredToday;

  /// Sum of customer delivery fees on delivered orders. This is not a rider
  /// payout or earnings ledger.
  final double grossDeliveryFees;

  /// Sum of route distance for delivered orders.
  final double distanceKm;

  /// Average assigned-to-delivered time for orders with both timestamps.
  final Duration? averageDeliveryTime;

  bool get isEmpty => delivered == 0 && active == 0;

  factory RiderStats.fromOrders(List<Order> orders, {DateTime? now}) {
    final current = (now ?? DateTime.now()).toLocal();
    var delivered = 0;
    var active = 0;
    var deliveredToday = 0;
    var grossDeliveryFees = 0.0;
    var distanceKm = 0.0;
    var timedDeliveries = 0;
    var totalDeliverySeconds = 0;

    for (final order in orders) {
      if (order.status == OrderStatuses.assigned) {
        active++;
        continue;
      }
      if (order.status != OrderStatuses.delivered) {
        continue;
      }

      delivered++;
      grossDeliveryFees += order.deliveryFee;
      distanceKm += order.distanceKm;

      final deliveredAt = order.deliveredAt;
      if (deliveredAt != null && _isSameLocalDay(deliveredAt, current)) {
        deliveredToday++;
      }

      final assignedAt = order.assignedAt;
      if (assignedAt != null && deliveredAt != null) {
        final seconds = deliveredAt.difference(assignedAt).inSeconds;
        if (seconds >= 0) {
          totalDeliverySeconds += seconds;
          timedDeliveries++;
        }
      }
    }

    return RiderStats(
      delivered: delivered,
      active: active,
      deliveredToday: deliveredToday,
      grossDeliveryFees: grossDeliveryFees,
      distanceKm: distanceKm,
      averageDeliveryTime: timedDeliveries == 0
          ? null
          : Duration(seconds: (totalDeliverySeconds / timedDeliveries).round()),
    );
  }

  static bool _isSameLocalDay(DateTime value, DateTime other) {
    final local = value.toLocal();
    return local.year == other.year &&
        local.month == other.month &&
        local.day == other.day;
  }
}
