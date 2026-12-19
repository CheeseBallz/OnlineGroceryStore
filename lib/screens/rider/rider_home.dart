import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../models/order.dart';
import '../../models/role_models.dart';
import '../../models/rider_stats.dart';
import '../../providers/auth_provider.dart';
import '../../services/order_service.dart';
import '../../services/role_service.dart';
import '../../theme/app_colors.dart';
import '../../utils/formatters.dart';
import '../../widgets/app_card.dart';
import '../../widgets/gradient_app_bar.dart';
import '../../widgets/order_details.dart';
import '../../widgets/skeletons.dart';
import '../../widgets/state_views.dart';
import 'rider_order_detail.dart';
import 'rider_profile_tab.dart';

class RiderHomeScreen extends StatelessWidget {
  const RiderHomeScreen({super.key});

  Future<void> _logout(BuildContext context, String? uid) async {
    final auth = context.read<AuthProvider>();
    final roleService = context.read<RoleService>();
    if (uid != null) {
      try {
        await roleService
            .setRiderOnline(uid: uid, online: false)
            .timeout(const Duration(seconds: 5));
      } catch (_) {
        // Signing out must still work if clearing availability fails.
      }
    }
    final success = await auth.logout();
    if (!context.mounted || success) {
      return;
    }
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(auth.errorMessage ?? 'Could not sign out.')),
    );
  }

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthProvider>();
    final uid = auth.user?.uid;
    final textTheme = Theme.of(context).textTheme;
    return DefaultTabController(
      length: 3,
      child: Scaffold(
        backgroundColor: AppColors.background,
        appBar: GradientAppBar(
          title: 'Rider panel',
          actions: [
            IconButton(
              tooltip: 'Logout',
              onPressed: auth.isBusy ? null : () => _logout(context, uid),
              icon: const Icon(Icons.logout_rounded, color: Colors.white),
            ),
          ],
          bottom: TabBar(
            labelColor: Colors.white,
            unselectedLabelColor: Colors.white.withValues(alpha: 0.76),
            indicatorColor: AppColors.limeBright,
            indicatorWeight: 3,
            dividerColor: Colors.transparent,
            labelStyle: textTheme.labelLarge?.copyWith(
              fontWeight: FontWeight.w600,
              letterSpacing: 0.1,
            ),
            unselectedLabelStyle: textTheme.labelLarge?.copyWith(
              fontWeight: FontWeight.w500,
            ),
            tabs: const [
              Tab(text: 'Available'),
              Tab(text: 'My deliveries'),
              Tab(text: 'Profile'),
            ],
          ),
        ),
        body: SafeArea(
          top: false,
          child: TabBarView(
            children: [
              _AvailableTab(uid: uid),
              _MyDeliveriesTab(uid: uid),
              RiderProfileTab(uid: uid, onLogout: () => _logout(context, uid)),
            ],
          ),
        ),
      ),
    );
  }
}

class _AvailableTab extends StatefulWidget {
  const _AvailableTab({required this.uid});

  final String? uid;

  @override
  State<_AvailableTab> createState() => _AvailableTabState();
}

