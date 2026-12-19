import 'complaint.dart';
import 'order.dart';
import 'product.dart';
import 'role_models.dart';

/// Time window used by the admin analytics screen.
enum AnalyticsPeriod {
  today('Today'),
  last7Days('7 days'),
  last30Days('30 days'),
  allTime('All time');

  const AnalyticsPeriod(this.label);

  final String label;

  /// Local start of the selected window. `null` means all history.
  DateTime? startFor(DateTime now) {
    final local = now.toLocal();
    switch (this) {
      case AnalyticsPeriod.today:
        return DateTime(local.year, local.month, local.day);
      case AnalyticsPeriod.last7Days:
        return DateTime(local.year, local.month, local.day - 6);
      case AnalyticsPeriod.last30Days:
        return DateTime(local.year, local.month, local.day - 29);
      case AnalyticsPeriod.allTime:
        return null;
    }
  }
}

class ProductSales {
  const ProductSales({
    required this.key,
    required this.name,
    required this.units,
    required this.revenue,
    required this.orders,
  });

  final String key;
  final String name;
  final double units;
  final double revenue;
  final int orders;
}

class CategorySales {
  const CategorySales({
    required this.category,
    required this.units,
    required this.revenue,
  });

  final String category;
  final double units;
  final double revenue;
}

class CustomerSpend {
  const CustomerSpend({
    required this.uid,
    required this.name,
    required this.orders,
    required this.spend,
  });

  final String uid;
  final String name;
  final int orders;
  final double spend;
}

class ReturnReasonCount {
  const ReturnReasonCount({required this.reason, required this.count});

  final String reason;
  final int count;
}

class DistanceBandCount {
  const DistanceBandCount({required this.label, required this.orders});

  final String label;
  final int orders;
}

class RiderPerformance {
  const RiderPerformance({
    required this.uid,
    required this.name,
    required this.active,
    required this.isOnline,
    required this.delivered,
    required this.activeDeliveries,
    required this.failedAttempts,
    required this.distanceKm,
    required this.averageDeliveryTime,
  });

  final String uid;
  final String name;

  /// Admin-controlled account status.
  final bool active;

  /// Rider-managed availability.
  final bool isOnline;

  final int delivered;

  /// Live assigned orders currently in progress for this rider.
  final int activeDeliveries;

  final int failedAttempts;
  final double distanceKm;
  final Duration? averageDeliveryTime;
}

/// Store, shopping, delivery, rider and customer metrics derived from the
/// admin-readable Firestore collections.
///
/// Period metrics use orders *placed* in the selected window (by `createdAt`),
/// which keeps order outcomes, sales and delivery times on the same cohort.
/// Live operations figures (unassigned backlog, rider availability and
/// unresolved complaints) intentionally ignore the selected period.
class AdminAnalytics {
  const AdminAnalytics({
    required this.period,
    required this.generatedAt,
    required this.ordersPlaced,
    required this.deliveredOrders,
    required this.cancelledOrders,
    required this.pendingOrders,
    required this.assignedOrders,
    required this.deliveredOrderValue,
    required this.deliveryFees,
    required this.averageOrderValue,
    required this.completionRate,
    required this.cancellationRate,
    required this.averageLineCount,
    required this.averageWeightKg,
    required this.totalUnitsSold,
    required this.topProducts,
    required this.topCategories,
    required this.topCustomers,
    required this.uniqueCustomers,
    required this.newCustomers,
    required this.returningCustomers,
    required this.repeatCustomers,
    required this.repeatPurchaseRate,
    required this.averageOrdersPerCustomer,
    required this.averageSpendPerCustomer,
    required this.averageTimeToAssignment,
    required this.medianTimeToAssignment,
    required this.averageDeliveryTime,
    required this.medianDeliveryTime,
    required this.averageEndToEndTime,
    required this.medianEndToEndTime,
    required this.totalDeliveredDistanceKm,
    required this.averageDeliveredDistanceKm,
    required this.distanceBands,
    required this.failedAttemptOrders,
    required this.failedAttemptCount,
    required this.returnReasons,
    required this.riders,
    required this.liveOnlineRiders,
    required this.liveActiveRiders,
    required this.liveApprovedRiders,
    required this.liveUnassignedOrders,
    required this.oldestUnassignedAge,
    required this.liveAssignedOrders,
    required this.complaintsInPeriod,
    required this.unresolvedComplaints,
    required this.resolvedComplaintsInPeriod,
    required this.averageResolutionTime,
    required this.complaintsPer100Delivered,
    required this.missingCreatedAtOrders,
  });

