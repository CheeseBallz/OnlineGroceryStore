import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';

import '../../models/order.dart';
import '../../providers/auth_provider.dart';
import '../../services/order_service.dart';
import '../../theme/app_colors.dart';
import '../../theme/layout_metrics.dart';
import '../../utils/formatters.dart';
import '../../widgets/app_card.dart';
import '../../widgets/gradient_button.dart';
import '../../widgets/order_details.dart';
import '../../widgets/pill_segmented_control.dart';
import '../../widgets/skeletons.dart';
import '../../widgets/state_views.dart';
import '../../widgets/tracking_sheet.dart';
import '../my_orders.dart';

/// Customer orders tab with live status tracking and order history.
class OrdersTab extends StatefulWidget {
  const OrdersTab({super.key, required this.onBrowseShop});

  final VoidCallback onBrowseShop;

  @override
  State<OrdersTab> createState() => _OrdersTabState();
}

class _OrdersTabState extends State<OrdersTab> {
  String? _uid;
  Stream<List<Order>>? _ordersStream;
  String _filter = 'all';

  static const List<PillSegment<String>> _segments = [
    PillSegment(value: 'all', label: 'All'),
    PillSegment(value: 'active', label: 'Active'),
    PillSegment(value: 'past', label: 'Past'),
  ];

  // Creates the order stream only once per signed-in user.
  void _ensureStream(String? uid) {
    if (uid != _uid) {
      _uid = uid;
      _ordersStream = uid == null
          ? null
          : context.read<OrderService>().watchCustomerOrders(uid);
    }
  }

  void _reload() {
    final uid = _uid;
    setState(() {
      _ordersStream = uid == null
          ? null
          : context.read<OrderService>().watchCustomerOrders(uid);
    });
  }

  bool _isActive(Order order) =>
      order.status == OrderStatuses.pending ||
      order.status == OrderStatuses.assigned;

