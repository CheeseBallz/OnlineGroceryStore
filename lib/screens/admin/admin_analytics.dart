import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../models/admin_analytics.dart';
import '../../models/complaint.dart';
import '../../models/order.dart';
import '../../models/product.dart';
import '../../models/role_models.dart';
import '../../services/catalog_service.dart';
import '../../services/complaint_service.dart';
import '../../services/order_service.dart';
import '../../services/role_service.dart';
import '../../theme/app_colors.dart';
import '../../utils/formatters.dart';
import '../../widgets/app_card.dart';
import '../../widgets/gradient_app_bar.dart';
import '../../widgets/motion.dart';
import '../../widgets/rider_availability_badge.dart';
import '../../widgets/skeletons.dart';
import '../../widgets/state_views.dart';

/// Admin-only store, shopping, delivery, rider and customer analytics derived
/// from the existing orders, catalog, riders and complaints streams.
class AdminAnalyticsScreen extends StatefulWidget {
  const AdminAnalyticsScreen({super.key});

  @override
  State<AdminAnalyticsScreen> createState() => _AdminAnalyticsScreenState();
}

class _AdminAnalyticsScreenState extends State<AdminAnalyticsScreen> {
  // Cached Firestore streams shared across period switches and tabs.
  late final Stream<List<Order>> _ordersStream;
  late final Stream<List<Product>> _productsStream;
  late final Stream<List<RiderApplication>> _ridersStream;
  late final Stream<List<Complaint>> _complaintsStream;
  AnalyticsPeriod _period = AnalyticsPeriod.last7Days;

  @override
  void initState() {
    super.initState();
    _ordersStream = context.read<OrderService>().watchAllOrders();
    _productsStream = context.read<CatalogService>().watchAllProducts();
    _ridersStream = context.read<RoleService>().watchApprovedRiders();
    _complaintsStream = context.read<ComplaintService>().watchAllComplaints();
  }

  bool _isLoading(AsyncSnapshot<dynamic> snapshot) {
    return snapshot.connectionState == ConnectionState.waiting &&
        !snapshot.hasData;
  }

  bool _hasFailed(AsyncSnapshot<dynamic> snapshot) {
    return snapshot.hasError && !snapshot.hasData;
  }

  @override
  Widget build(BuildContext context) {
    return DefaultTabController(
      length: 4,
      child: Scaffold(
        backgroundColor: AppColors.background,
        appBar: GradientAppBar(
          title: 'Analytics',
          subtitle: 'Period: ${_period.label}',
          actions: [
            PopupMenuButton<AnalyticsPeriod>(
              key: const ValueKey('analytics-period-menu'),
              tooltip: 'Select analytics period',
              icon: const Icon(Icons.menu_rounded),
              iconColor: Colors.white,
              position: PopupMenuPosition.under,
              offset: const Offset(0, 4),
              color: Colors.white,
              surfaceTintColor: Colors.transparent,
              elevation: 8,
              constraints: const BoxConstraints(minWidth: 188),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16),
              ),
              popUpAnimationStyle: const AnimationStyle(
                duration: Duration(milliseconds: 50),
                reverseDuration: Duration(milliseconds: 50),
              ),
              initialValue: _period,
              onSelected: (value) {
                if (value == _period) {
                  return;
                }
                setState(() {
                  _period = value;
                });
              },
              itemBuilder: (context) {
                final textTheme = Theme.of(context).textTheme;
                return [
                  for (final period in AnalyticsPeriod.values)
                    PopupMenuItem<AnalyticsPeriod>(
                      value: period,
                      height: 44,
                      padding: const EdgeInsets.symmetric(horizontal: 14),
                      child: Row(
                        children: [
                          Icon(
                            period == _period
                                ? Icons.check_circle_rounded
                                : Icons.circle_outlined,
                            size: 18,
                            color: period == _period
                                ? AppColors.leaf
                                : AppColors.textHint,
                          ),
                          const SizedBox(width: 10),
                          Text(
                            period.label,
                            style: textTheme.bodyMedium?.copyWith(
                              fontSize: 13.5,
                              fontWeight: period == _period
                                  ? FontWeight.w600
                                  : FontWeight.w500,
                              color: AppColors.charcoal,
                            ),
                          ),
                        ],
                      ),
                    ),
                ];
              },
            ),
          ],
        ),
        body: SafeArea(
          top: false,
          child: Column(
            children: [
              const Padding(
                padding: EdgeInsets.fromLTRB(16, 12, 16, 0),
                child: _AnalyticsFloatingTabs(),
              ),
              Expanded(child: _buildData()),
            ],
          ),
        ),
      ),
    );
  }

  /// Combines the four admin streams and computes metrics for the active period.
  Widget _buildData() {
    return StreamBuilder<List<Order>>(
      stream: _ordersStream,
      builder: (context, ordersSnapshot) {
        if (_isLoading(ordersSnapshot)) {
          return const ListSkeleton(itemCount: 4, itemHeight: 140);
        }
        if (_hasFailed(ordersSnapshot)) {
          return const _AnalyticsError();
        }
        return StreamBuilder<List<Product>>(
          stream: _productsStream,
          builder: (context, productsSnapshot) {
            if (_isLoading(productsSnapshot)) {
              return const ListSkeleton(itemCount: 4, itemHeight: 140);
            }
            if (_hasFailed(productsSnapshot)) {
              return const _AnalyticsError();
            }
            return StreamBuilder<List<RiderApplication>>(
              stream: _ridersStream,
              builder: (context, ridersSnapshot) {
                if (_isLoading(ridersSnapshot)) {
                  return const ListSkeleton(itemCount: 4, itemHeight: 140);
                }
                if (_hasFailed(ridersSnapshot)) {
                  return const _AnalyticsError();
                }
                return StreamBuilder<List<Complaint>>(
                  stream: _complaintsStream,
                  builder: (context, complaintsSnapshot) {
                    if (_isLoading(complaintsSnapshot)) {
                      return const ListSkeleton(itemCount: 4, itemHeight: 140);
                    }
                    if (_hasFailed(complaintsSnapshot)) {
                      return const _AnalyticsError();
                    }
                    final analytics = AdminAnalytics.fromData(
                      orders: ordersSnapshot.data ?? const <Order>[],
                      products: productsSnapshot.data ?? const <Product>[],
                      riders: ridersSnapshot.data ?? const <RiderApplication>[],
                      complaints:
                          complaintsSnapshot.data ?? const <Complaint>[],
                      period: _period,
                    );
                    return TabBarView(
                      children: [
                        _OverviewTab(analytics: analytics),
                        _SalesTab(analytics: analytics),
                        _DeliveriesTab(analytics: analytics),
                        _CustomersTab(analytics: analytics),
                      ],
                    );
                  },
                );
              },
            );
          },
        );
      },
    );
  }
}