  final AnalyticsPeriod period;
  final DateTime generatedAt;

  // Order and sales overview.
  final int ordersPlaced;
  final int deliveredOrders;
  final int cancelledOrders;
  final int pendingOrders;
  final int assignedOrders;
  final double deliveredOrderValue;

  /// Customer delivery fees on delivered orders. Not rider payout/earnings.
  final double deliveryFees;
  final double averageOrderValue;
  final double completionRate;
  final double cancellationRate;
  final double averageLineCount;
  final double averageWeightKg;
  final double totalUnitsSold;

  // Catalog insights.
  final List<ProductSales> topProducts;
  final List<CategorySales> topCategories;

  // Customer insights.
  final List<CustomerSpend> topCustomers;
  final int uniqueCustomers;
  final int newCustomers;
  final int returningCustomers;
  final int repeatCustomers;
  final double repeatPurchaseRate;
  final double averageOrdersPerCustomer;
  final double averageSpendPerCustomer;

  // Delivery performance.
  final Duration? averageTimeToAssignment;
  final Duration? medianTimeToAssignment;
  final Duration? averageDeliveryTime;
  final Duration? medianDeliveryTime;
  final Duration? averageEndToEndTime;
  final Duration? medianEndToEndTime;
  final double totalDeliveredDistanceKm;
  final double averageDeliveredDistanceKm;
  final List<DistanceBandCount> distanceBands;
  final int failedAttemptOrders;
  final int failedAttemptCount;
  final List<ReturnReasonCount> returnReasons;
  final List<RiderPerformance> riders;

  // Live operations.
  final int liveOnlineRiders;
  final int liveActiveRiders;
  final int liveApprovedRiders;
  final int liveUnassignedOrders;
  final Duration? oldestUnassignedAge;
  final int liveAssignedOrders;

  // Complaints.
  final int complaintsInPeriod;
  final int unresolvedComplaints;
  final int resolvedComplaintsInPeriod;
  final Duration? averageResolutionTime;
  final double complaintsPer100Delivered;

  /// Orders in the full dataset that have no `createdAt` timestamp.
  final int missingCreatedAtOrders;

  double get averageDeliveryFee =>
      deliveredOrders == 0 ? 0 : deliveryFees / deliveredOrders;