  @override
  Widget build(BuildContext context) {
    final uid = context.watch<AuthProvider>().user?.uid;
    _ensureStream(uid);
    final stream = _ordersStream;

    return ColoredBox(
      color: AppColors.background,
      child: Column(
        children: [
          const _OrdersHeader(),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 6),
            child: PillSegmentedControl<String>(
              segments: _segments,
              selected: _filter,
              height: 46,
              padding: const EdgeInsets.all(4),
              onChanged: (value) => setState(() => _filter = value),
            ),
          ),
          Expanded(
            child: uid == null
                ? const AppEmptyState(
                    icon: Icons.person_off_outlined,
                    title: 'Please sign in again',
                    message: 'Sign in to see your orders.',
                  )
                : stream == null
                ? const AppLoading()
                : StreamBuilder<List<Order>>(
                    stream: stream,
                    builder: (context, snapshot) {
                      if (snapshot.connectionState == ConnectionState.waiting &&
                          !snapshot.hasData) {
                        return const ListSkeleton(
                          itemCount: 4,
                          itemHeight: 150,
                          padding: EdgeInsets.fromLTRB(16, 10, 16, 24),
                        );
                      }
                      if (snapshot.hasError) {
                        return AppErrorState(
                          message: 'Could not load your orders. Check your connection and try again.',
                          onRetry: _reload,
                        );
                      }
                      final orders = snapshot.data ?? const <Order>[];
                      if (orders.isEmpty) {
                        return AppEmptyState(
                          emoji: '📦',
                          title: 'No orders yet',
                          message: 'When you place an order, it will appear here so you can track it.',
                          actionLabel: 'Start shopping',
                          onAction: widget.onBrowseShop,
                        );
                      }
                      final filtered = orders.where((order) {
                        if (_filter == 'active') {
                          return _isActive(order);
                        }
                        if (_filter == 'past') {
                          return !_isActive(order);
                        }
                        return true;
                      }).toList();
                      if (filtered.isEmpty) {
                        return AppEmptyState(
                          icon: Icons.filter_alt_off_rounded,
                          title: _filter == 'active'
                              ? 'No active orders'
                              : 'No past orders yet',
                          message: _filter == 'active'
                              ? 'You have no deliveries in progress right now.'
                              : 'Delivered and cancelled orders will appear here.',
                          actionLabel: 'View all orders',
                          onAction: () => setState(() => _filter = 'all'),
                        );
                      }
                      return ListView.separated(
                        padding: EdgeInsets.fromLTRB(
                          16,
                          10,
                          16,
                          customerNavInset(context) + 24,
                        ),
                        itemCount: filtered.length,
                        separatorBuilder: (_, _) => const SizedBox(height: 12),
                        itemBuilder: (context, index) => _OrderCard(
                          order: filtered[index],
                          active: _isActive(filtered[index]),
                        ),
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }
}

class _OrdersHeader extends StatelessWidget {
  const _OrdersHeader();

  @override
  Widget build(BuildContext context) {
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light.copyWith(
        statusBarColor: Colors.transparent,
      ),
      child: Container(
        decoration: const BoxDecoration(
          gradient: AppColors.headerGradient,
          borderRadius: BorderRadius.vertical(bottom: Radius.circular(30)),
          boxShadow: [
            BoxShadow(
              color: Color(0x29206A2A),
              blurRadius: 20,
              offset: Offset(0, 8),
            ),
          ],
        ),
        child: SafeArea(
          bottom: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(18, 12, 18, 18),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'My orders',
                        style: GoogleFonts.poppins(
                          fontSize: 25,
                          fontWeight: FontWeight.w700,
                          color: Colors.white,
                          height: 1.15,
                          letterSpacing: -0.3,
                        ),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        'Track deliveries and revisit past orders',
                        style: GoogleFonts.inter(
                          fontSize: 12.5,
                          color: Colors.white.withValues(alpha: 0.82),
                        ),
                      ),
                    ],
                  ),
                ),
                Container(
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.14),
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(
                    Icons.receipt_long_rounded,
                    color: AppColors.limeBright,
                    size: 23,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _OrderCard extends StatelessWidget {
  const _OrderCard({required this.order, required this.active});

  final Order order;
  final bool active;

  void _open(BuildContext context) {
    if (active) {
      showOrderTrackingSheet(context, order);
      return;
    }
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => MyOrderDetailScreen(order: order),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final totalQty = order.items.fold<double>(0, (sum, item) => sum + item.qty);
    return AppCard(
      onTap: () => _open(context),
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  order.trackingId,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: GoogleFonts.poppins(
                    fontSize: 14.5,
                    fontWeight: FontWeight.w600,
                    color: AppColors.charcoal,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              OrderStatusChip(status: order.status),
            ],
          ),
          const SizedBox(height: 8),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Padding(
                padding: EdgeInsets.only(top: 1),
                child: Icon(
                  Icons.location_on_outlined,
                  size: 15,
                  color: AppColors.textSecondary,
                ),
              ),
              const SizedBox(width: 5),
              Expanded(
                child: Text(
                  order.deliveryAddress,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: GoogleFonts.inter(
                    fontSize: 12.5,
                    height: 1.4,
                    color: AppColors.textSecondary,
                  ),
                ),
              ),
            ],
          ),
          if (order.createdAt != null) ...[
            const SizedBox(height: 6),
            Row(
              children: [
                const Icon(
                  Icons.schedule_rounded,
                  size: 14,
                  color: AppColors.textHint,
                ),
                const SizedBox(width: 5),
                Text(
                  formatDateTime(order.createdAt!),
                  style: GoogleFonts.inter(
                    fontSize: 11.5,
                    color: AppColors.textHint,
                  ),
                ),
              ],
            ),
          ],
          const SizedBox(height: 12),
          Row(
            children: [
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 5,
                ),
                decoration: BoxDecoration(
                  color: AppColors.fieldFill,
                  borderRadius: BorderRadius.circular(16),
                ),
                child: Text(
                  '${formatQuantity(totalQty)} ${totalQty == 1 ? 'item' : 'items'}',
                  style: GoogleFonts.inter(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w600,
                    color: AppColors.textSecondary,
                  ),
                ),
              ),
              const Spacer(),
              Text(
                formatMoney(order.total),
                style: GoogleFonts.poppins(
                  fontSize: 16.5,
                  fontWeight: FontWeight.w700,
                  color: AppColors.forestDark,
                ),
              ),
            ],
          ),
          if (active) ...[
            const SizedBox(height: 12),
            GradientButton(
              label: 'Track order',
              icon: Icons.local_shipping_outlined,
              height: 46,
              onPressed: () => showOrderTrackingSheet(context, order),
            ),
          ] else ...[
            const SizedBox(height: 4),
            Align(
              alignment: Alignment.centerRight,
              child: TextButton.icon(
                onPressed: () => _open(context),
                icon: const Icon(Icons.receipt_long_outlined, size: 17),
                label: const Text('View details'),
              ),
            ),
          ],
        ],
      ),
    );
  }
}