class _AnalyticsFloatingTabs extends StatelessWidget {
  const _AnalyticsFloatingTabs();

  static const _labels = <String>[
    'Overview',
    'Sales',
    'Deliveries',
    'Customers',
  ];

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return Container(
      key: const ValueKey('analytics-floating-tabs'),
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: AppColors.border, width: 1.2),
        boxShadow: const [
          BoxShadow(
            color: Color(0x140B1F10),
            blurRadius: 16,
            offset: Offset(0, 6),
          ),
        ],
      ),
      child: TabBar(
        labelColor: Colors.white,
        unselectedLabelColor: AppColors.charcoal.withValues(alpha: 0.72),
        labelStyle: textTheme.labelLarge?.copyWith(
          fontSize: 13,
          fontWeight: FontWeight.w600,
          letterSpacing: 0,
        ),
        unselectedLabelStyle: textTheme.labelLarge?.copyWith(
          fontSize: 13,
          fontWeight: FontWeight.w500,
          letterSpacing: 0,
        ),
        labelPadding: const EdgeInsets.symmetric(horizontal: 4),
        indicatorSize: TabBarIndicatorSize.tab,
        dividerColor: Colors.transparent,
        overlayColor: const WidgetStatePropertyAll(Colors.transparent),
        splashBorderRadius: BorderRadius.circular(999),
        indicator: BoxDecoration(
          gradient: AppColors.ctaGradient,
          borderRadius: BorderRadius.circular(999),
          boxShadow: const [
            BoxShadow(
              color: Color(0x332E8B2A),
              blurRadius: 10,
              offset: Offset(0, 3),
            ),
          ],
        ),
        tabs: [
          for (final label in _labels)
            Tab(
              height: 42,
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(label, maxLines: 1, softWrap: false),
              ),
            ),
        ],
      ),
    );
  }
}

class _AnalyticsError extends StatelessWidget {
  const _AnalyticsError();

  @override
  Widget build(BuildContext context) {
    return const AppErrorState(
      message: 'Could not load analytics. Check your connection.',
    );
  }
}

/// ListView that staggers each analytics row in 25ms apart using
/// [MotionReveal], replaying whenever its tab is opened or the period changes.
class _StaggeredAnalyticsList extends StatefulWidget {
  const _StaggeredAnalyticsList({
    required this.storageKey,
    required this.tabIndex,
    required this.period,
    required this.children,
  });

  final PageStorageKey<String> storageKey;
  final int tabIndex;
  final AnalyticsPeriod period;
  final List<Widget> children;

  @override
  State<_StaggeredAnalyticsList> createState() =>
      _StaggeredAnalyticsListState();
}