  factory AdminAnalytics.fromData({
    required List<Order> orders,
    required List<Product> products,
    required List<RiderApplication> riders,
    required List<Complaint> complaints,
    required AnalyticsPeriod period,
    DateTime? now,
  }) {
    final generatedAt = (now ?? DateTime.now()).toLocal();
    final periodStart = period.startFor(generatedAt);

    bool inPeriod(DateTime? timestamp) {
      final boundary = periodStart;
      if (boundary == null) {
        return true;
      }
      if (timestamp == null) {
        return false;
      }
      return !timestamp.toLocal().isBefore(boundary);
    }

    final periodOrders = orders
        .where((order) => inPeriod(order.createdAt))
        .toList(growable: false);
    final delivered = periodOrders
        .where((order) => order.status == OrderStatuses.delivered)
        .toList(growable: false);
    final cancelled = periodOrders
        .where((order) => order.status == OrderStatuses.cancelled)
        .toList(growable: false);
    final pending = periodOrders
        .where((order) => order.status == OrderStatuses.pending)
        .toList(growable: false);
    final assigned = periodOrders
        .where((order) => order.status == OrderStatuses.assigned)
        .toList(growable: false);

    var deliveredOrderValue = 0.0;
    var deliveryFees = 0.0;
    var totalLines = 0;
    var totalWeightKg = 0.0;
    var totalUnitsSold = 0.0;

    final productById = <String, Product>{};
    final productByName = <String, Product>{};
    for (final product in products) {
      final id = product.id.trim();
      if (id.isNotEmpty) {
        productById[id] = product;
      }
      final name = product.name.trim().toLowerCase();
      if (name.isNotEmpty) {
        productByName[name] = product;
      }
    }

    final productAggs = <String, _ProductAgg>{};
    final categoryAggs = <String, _CategoryAgg>{};

    for (final order in delivered) {
      deliveredOrderValue += order.total;
      deliveryFees += order.deliveryFee;
      totalLines += order.lineCount;
      totalWeightKg += order.totalWeightKg;

      final seenProducts = <String>{};
      for (final item in order.items) {
        final qty = item.qty.isFinite && item.qty > 0 ? item.qty : 0.0;
        final revenue = item.lineTotal.isFinite ? item.lineTotal : 0.0;
        final name = item.name.trim();
        final nameLower = name.toLowerCase();
        final productId = item.productId.trim();
        totalUnitsSold += qty;

        final key = productId.isNotEmpty ? 'id:$productId' : 'name:$nameLower';
        final productAgg = productAggs.putIfAbsent(
          key,
          () => _ProductAgg(key: key, name: name),
        );
        if (productAgg.name.isEmpty && name.isNotEmpty) {
          productAgg.name = name;
        }
        if (seenProducts.add(key)) {
          productAgg.orders++;
        }
        productAgg.units += qty;
        productAgg.revenue += revenue;

        final product = productById[productId] ?? productByName[nameLower];
        final category = product?.category.trim().isNotEmpty == true
            ? product!.category.trim()
            : 'Other / archived';
        final categoryAgg = categoryAggs.putIfAbsent(
          category,
          () => _CategoryAgg(category: category),
        );
        categoryAgg.units += qty;
        categoryAgg.revenue += revenue;
      }
    }

    final averageOrderValue = delivered.isEmpty
        ? 0.0
        : deliveredOrderValue / delivered.length;
    final averageLineCount = delivered.isEmpty
        ? 0.0
        : totalLines / delivered.length;
    final averageWeightKg = delivered.isEmpty
        ? 0.0
        : totalWeightKg / delivered.length;

    final topProducts =
        productAggs.values
            .map(
              (agg) => ProductSales(
                key: agg.key,
                name: agg.name.isEmpty ? 'Unnamed product' : agg.name,
                units: agg.units,
                revenue: agg.revenue,
                orders: agg.orders,
              ),
            )
            .toList()
          ..sort((a, b) {
            final byRevenue = b.revenue.compareTo(a.revenue);
            if (byRevenue != 0) {
              return byRevenue;
            }
            final byUnits = b.units.compareTo(a.units);
            return byUnits != 0
                ? byUnits
                : a.name.toLowerCase().compareTo(b.name.toLowerCase());
          });

    final topCategories =
        categoryAggs.values
            .map(
              (agg) => CategorySales(
                category: agg.category,
                units: agg.units,
                revenue: agg.revenue,
              ),
            )
            .toList()
          ..sort((a, b) {
            final byRevenue = b.revenue.compareTo(a.revenue);
            return byRevenue != 0
                ? byRevenue
                : a.category.toLowerCase().compareTo(b.category.toLowerCase());
          });

    // Customers.
    final firstDeliveredAt = <String, DateTime>{};
    for (final order in orders) {
      if (order.status != OrderStatuses.delivered) {
        continue;
      }
      final uid = order.uid.trim();
      if (uid.isEmpty) {
        continue;
      }
      final timestamp = order.deliveredAt ?? order.createdAt;
      if (timestamp == null) {
        continue;
      }
      final existing = firstDeliveredAt[uid];
      if (existing == null || timestamp.isBefore(existing)) {
        firstDeliveredAt[uid] = timestamp;
      }
    }

    final customerAggs = <String, _CustomerAgg>{};
    for (final order in delivered) {
      final uid = order.uid.trim();
      if (uid.isEmpty) {
        continue;
      }
      final agg = customerAggs.putIfAbsent(uid, () => _CustomerAgg(uid: uid));
      agg.orders++;
      agg.spend += order.total;
      final name = order.customerName.trim();
      if (agg.name.isEmpty && name.isNotEmpty) {
        agg.name = name;
      }
    }
    final uniqueCustomers = customerAggs.length;
    final repeatCustomers = customerAggs.values
        .where((customer) => customer.orders >= 2)
        .length;
    var newCustomers = 0;
    var returningCustomers = 0;
    final start = periodStart;
    if (start == null) {
      newCustomers = uniqueCustomers - repeatCustomers;
      returningCustomers = repeatCustomers;
    } else {
      for (final uid in customerAggs.keys) {
        final first = firstDeliveredAt[uid];
        final returning = first != null && first.toLocal().isBefore(start);
        if (returning) {
          returningCustomers++;
        } else {
          newCustomers++;
        }
      }
    }
    final topCustomers =
        customerAggs.values
            .map(
              (agg) => CustomerSpend(
                uid: agg.uid,
                name: agg.name,
                orders: agg.orders,
                spend: agg.spend,
              ),
            )
            .toList()
          ..sort((a, b) {
            final bySpend = b.spend.compareTo(a.spend);
            if (bySpend != 0) {
              return bySpend;
            }
            final byOrders = b.orders.compareTo(a.orders);
            return byOrders != 0 ? byOrders : a.uid.compareTo(b.uid);
          });
    final totalCustomerOrders = customerAggs.values.fold<int>(
      0,
      (sum, customer) => sum + customer.orders,
    );
    final totalCustomerSpend = customerAggs.values.fold<double>(
      0,
      (sum, customer) => sum + customer.spend,
    );

    // Delivery timing and distance.
    final assignmentSeconds = <int>[];
    final riderSeconds = <int>[];
    final endToEndSeconds = <int>[];
    var totalDistanceKm = 0.0;
    var under3Km = 0;
    var between3And6Km = 0;
    var over6Km = 0;

    for (final order in periodOrders) {
      final created = order.createdAt;
      final assignedAt = order.assignedAt;
      if (created != null && assignedAt != null) {
        final seconds = assignedAt.difference(created).inSeconds;
        if (seconds >= 0) {
          assignmentSeconds.add(seconds);
        }
      }
    }

    for (final order in delivered) {
      final distance = order.distanceKm.isFinite && order.distanceKm > 0
          ? order.distanceKm
          : 0.0;
      totalDistanceKm += distance;
      if (distance < 3) {
        under3Km++;
      } else if (distance <= 6) {
        between3And6Km++;
      } else {
        over6Km++;
      }

      final assignedAt = order.assignedAt;
      final deliveredAt = order.deliveredAt;
      final created = order.createdAt;
      if (assignedAt != null && deliveredAt != null) {
        final seconds = deliveredAt.difference(assignedAt).inSeconds;
        if (seconds >= 0) {
          riderSeconds.add(seconds);
        }
      }
      if (created != null && deliveredAt != null) {
        final seconds = deliveredAt.difference(created).inSeconds;
        if (seconds >= 0) {
          endToEndSeconds.add(seconds);
        }
      }
    }

    var failedAttemptOrders = 0;
    var failedAttemptCount = 0;
    final reasonCounts = <String, int>{};
    for (final order in periodOrders) {
      if (order.deliveryAttempts.isEmpty) {
        continue;
      }
      failedAttemptOrders++;
      failedAttemptCount += order.deliveryAttempts.length;
      for (final attempt in order.deliveryAttempts) {
        final reason = attempt.reason.trim().isEmpty
            ? 'No reason recorded'
            : attempt.reason.trim();
        reasonCounts[reason] = (reasonCounts[reason] ?? 0) + 1;
      }
    }
    final returnReasons =
        reasonCounts.entries
            .map(
              (entry) =>
                  ReturnReasonCount(reason: entry.key, count: entry.value),
            )
            .toList()
          ..sort((a, b) {
            final byCount = b.count.compareTo(a.count);
            return byCount != 0
                ? byCount
                : a.reason.toLowerCase().compareTo(b.reason.toLowerCase());
          });

    // Rider activity.
    final riderAttemptCounts = <String, int>{};
    for (final order in periodOrders) {
      for (final attempt in order.deliveryAttempts) {
        final riderId = attempt.riderId.trim();
        if (riderId.isNotEmpty) {
          riderAttemptCounts[riderId] = (riderAttemptCounts[riderId] ?? 0) + 1;
        }
      }
    }

    final riderAggs = <String, _RiderAgg>{};
    for (final rider in riders) {
      final uid = rider.uid.trim();
      if (uid.isEmpty) {
        continue;
      }
      riderAggs[uid] = _RiderAgg(
        uid: uid,
        name: rider.name.trim().isEmpty ? 'Unnamed rider' : rider.name.trim(),
        active: rider.active,
        isOnline: rider.isOnline,
      );
    }
    for (final order in delivered) {
      final riderId = order.riderId?.trim() ?? '';
      final agg = riderAggs[riderId];
      if (agg == null) {
        continue;
      }
      agg.delivered++;
      final distance = order.distanceKm.isFinite && order.distanceKm > 0
          ? order.distanceKm
          : 0.0;
      agg.distanceKm += distance;
      final assignedAt = order.assignedAt;
      final deliveredAt = order.deliveredAt;
      if (assignedAt != null && deliveredAt != null) {
        final seconds = deliveredAt.difference(assignedAt).inSeconds;
        if (seconds >= 0) {
          agg.deliverySeconds.add(seconds);
        }
      }
    }
    for (final order in orders) {
      if (order.status != OrderStatuses.assigned) {
        continue;
      }
      final riderId = order.riderId?.trim() ?? '';
      final agg = riderAggs[riderId];
      if (agg != null) {
        agg.activeDeliveries++;
      }
    }
    final riderPerformance =
        riderAggs.values
            .map(
              (agg) => RiderPerformance(
                uid: agg.uid,
                name: agg.name,
                active: agg.active,
                isOnline: agg.isOnline,
                delivered: agg.delivered,
                activeDeliveries: agg.activeDeliveries,
                failedAttempts: riderAttemptCounts[agg.uid] ?? 0,
                distanceKm: agg.distanceKm,
                averageDeliveryTime: _averageDuration(agg.deliverySeconds),
              ),
            )
            .toList()
          ..sort((a, b) {
            final byDelivered = b.delivered.compareTo(a.delivered);
            if (byDelivered != 0) {
              return byDelivered;
            }
            final byFailed = a.failedAttempts.compareTo(b.failedAttempts);
            return byFailed != 0
                ? byFailed
                : a.name.toLowerCase().compareTo(b.name.toLowerCase());
          });

    // Live operations (current snapshot, not restricted by the period).
    // Orders with 5+ failed attempts can no longer be claimed by riders.
    final liveUnassigned = orders
        .where(
          (order) => order.canBeClaimed && order.deliveryAttempts.length < 5,
        )
        .toList(growable: false);
    Duration? oldestUnassignedAge;
    for (final order in liveUnassigned) {
      final created = order.createdAt?.toLocal();
      if (created == null) {
        continue;
      }
      final age = generatedAt.difference(created);
      if (age.isNegative) {
        continue;
      }
      if (oldestUnassignedAge == null || age > oldestUnassignedAge) {
        oldestUnassignedAge = age;
      }
    }
    final liveOnlineRiders = riders
        .where((rider) => rider.active && rider.isOnline)
        .length;
    final liveActiveRiders = riders.where((rider) => rider.active).length;
    final liveAssignedOrders = orders
        .where((order) => order.status == OrderStatuses.assigned)
        .length;

    // Complaints.
    final periodComplaints = complaints
        .where((complaint) => inPeriod(complaint.createdAt))
        .toList(growable: false);
    final unresolvedComplaints = complaints
        .where((complaint) => !complaint.resolved)
        .length;
    var resolvedComplaintsInPeriod = 0;
    final resolutionSeconds = <int>[];
    for (final complaint in periodComplaints) {
      if (!complaint.resolved) {
        continue;
      }
      resolvedComplaintsInPeriod++;
      final created = complaint.createdAt;
      final resolvedAt = complaint.resolvedAt;
      if (created != null && resolvedAt != null) {
        final seconds = resolvedAt.difference(created).inSeconds;
        if (seconds >= 0) {
          resolutionSeconds.add(seconds);
        }
      }
    }
    final complaintsPer100Delivered = delivered.isEmpty
        ? 0.0
        : (periodComplaints.length / delivered.length) * 100;

    final deliveredCount = delivered.length;
    final placedCount = periodOrders.length;
    final cancelledCount = cancelled.length;

    return AdminAnalytics(
      period: period,
      generatedAt: generatedAt,
      ordersPlaced: placedCount,
      deliveredOrders: deliveredCount,
      cancelledOrders: cancelledCount,
      pendingOrders: pending.length,
      assignedOrders: assigned.length,
      deliveredOrderValue: deliveredOrderValue,
      deliveryFees: deliveryFees,
      averageOrderValue: averageOrderValue,
      completionRate: placedCount == 0 ? 0 : deliveredCount / placedCount,
      cancellationRate: placedCount == 0 ? 0 : cancelledCount / placedCount,
      averageLineCount: averageLineCount,
      averageWeightKg: averageWeightKg,
      totalUnitsSold: totalUnitsSold,
      topProducts: topProducts,
      topCategories: topCategories,
      topCustomers: topCustomers,
      uniqueCustomers: uniqueCustomers,
      newCustomers: newCustomers,
      returningCustomers: returningCustomers,
      repeatCustomers: repeatCustomers,
      repeatPurchaseRate: uniqueCustomers == 0
          ? 0
          : repeatCustomers / uniqueCustomers,
      averageOrdersPerCustomer: uniqueCustomers == 0
          ? 0
          : totalCustomerOrders / uniqueCustomers,
      averageSpendPerCustomer: uniqueCustomers == 0
          ? 0
          : totalCustomerSpend / uniqueCustomers,
      averageTimeToAssignment: _averageDuration(assignmentSeconds),
      medianTimeToAssignment: _medianDuration(assignmentSeconds),
      averageDeliveryTime: _averageDuration(riderSeconds),
      medianDeliveryTime: _medianDuration(riderSeconds),
      averageEndToEndTime: _averageDuration(endToEndSeconds),
      medianEndToEndTime: _medianDuration(endToEndSeconds),
      totalDeliveredDistanceKm: totalDistanceKm,
      averageDeliveredDistanceKm: deliveredCount == 0
          ? 0
          : totalDistanceKm / deliveredCount,
      distanceBands: [
        DistanceBandCount(label: 'Under 3 km', orders: under3Km),
        DistanceBandCount(label: '3–6 km', orders: between3And6Km),
        DistanceBandCount(label: 'Over 6 km', orders: over6Km),
      ],
      failedAttemptOrders: failedAttemptOrders,
      failedAttemptCount: failedAttemptCount,
      returnReasons: returnReasons,
      riders: riderPerformance,
      liveOnlineRiders: liveOnlineRiders,
      liveActiveRiders: liveActiveRiders,
      liveApprovedRiders: riders.length,
      liveUnassignedOrders: liveUnassigned.length,
      oldestUnassignedAge: oldestUnassignedAge,
      liveAssignedOrders: liveAssignedOrders,
      complaintsInPeriod: periodComplaints.length,
      unresolvedComplaints: unresolvedComplaints,
      resolvedComplaintsInPeriod: resolvedComplaintsInPeriod,
      averageResolutionTime: _averageDuration(resolutionSeconds),
      complaintsPer100Delivered: complaintsPer100Delivered,
      missingCreatedAtOrders: orders
          .where((order) => order.createdAt == null)
          .length,
    );
  }