class _AvailableTabState extends State<_AvailableTab> {
  bool _availabilityBusy = false;
  String? _streamUid;
  Stream<RiderApplication?>? _applicationStream;
  Stream<List<Order>>? _availableOrdersStream;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final uid = widget.uid;
    if (uid == _streamUid && _applicationStream != null) {
      return;
    }
    _streamUid = uid;
    if (uid == null || uid.isEmpty) {
      _applicationStream = null;
      _availableOrdersStream = null;
      return;
    }
    _applicationStream = context.read<RoleService>().watchApplication(uid);
    _availableOrdersStream = context
        .read<OrderService>()
        .watchAvailableOrders();
  }

  Future<void> _toggleOnline(bool online) async {
    final uid = widget.uid;
    if (uid == null || _availabilityBusy) {
      return;
    }
    final messenger = ScaffoldMessenger.of(context);
    setState(() {
      _availabilityBusy = true;
    });
    try {
      await context.read<RoleService>().setRiderOnline(
        uid: uid,
        online: online,
      );
    } on RoleFailure catch (failure) {
      if (!mounted) {
        return;
      }
      messenger.showSnackBar(SnackBar(content: Text(failure.message)));
    } catch (_) {
      if (!mounted) {
        return;
      }
      messenger.showSnackBar(
        const SnackBar(content: Text('Could not update your availability.')),
      );
    } finally {
      if (mounted) {
        setState(() {
          _availabilityBusy = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final uid = widget.uid;
    if (uid == null) {
      return const AppEmptyState(
        icon: Icons.person_off_outlined,
        title: 'Not signed in',
        message: 'Sign in again to view available orders.',
      );
    }

    return StreamBuilder<RiderApplication?>(
      stream: _applicationStream,
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting &&
            !snapshot.hasData) {
          return const ListSkeleton(itemCount: 4, itemHeight: 150);
        }
        if (snapshot.hasError && !snapshot.hasData) {
          return const AppErrorState(
            message: 'Could not load your rider profile.',
          );
        }
        final application = snapshot.data;
        if (application == null) {
          return const AppErrorState(
            message: 'Could not load your rider profile.',
          );
        }
        final online = application.isOnline;
        if (!online) {
          return AppEmptyState(
            icon: Icons.wifi_off_rounded,
            title: 'Delivery requests paused',
            message: 'Go online to see and accept new deliveries.',
            actionLabel: _availabilityBusy ? null : 'Go online',
            onAction: _availabilityBusy ? null : () => _toggleOnline(true),
          );
        }
        return _AvailableOrdersList(uid: uid, stream: _availableOrdersStream);
      },
    );
  }
}

class _AvailableOrdersList extends StatelessWidget {
  const _AvailableOrdersList({required this.uid, required this.stream});

  final String uid;
  final Stream<List<Order>>? stream;

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<List<Order>>(
      stream: stream,
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const ListSkeleton(itemCount: 4, itemHeight: 150);
        }
        if (snapshot.hasError) {
          return const AppErrorState(
            message: 'Could not load available orders.',
          );
        }
        final orders = (snapshot.data ?? const <Order>[])
            .where((order) => uid.isNotEmpty && order.canBeClaimed)
            .toList();
        if (orders.isEmpty) {
          return const AppEmptyState(
            icon: Icons.inbox_outlined,
            title: 'No available orders',
            message:
                'New customer orders appear here. Pull in another '
                'tab or wait for a new order.',
          );
        }
        return ListView.builder(
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 28),
          itemCount: orders.length,
          itemBuilder: (context, index) {
            final order = orders[index];
            return _RiderOrderCard(
              order: order,
              onTap: () => Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) =>
                      RiderOrderDetailScreen(order: order, canClaim: true),
                ),
              ),
            );
          },
        );
      },
    );
  }
}

class _MyDeliveriesTab extends StatefulWidget {
  const _MyDeliveriesTab({required this.uid});

  final String? uid;

  @override
  State<_MyDeliveriesTab> createState() => _MyDeliveriesTabState();
}

class _MyDeliveriesTabState extends State<_MyDeliveriesTab> {
  String? _streamUid;
  Stream<List<Order>>? _ordersStream;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final uid = widget.uid;
    if (uid == _streamUid && (_ordersStream != null || uid == null)) {
      return;
    }
    _streamUid = uid;
    _ordersStream = uid == null || uid.isEmpty
        ? null
        : context.read<OrderService>().watchRiderOrders(uid);
  }

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final currentUid = widget.uid;
    if (currentUid == null) {
      return Center(
        child: Text(
          'Not signed in.',
          style: textTheme.bodyMedium?.copyWith(color: AppColors.textSecondary),
        ),
      );
    }
    return StreamBuilder<List<Order>>(
      stream: _ordersStream,
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting &&
            !snapshot.hasData) {
          return const ListSkeleton(itemCount: 4, itemHeight: 150);
        }
        if (snapshot.hasError && !snapshot.hasData) {
          return const AppErrorState(
            message: 'Could not load your deliveries.',
          );
        }
        final orders = snapshot.data ?? const <Order>[];
        if (orders.isEmpty) {
          return const AppEmptyState(
            icon: Icons.delivery_dining_rounded,
            title: 'No deliveries yet',
            message: 'Accept an available order to start delivering.',
          );
        }
        final stats = RiderStats.fromOrders(orders);
        return ListView.builder(
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 28),
          itemCount: orders.length + 1,
          itemBuilder: (context, index) {
            if (index == 0) {
              return _DeliverySummaryCard(stats: stats);
            }
            final order = orders[index - 1];
            return _RiderOrderCard(
              order: order,
              onTap: () => Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) =>
                      RiderOrderDetailScreen(order: order, canClaim: false),
                ),
              ),
            );
          },
        );
      },
    );
  }
}

class _DeliverySummaryCard extends StatelessWidget {
  const _DeliverySummaryCard({required this.stats});