class _StaggeredAnalyticsListState extends State<_StaggeredAnalyticsList>
    with SingleTickerProviderStateMixin {
  static const int _staggerMs = 25;
  static const int _rowDurationMs = 340;

  late final AnimationController _controller;
  TabController? _tabController;
  Animation<double>? _tabAnimation;
  bool _playedForVisit = false;

  int get _totalDurationMs {
    final count = widget.children.length;
    if (count <= 1) {
      return _rowDurationMs;
    }
    return _rowDurationMs + (count - 1) * _staggerMs;
  }

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: Duration(milliseconds: _totalDurationMs),
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final controller = DefaultTabController.maybeOf(context);
    if (!identical(controller, _tabController)) {
      _tabAnimation?.removeListener(_handleTabProgress);
      _tabController = controller;
      _tabAnimation = controller?.animation;
      _tabAnimation?.addListener(_handleTabProgress);
    }
    if (controller == null) {
      if (!_playedForVisit) {
        _playedForVisit = true;
        _play(restart: true);
      }
      return;
    }
    _handleTabProgress();
  }

  // Starts the stagger once the tab is mostly in view (avoids both a blank
  // wait after swiping and finishing the animation mid-transition), and resets
  // once the user leaves so revisiting any tab replays it cleanly.
  void _handleTabProgress() {
    final animation = _tabAnimation;
    if (animation == null || !mounted) {
      return;
    }
    final distance = (animation.value - widget.tabIndex).abs();
    if (distance < 0.35 && !_playedForVisit) {
      _playedForVisit = true;
      _play(restart: true);
    } else if (distance > 0.85 && _playedForVisit) {
      _playedForVisit = false;
    }
  }

  @override
  void didUpdateWidget(covariant _StaggeredAnalyticsList oldWidget) {
    super.didUpdateWidget(oldWidget);
    final newDuration = Duration(milliseconds: _totalDurationMs);
    if (_controller.duration != newDuration) {
      _controller.duration = newDuration;
    }
    final isVisibleTab =
        _tabAnimation == null ||
        (_tabAnimation!.value - widget.tabIndex).abs() < 0.35;
    if (oldWidget.period != widget.period && isVisibleTab) {
      _play(restart: true);
    }
  }

  void _play({bool restart = false}) {
    if (prefersReducedMotion(context)) {
      _controller.value = 1;
      return;
    }
    if (restart) {
      _controller.forward(from: 0);
    } else {
      _controller.forward();
    }
  }

  @override
  void dispose() {
    _tabAnimation?.removeListener(_handleTabProgress);
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final totalMs = _totalDurationMs.toDouble();
    final rows = widget.children;
    return ListView.separated(
      key: widget.storageKey,
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 28),
      itemCount: rows.length,
      separatorBuilder: (_, _) => const SizedBox(height: 14),
      itemBuilder: (context, index) {
        final startMs = index * _staggerMs;
        final start = (startMs / totalMs).clamp(0.0, 0.99);
        final end = ((startMs + _rowDurationMs) / totalMs).clamp(
          start + 0.01,
          1.0,
        );
        return MotionReveal(
          animation: _controller,
          start: start,
          end: end,
          offset: const Offset(0, 14),
          child: rows[index],
        );
      },
    );
  }
}

class _OverviewTab extends StatelessWidget {
  const _OverviewTab({required this.analytics});

  final AdminAnalytics analytics;