  static Duration? _averageDuration(List<int> seconds) {
    if (seconds.isEmpty) {
      return null;
    }
    final total = seconds.fold<int>(0, (sum, value) => sum + value);
    return Duration(seconds: (total / seconds.length).round());
  }

  static Duration? _medianDuration(List<int> seconds) {
    if (seconds.isEmpty) {
      return null;
    }
    final sorted = List<int>.of(seconds)..sort();
    final middle = sorted.length ~/ 2;
    if (sorted.length.isOdd) {
      return Duration(seconds: sorted[middle]);
    }
    return Duration(
      seconds: ((sorted[middle - 1] + sorted[middle]) / 2).round(),
    );
  }
}

class _ProductAgg {
  _ProductAgg({required this.key, required this.name});

  final String key;
  String name;
  double units = 0;
  double revenue = 0;
  int orders = 0;
}

class _CategoryAgg {
  _CategoryAgg({required this.category});

  final String category;
  double units = 0;
  double revenue = 0;
}

class _CustomerAgg {
  _CustomerAgg({required this.uid});

  final String uid;
  String name = '';
  int orders = 0;
  double spend = 0;
}

class _RiderAgg {
  _RiderAgg({
    required this.uid,
    required this.name,
    required this.active,
    required this.isOnline,
  });

  final String uid;
  final String name;
  final bool active;
  final bool isOnline;
  int delivered = 0;
  int activeDeliveries = 0;
  double distanceKm = 0;
  final List<int> deliverySeconds = [];
}