  final RiderStats stats;

  @override
  Widget build(BuildContext context) {
    return AppCard(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 12),
      color: AppColors.mintLight,
      shadow: false,
      child: Row(
        children: [
          Expanded(
            child: _SummaryMetric(
              value: '${stats.deliveredToday}',
              label: 'Today',
            ),
          ),
          Container(width: 1, height: 30, color: AppColors.border),
          Expanded(
            child: _SummaryMetric(value: '${stats.active}', label: 'Active'),
          ),
          Container(width: 1, height: 30, color: AppColors.border),
          Expanded(
            child: _SummaryMetric(
              value: formatDurationShort(stats.averageDeliveryTime),
              label: 'Avg time',
            ),
          ),
        ],
      ),
    );
  }
}

class _SummaryMetric extends StatelessWidget {
  const _SummaryMetric({required this.value, required this.label});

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
            style: textTheme.titleSmall?.copyWith(
              fontSize: 15.5,
              fontWeight: FontWeight.w700,
              color: AppColors.forestDark,
            ),
          ),
        ),
        const SizedBox(height: 2),
        Text(
          label,
          style: textTheme.bodySmall?.copyWith(
            fontSize: 11,
            color: AppColors.textSecondary,
          ),
        ),
      ],
    );
  }
}

class _RiderOrderCard extends StatelessWidget {
  const _RiderOrderCard({required this.order, required this.onTap});

  final Order order;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final title = order.isSummary
        ? order.trackingId
        : (order.customerName.isEmpty ? order.trackingId : order.customerName);
    return AppCard(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(14),
      onTap: onTap,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: const BoxDecoration(
                  color: AppColors.mint,
                  shape: BoxShape.circle,
                ),
                child: const Icon(
                  Icons.receipt_long_outlined,
                  size: 20,
                  color: AppColors.forest,
                ),
              ),
              const SizedBox(width: 11),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: textTheme.titleSmall?.copyWith(
                        fontSize: 14.5,
                        fontWeight: FontWeight.w600,
                        color: AppColors.charcoal,
                      ),
                    ),
                    if (!order.isSummary) ...[
                      const SizedBox(height: 2),
                      Text(
                        order.trackingId,
                        style: textTheme.bodySmall?.copyWith(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w500,
                          color: AppColors.textSecondary,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(width: 8),
              OrderStatusChip(status: order.status),
            ],
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 6,
            children: [
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 5,
                ),
                decoration: BoxDecoration(
                  color: AppColors.mintLight,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: AppColors.border),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(
                      Icons.route_rounded,
                      size: 14,
                      color: AppColors.leaf,
                    ),
                    const SizedBox(width: 4),
                    Text(
                      formatDistance(order.distanceKm),
                      style: textTheme.bodySmall?.copyWith(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w600,
                        color: AppColors.forest,
                      ),
                    ),
                  ],
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 5,
                ),
                decoration: BoxDecoration(
                  color: AppColors.mintLight,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: AppColors.border),
                ),
                child: Text(
                  '${formatMoney(order.deliveryFee)} delivery fee',
                  style: textTheme.bodySmall?.copyWith(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w600,
                    color: AppColors.forest,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Padding(
                padding: const EdgeInsets.only(top: 1),
                child: Icon(
                  order.isSummary
                      ? Icons.lock_outline_rounded
                      : Icons.location_on_outlined,
                  size: 15,
                  color: AppColors.textHint,
                ),
              ),
              const SizedBox(width: 5),
              Expanded(
                child: Text(
                  order.isSummary
                      ? 'Accept to view customer and delivery details'
                      : order.deliveryAddress,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: textTheme.bodySmall?.copyWith(
                    fontSize: 12,
                    height: 1.35,
                    color: AppColors.textSecondary,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Text(
                order.isSummary
                    ? '${order.lineCount} item line(s)'
                    : '${order.items.length} item line(s)',
                style: textTheme.bodySmall?.copyWith(
                  fontSize: 12,
                  color: AppColors.textSecondary,
                ),
              ),
              const Spacer(),
              Text(
                '${formatMoney(order.total)} total',
                style: textTheme.titleSmall?.copyWith(
                  fontSize: 13.5,
                  fontWeight: FontWeight.w700,
                  color: AppColors.forestDark,
                ),
              ),
              const SizedBox(width: 4),
              const Icon(
                Icons.chevron_right_rounded,
                size: 19,
                color: AppColors.textHint,
              ),
            ],
          ),
        ],
      ),
    );
  }
}