  @override
  Widget build(BuildContext context) {
    final a = analytics;

    return _StaggeredAnalyticsList(
      storageKey: const PageStorageKey<String>('analytics-overview'),
      tabIndex: 0,
      period: a.period,
      children: [
        _AnalyticsSection(
          title: 'Live operations',
          subtitle: 'Current state • ignores the selected period',
          icon: Icons.sensors_rounded,
          child: Column(
            children: [
              Row(
                children: [
                  Expanded(
                    child: _MiniStat(
                      value: '${a.liveOnlineRiders} / ${a.liveActiveRiders}',
                      label: 'Online / active riders',
                    ),
                  ),
                  Expanded(
                    child: _MiniStat(
                      value: '${a.liveUnassignedOrders}',
                      label: 'Unassigned orders',
                    ),
                  ),
                  Expanded(
                    child: _MiniStat(
                      value: '${a.unresolvedComplaints}',
                      label: 'Unresolved complaints',
                    ),
                  ),
                ],
              ),
              if (a.liveUnassignedOrders > 0) ...[
                const SizedBox(height: 12),
                _EmptyInsight(
                  'Oldest unassigned order: '
                  '${formatDurationShort(a.oldestUnassignedAge)}',
                ),
              ],
            ],
          ),
        ),
        _KpiGrid(
          items: [
            _KpiData(
              icon: Icons.payments_rounded,
              color: AppColors.success,
              value: formatMoney(a.deliveredOrderValue),
              label: 'Delivered order value',
            ),
            _KpiData(
              icon: Icons.check_circle_outline_rounded,
              color: AppColors.leaf,
              value: '${a.deliveredOrders}',
              label: 'Delivered orders',
            ),
            _KpiData(
              icon: Icons.shopping_bag_outlined,
              color: AppColors.forest,
              value: formatMoney(a.averageOrderValue),
              label: 'Avg order value',
            ),
            _KpiData(
              icon: Icons.cancel_outlined,
              color: AppColors.error,
              value: _percent(a.cancellationRate),
              label: 'Cancellation rate',
            ),
            _KpiData(
              icon: Icons.timer_outlined,
              color: AppColors.info,
              value: formatDurationShort(a.averageEndToEndTime),
              label: 'Avg delivery time',
            ),
            _KpiData(
              icon: Icons.shopping_cart_outlined,
              color: AppColors.warning,
              value: '${formatQuantity(a.averageLineCount)} lines',
              label: 'Avg lines per order',
            ),
          ],
        ),
        _AnalyticsSection(
          title: 'Order outcomes',
          subtitle: 'Orders placed in the selected period',
          icon: Icons.receipt_long_outlined,
          child: _InfoRows(
            rows: [
              _InfoRowData(label: 'Orders placed', value: '${a.ordersPlaced}'),
              _InfoRowData(label: 'Pending', value: '${a.pendingOrders}'),
              _InfoRowData(label: 'Assigned', value: '${a.assignedOrders}'),
              _InfoRowData(label: 'Delivered', value: '${a.deliveredOrders}'),
              _InfoRowData(label: 'Cancelled', value: '${a.cancelledOrders}'),
              _InfoRowData(
                label: 'Completion rate',
                value: _percent(a.completionRate),
              ),
            ],
          ),
        ),
        if (a.missingCreatedAtOrders > 0) _AnalyticsNote(analytics: a),
      ],
    );
  }
}

class _SalesTab extends StatelessWidget {
  const _SalesTab({required this.analytics});

  final AdminAnalytics analytics;

  @override
  Widget build(BuildContext context) {
    final a = analytics;
    final topProducts = a.topProducts.take(8).toList(growable: false);
    final topCategories = a.topCategories.take(8).toList(growable: false);
    final maxProductRevenue = topProducts.isEmpty
        ? 0.0
        : topProducts
              .map((product) => product.revenue)
              .reduce((a, b) => a > b ? a : b);
    final maxCategoryRevenue = topCategories.isEmpty
        ? 0.0
        : topCategories
              .map((category) => category.revenue)
              .reduce((a, b) => a > b ? a : b);

    return _StaggeredAnalyticsList(
      storageKey: const PageStorageKey<String>('analytics-sales'),
      tabIndex: 1,
      period: a.period,
      children: [
        _KpiGrid(
          items: [
            _KpiData(
              icon: Icons.shopping_basket_outlined,
              color: AppColors.leaf,
              value: formatQuantity(a.totalUnitsSold),
              label: 'Units sold',
            ),
            _KpiData(
              icon: Icons.monitor_weight_outlined,
              color: AppColors.info,
              value: '${formatQuantity(a.averageWeightKg)} kg',
              label: 'Avg order weight',
            ),
            _KpiData(
              icon: Icons.local_shipping_outlined,
              color: AppColors.forest,
              value: formatMoney(a.deliveryFees),
              label: 'Customer delivery fees',
            ),
            _KpiData(
              icon: Icons.receipt_long_outlined,
              color: AppColors.warning,
              value: formatMoney(a.averageDeliveryFee),
              label: 'Avg fee / delivered order',
            ),
          ],
        ),
        _AnalyticsSection(
          title: 'Top products',
          subtitle: 'Delivered orders in the selected period',
          icon: Icons.leaderboard_outlined,
          child: topProducts.isEmpty
              ? const _EmptyInsight('No delivered orders in this period yet.')
              : Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    _BarBreakdown(
                      items: [
                        for (final product in topProducts)
                          _BarItem(
                            label:
                                '${product.name} • '
                                '${formatQuantity(product.units)} units',
                            valueLabel: formatMoney(product.revenue),
                            fraction: _ratio(
                              product.revenue,
                              maxProductRevenue,
                            ),
                            color: AppColors.leaf,
                          ),
                      ],
                    ),
                    if (a.topProducts.length > topProducts.length) ...[
                      const SizedBox(height: 10),
                      Text(
                        'Showing top ${topProducts.length} of '
                        '${a.topProducts.length} products.',
                        style: Theme.of(context).textTheme.bodySmall
                            ?.copyWith(fontSize: 11, color: AppColors.textHint),
                      ),
                    ],
                  ],
                ),
        ),
        _AnalyticsSection(
          title: 'Category sales',
          subtitle: 'Approximate: joined to current catalog categories',
          icon: Icons.category_outlined,
          child: topCategories.isEmpty
              ? const _EmptyInsight('No delivered items in this period yet.')
              : _BarBreakdown(
                  items: [
                    for (final category in topCategories)
                      _BarItem(
                        label:
                            '${category.category} • '
                            '${formatQuantity(category.units)} units',
                        valueLabel: formatMoney(category.revenue),
                        fraction: _ratio(category.revenue, maxCategoryRevenue),
                        color: AppColors.forest,
                      ),
                  ],
                ),
        ),
        if (a.missingCreatedAtOrders > 0) _AnalyticsNote(analytics: a),
      ],
    );
  }
}

class _DeliveriesTab extends StatelessWidget {
  const _DeliveriesTab({required this.analytics});

  final AdminAnalytics analytics;

  @override
  Widget build(BuildContext context) {
    final a = analytics;
    final maxReason = a.returnReasons.isEmpty
        ? 0
        : a.returnReasons
              .map((reason) => reason.count)
              .reduce((a, b) => a > b ? a : b);

    return _StaggeredAnalyticsList(
      storageKey: const PageStorageKey<String>('analytics-deliveries'),
      tabIndex: 2,
      period: a.period,
      children: [
        _KpiGrid(
          items: [
            _KpiData(
              icon: Icons.assignment_ind_outlined,
              color: AppColors.info,
              value: formatDurationShort(a.averageTimeToAssignment),
              label: 'Avg time to assign',
            ),
            _KpiData(
              icon: Icons.delivery_dining_rounded,
              color: AppColors.leaf,
              value: formatDurationShort(a.averageDeliveryTime),
              label: 'Avg rider delivery time',
            ),
            _KpiData(
              icon: Icons.timer_outlined,
              color: AppColors.forest,
              value: formatDurationShort(a.averageEndToEndTime),
              label: 'Avg total delivery time',
            ),
            _KpiData(
              icon: Icons.route_rounded,
              color: AppColors.warning,
              value: formatDistance(a.averageDeliveredDistanceKm),
              label: 'Avg delivery distance',
            ),
            _KpiData(
              icon: Icons.map_outlined,
              color: AppColors.info,
              value: formatDistance(a.totalDeliveredDistanceKm),
              label: 'Distance covered',
            ),
            _KpiData(
              icon: Icons.error_outline_rounded,
              color: AppColors.error,
              value: '${a.failedAttemptCount}',
              label: 'Failed attempts',
            ),
          ],
        ),
        _AnalyticsSection(
          title: 'Timing and fees',
          subtitle: 'Delivered orders in the selected period',
          icon: Icons.timelapse_rounded,
          child: _InfoRows(
            rows: [
              _InfoRowData(
                label: 'Median total delivery time',
                value: formatDurationShort(a.medianEndToEndTime),
              ),
              _InfoRowData(
                label: 'Avg customer delivery fee',
                value: formatMoney(a.averageDeliveryFee),
              ),
            ],
          ),
        ),
        _AnalyticsSection(
          title: 'Return reasons',
          subtitle: 'Failed delivery attempts in the selected period',
          icon: Icons.assignment_return_outlined,
          child: a.returnReasons.isEmpty
              ? const _EmptyInsight(
                  'No failed delivery attempts in this period.',
                )
              : _BarBreakdown(
                  items: [
                    for (final reason in a.returnReasons)
                      _BarItem(
                        label: reason.reason,
                        valueLabel: _plural(reason.count, 'attempt'),
                        fraction: reason.count / maxReason,
                        color: AppColors.warning,
                      ),
                  ],
                ),
        ),
        _AnalyticsSection(
          title: 'Distance mix',
          subtitle: 'Delivered orders by stored delivery distance',
          icon: Icons.straighten_rounded,
          child: a.deliveredOrders == 0
              ? const _EmptyInsight('No delivered orders in this period yet.')
              : _BarBreakdown(
                  items: [
                    for (final band in a.distanceBands)
                      _BarItem(
                        label: band.label,
                        valueLabel: _plural(band.orders, 'order'),
                        fraction: band.orders / a.deliveredOrders,
                        color: AppColors.forest,
                      ),
                  ],
                ),
        ),
        _AnalyticsSection(
          title: 'Live backlog',
          subtitle: 'Current delivery queue • ignores the selected period',
          icon: Icons.pending_actions_rounded,
          child: _InfoRows(
            rows: [
              _InfoRowData(
                label: 'Unassigned orders',
                value: '${a.liveUnassignedOrders}',
              ),
              _InfoRowData(
                label: 'Oldest unassigned order',
                value: a.liveUnassignedOrders == 0
                    ? '—'
                    : formatDurationShort(a.oldestUnassignedAge),
              ),
              _InfoRowData(
                label: 'Active assigned orders',
                value: '${a.liveAssignedOrders}',
              ),
              _InfoRowData(
                label: 'Online / active riders',
                value: '${a.liveOnlineRiders} / ${a.liveActiveRiders}',
              ),
            ],
          ),
        ),
        _AnalyticsSection(
          title: 'Rider activity',
          subtitle: 'Selected period activity plus live availability',
          icon: Icons.delivery_dining_rounded,
          child: a.riders.isEmpty
              ? const _EmptyInsight('No approved riders yet.')
              : Column(
                  children: [
                    for (var index = 0; index < a.riders.length; index++) ...[
                      _RiderPerformanceRow(rider: a.riders[index]),
                      if (index != a.riders.length - 1)
                        const Divider(height: 1),
                    ],
                  ],
                ),
        ),
        if (a.missingCreatedAtOrders > 0) _AnalyticsNote(analytics: a),
      ],
    );
  }
}

class _CustomersTab extends StatelessWidget {
  const _CustomersTab({required this.analytics});

  final AdminAnalytics analytics;

  @override
  Widget build(BuildContext context) {
    final a = analytics;
    final topCustomers = a.topCustomers.take(8).toList(growable: false);
    final maxSpend = topCustomers.isEmpty
        ? 0.0
        : topCustomers
              .map((customer) => customer.spend)
              .reduce((a, b) => a > b ? a : b);

    return _StaggeredAnalyticsList(
      storageKey: const PageStorageKey<String>('analytics-customers'),
      tabIndex: 3,
      period: a.period,
      children: [
        _KpiGrid(
          items: [
            _KpiData(
              icon: Icons.people_outline_rounded,
              color: AppColors.leaf,
              value: '${a.uniqueCustomers}',
              label: 'Ordering customers',
            ),
            _KpiData(
              icon: Icons.person_add_alt_1_rounded,
              color: AppColors.info,
              value: '${a.newCustomers}',
              label: 'New customers',
            ),
            _KpiData(
              icon: Icons.replay_rounded,
              color: AppColors.forest,
              value: '${a.returningCustomers}',
              label: 'Returning customers',
            ),
            _KpiData(
              icon: Icons.repeat_rounded,
              color: AppColors.success,
              value: _percent(a.repeatPurchaseRate),
              label: 'Repeat purchase rate',
            ),
            _KpiData(
              icon: Icons.receipt_long_outlined,
              color: AppColors.warning,
              value: a.averageOrdersPerCustomer.toStringAsFixed(1),
              label: 'Orders per customer',
            ),
            _KpiData(
              icon: Icons.account_balance_wallet_outlined,
              color: AppColors.forest,
              value: formatMoney(a.averageSpendPerCustomer),
              label: 'Avg customer spend',
            ),
          ],
        ),
        _AnalyticsSection(
          title: 'Top customers',
          subtitle: 'Delivered spend in the selected period',
          icon: Icons.workspace_premium_outlined,
          child: topCustomers.isEmpty
              ? const _EmptyInsight(
                  'No delivered orders from customers in this period yet.',
                )
              : Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    _BarBreakdown(
                      items: [
                        for (final customer in topCustomers)
                          _BarItem(
                            label:
                                '${_customerLabel(customer)} • '
                                '${_plural(customer.orders, 'order')}',
                            valueLabel: formatMoney(customer.spend),
                            fraction: _ratio(customer.spend, maxSpend),
                            color: AppColors.forest,
                          ),
                      ],
                    ),
                    if (a.topCustomers.length > topCustomers.length) ...[
                      const SizedBox(height: 10),
                      Text(
                        'Showing top ${topCustomers.length} of '
                        '${a.topCustomers.length} customers.',
                        style: Theme.of(context).textTheme.bodySmall
                            ?.copyWith(fontSize: 11, color: AppColors.textHint),
                      ),
                    ],
                  ],
                ),
        ),
        _AnalyticsSection(
          title: 'Customer support',
          subtitle: 'Complaints in the selected period • unresolved is live',
          icon: Icons.support_agent_rounded,
          child: _InfoRows(
            rows: [
              _InfoRowData(
                label: 'Complaints submitted',
                value: '${a.complaintsInPeriod}',
              ),
              _InfoRowData(
                label: 'Resolved (selected period)',
                value: '${a.resolvedComplaintsInPeriod}',
              ),
              _InfoRowData(
                label: 'Unresolved complaints',
                value: '${a.unresolvedComplaints}',
              ),
              _InfoRowData(
                label: 'Avg resolution time',
                value: formatDurationShort(a.averageResolutionTime),
              ),
              _InfoRowData(
                label: 'Complaints per 100 delivered',
                value: a.deliveredOrders == 0
                    ? '—'
                    : a.complaintsPer100Delivered.toStringAsFixed(1),
              ),
            ],
          ),
        ),
        if (a.missingCreatedAtOrders > 0) _AnalyticsNote(analytics: a),
      ],
    );
  }
}

class _KpiData {
  const _KpiData({
    required this.icon,
    required this.color,
    required this.value,
    required this.label,
  });

  final IconData icon;
  final Color color;
  final String value;
  final String label;
}

class _KpiGrid extends StatelessWidget {
  const _KpiGrid({required this.items});

  final List<_KpiData> items;

  @override
  Widget build(BuildContext context) {
    return GridView.builder(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      padding: EdgeInsets.zero,
      itemCount: items.length,
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 2,
        mainAxisSpacing: 10,
        crossAxisSpacing: 10,
        mainAxisExtent: 126,
      ),
      itemBuilder: (context, index) => _KpiCard(data: items[index]),
    );
  }
}

class _KpiCard extends StatelessWidget {
  const _KpiCard({required this.data});

  final _KpiData data;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return AppCard(
      padding: const EdgeInsets.all(13),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 32,
            height: 32,
            decoration: BoxDecoration(
              color: data.color.withValues(alpha: 0.12),
              shape: BoxShape.circle,
            ),
            child: Icon(data.icon, size: 16, color: data.color),
          ),
          const Spacer(),
          SizedBox(
            width: double.infinity,
            child: FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: Text(
                data.value,
                maxLines: 1,
                style: textTheme.titleMedium?.copyWith(
                  fontSize: 18,
                  fontWeight: FontWeight.w700,
                  color: AppColors.charcoal,
                ),
              ),
            ),
          ),
          const SizedBox(height: 2),
          Text(
            data.label,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: textTheme.bodySmall?.copyWith(
              fontSize: 11.5,
              height: 1.25,
              color: AppColors.textSecondary,
            ),
          ),
        ],
      ),
    );
  }
}

class _AnalyticsSection extends StatelessWidget {
  const _AnalyticsSection({
    required this.title,
    this.subtitle,
    required this.icon,
    required this.child,
  });

  final String title;
  final String? subtitle;
  final IconData icon;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return AppCard(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 34,
                height: 34,
                decoration: const BoxDecoration(
                  color: AppColors.mint,
                  shape: BoxShape.circle,
                ),
                child: Icon(icon, size: 18, color: AppColors.forest),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: textTheme.titleSmall?.copyWith(
                        fontSize: 14.5,
                        fontWeight: FontWeight.w600,
                        color: AppColors.charcoal,
                      ),
                    ),
                    if (subtitle != null && subtitle!.isNotEmpty) ...[
                      const SizedBox(height: 2),
                      Text(
                        subtitle!,
                        style: textTheme.bodySmall?.copyWith(
                          fontSize: 11.5,
                          height: 1.3,
                          color: AppColors.textSecondary,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          child,
        ],
      ),
    );
  }
}

class _MiniStat extends StatelessWidget {
  const _MiniStat({required this.value, required this.label});

  final String value;
  final String label;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return Column(
      children: [
        FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(
            value,
            maxLines: 1,
            style: textTheme.titleMedium?.copyWith(
              fontSize: 17,
              fontWeight: FontWeight.w700,
              color: AppColors.forestDark,
            ),
          ),
        ),
        const SizedBox(height: 3),
        Text(
          label,
          textAlign: TextAlign.center,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          style: textTheme.bodySmall?.copyWith(
            fontSize: 10.5,
            height: 1.2,
            color: AppColors.textSecondary,
          ),
        ),
      ],
    );
  }
}

class _EmptyInsight extends StatelessWidget {
  const _EmptyInsight(this.message);

  final String message;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppColors.fieldFill,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Text(
        message,
        textAlign: TextAlign.center,
        style: Theme.of(context).textTheme.bodySmall?.copyWith(
          fontSize: 12,
          height: 1.35,
          color: AppColors.textSecondary,
        ),
      ),
    );
  }
}

class _BarItem {
  const _BarItem({
    required this.label,
    required this.valueLabel,
    required this.fraction,
    required this.color,
  });

  final String label;
  final String valueLabel;
  final double fraction;
  final Color color;
}

class _BarBreakdown extends StatelessWidget {
  const _BarBreakdown({required this.items});

  final List<_BarItem> items;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (var index = 0; index < items.length; index++)
          Padding(
            padding: EdgeInsets.only(
              bottom: index == items.length - 1 ? 0 : 12,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: Text(
                        items[index].label,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: textTheme.bodySmall?.copyWith(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w500,
                          height: 1.25,
                          color: AppColors.charcoal,
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Text(
                      items[index].valueLabel,
                      style: textTheme.bodySmall?.copyWith(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: AppColors.forestDark,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                ClipRRect(
                  borderRadius: BorderRadius.circular(999),
                  child: LinearProgressIndicator(
                    value: _clampFraction(items[index].fraction),
                    minHeight: 7,
                    backgroundColor: AppColors.fieldFill,
                    color: items[index].color,
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }
}

class _InfoRowData {
  const _InfoRowData({required this.label, required this.value});

  final String label;
  final String value;
}

class _InfoRows extends StatelessWidget {
  const _InfoRows({required this.rows});

  final List<_InfoRowData> rows;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return Column(
      children: [
        for (var index = 0; index < rows.length; index++) ...[
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 7),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Text(
                    rows[index].label,
                    style: textTheme.bodySmall?.copyWith(
                      fontSize: 12.5,
                      color: AppColors.textSecondary,
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Flexible(
                  child: Text(
                    rows[index].value,
                    textAlign: TextAlign.right,
                    style: textTheme.bodySmall?.copyWith(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w600,
                      color: AppColors.charcoal,
                    ),
                  ),
                ),
              ],
            ),
          ),
          if (index != rows.length - 1) const Divider(height: 1),
        ],
      ],
    );
  }
}

class _RiderPerformanceRow extends StatelessWidget {
  const _RiderPerformanceRow({required this.rider});

  final RiderPerformance rider;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 10),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 36,
            height: 36,
            decoration: const BoxDecoration(
              color: AppColors.mint,
              shape: BoxShape.circle,
            ),
            child: const Icon(
              Icons.delivery_dining_rounded,
              size: 18,
              color: AppColors.forest,
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Flexible(
                      child: Text(
                        rider.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: textTheme.titleSmall?.copyWith(
                          fontSize: 13.5,
                          fontWeight: FontWeight.w600,
                          color: AppColors.charcoal,
                        ),
                      ),
                    ),
                    const SizedBox(width: 6),
                    RiderAvailabilityBadge(
                      active: rider.active,
                      isOnline: rider.isOnline,
                      compact: true,
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                Text(
                  '${_plural(rider.delivered, 'delivered')} • '
                  '${rider.activeDeliveries} active now',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: textTheme.bodySmall?.copyWith(
                    fontSize: 11.5,
                    color: AppColors.textSecondary,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  '${_plural(rider.failedAttempts, 'failed attempt')} • '
                  '${formatDistance(rider.distanceKm)}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: textTheme.bodySmall?.copyWith(
                    fontSize: 11.5,
                    color: AppColors.textSecondary,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(
                formatDurationShort(rider.averageDeliveryTime),
                style: textTheme.titleSmall?.copyWith(
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                  color: AppColors.forestDark,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                'Avg time',
                style: textTheme.bodySmall?.copyWith(
                  fontSize: 10.5,
                  color: AppColors.textHint,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _AnalyticsNote extends StatelessWidget {
  const _AnalyticsNote({required this.analytics});

  final AdminAnalytics analytics;

  @override
  Widget build(BuildContext context) {
    final missing = analytics.missingCreatedAtOrders;
    if (missing <= 0) {
      return const SizedBox.shrink();
    }
    return Text(
      '$missing order${missing == 1 ? '' : 's'} '
      '${missing == 1 ? 'has' : 'have'} no creation timestamp and '
      '${missing == 1 ? 'is' : 'are'} excluded from date-filtered views.',
      style: Theme.of(context).textTheme.bodySmall?.copyWith(
        fontSize: 11,
        height: 1.4,
        color: AppColors.textHint,
      ),
    );
  }
}

String _percent(double fraction) => '${(fraction * 100).toStringAsFixed(1)}%';

String _plural(int count, String noun) {
  return '$count $noun${count == 1 ? '' : 's'}';
}

String _customerLabel(CustomerSpend customer) {
  final name = customer.name.trim();
  if (name.isNotEmpty) {
    return name;
  }
  final uid = customer.uid.trim();
  if (uid.isEmpty) {
    return 'Unknown customer';
  }
  final short = uid.length <= 8 ? uid : '${uid.substring(0, 8)}…';
  return 'Customer $short';
}

double _ratio(double value, double max) {
  if (!value.isFinite || !max.isFinite || max <= 0) {
    return 0;
  }
  return _clampFraction(value / max);
}

double _clampFraction(double value) {
  if (!value.isFinite) {
    return 0;
  }
  return value.clamp(0.0, 1.0).toDouble();
}
