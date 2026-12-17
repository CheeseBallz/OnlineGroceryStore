import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../models/order.dart';
import '../../models/role_models.dart';
import '../../services/order_service.dart';
import '../../services/role_service.dart';
import '../../theme/app_colors.dart';
import '../../utils/formatters.dart';
import '../../widgets/app_card.dart';
import '../../widgets/gradient_app_bar.dart';
import '../../widgets/gradient_button.dart';
import '../../widgets/order_details.dart';
import '../../widgets/skeletons.dart';
import '../../widgets/state_views.dart';

class AdminOrdersScreen extends StatelessWidget {
  const AdminOrdersScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final orderService = context.read<OrderService>();
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: const GradientAppBar(title: 'All orders'),
      body: SafeArea(
        top: false,
        child: StreamBuilder<List<Order>>(
          stream: orderService.watchAllOrders(),
          builder: (context, snapshot) {
            if (snapshot.connectionState == ConnectionState.waiting) {
              return const ListSkeleton(itemCount: 4, itemHeight: 132);
            }
            if (snapshot.hasError) {
              return const AppErrorState(
                message: 'Could not load orders. Check your connection.',
              );
            }
            final orders = snapshot.data ?? const <Order>[];
            if (orders.isEmpty) {
              return const AppEmptyState(
                icon: Icons.receipt_long_outlined,
                title: 'No orders yet.',
                message: 'New customer orders will appear here.',
              );
            }
            return ListView.builder(
              padding: const EdgeInsets.fromLTRB(16, 14, 16, 28),
              itemCount: orders.length,
              itemBuilder: (context, index) {
                final order = orders[index];
                return _AdminOrderCard(
                  order: order,
                  onTap: () => _showOrder(context, order),
                );
              },
            );
          },
        ),
      ),
    );
  }

  Future<void> _showOrder(BuildContext context, Order order) async {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Colors.transparent,
      builder: (sheetContext) {
        return FractionallySizedBox(
          heightFactor: 0.94,
          child: ClipRRect(
            borderRadius: const BorderRadius.vertical(top: Radius.circular(26)),
            child: _AdminOrderSheet(order: order),
          ),
        );
      },
    );
  }
}

class _AdminOrderCard extends StatelessWidget {
  const _AdminOrderCard({required this.order, required this.onTap});

  final Order order;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final title = order.customerName.isEmpty
        ? order.trackingId
        : order.customerName;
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
                ),
              ),
              const SizedBox(width: 8),
              OrderStatusChip(status: order.status),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Padding(
                padding: EdgeInsets.only(top: 1),
                child: Icon(
                  Icons.location_on_outlined,
                  size: 15,
                  color: AppColors.textHint,
                ),
              ),
              const SizedBox(width: 5),
              Expanded(
                child: Text(
                  order.deliveryAddress,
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
                formatMoney(order.total),
                style: textTheme.titleSmall?.copyWith(
                  fontSize: 14,
                  fontWeight: FontWeight.w700,
                  color: AppColors.forestDark,
                ),
              ),
              const SizedBox(width: 10),
              Text(
                '• ${order.lineCount} line${order.lineCount == 1 ? '' : 's'}',
                style: textTheme.bodySmall?.copyWith(
                  fontSize: 12,
                  color: AppColors.textSecondary,
                ),
              ),
              const Spacer(),
              if ((order.riderName ?? '').trim().isNotEmpty)
                Flexible(
                  child: Text(
                    'Rider: ${order.riderName!.trim()}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: textTheme.bodySmall?.copyWith(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w500,
                      color: AppColors.leaf,
                    ),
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

class _AdminOrderSheet extends StatefulWidget {
  const _AdminOrderSheet({required this.order});

  final Order order;

  @override
  State<_AdminOrderSheet> createState() => _AdminOrderSheetState();
}

class _AdminOrderSheetState extends State<_AdminOrderSheet> {
  late final Stream<List<RiderApplication>> _ridersStream;
  String? _riderId;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _ridersStream = context.read<RoleService>().watchApprovedRiders();
  }

  Future<void> _run(Future<void> Function() action) async {
    setState(() {
      _busy = true;
    });
    final messenger = ScaffoldMessenger.of(context);
    try {
      await action();
      if (!mounted) {
        return;
      }
      Navigator.of(context).pop();
      messenger.showSnackBar(const SnackBar(content: Text('Order updated.')));
    } on OrderFailure catch (failure) {
      if (!mounted) {
        return;
      }
      messenger.showSnackBar(SnackBar(content: Text(failure.message)));
    } finally {
      if (mounted) {
        setState(() {
          _busy = false;
        });
      }
    }
  }

  Future<void> _assign(RiderApplication rider) {
    return _run(
      () => context.read<OrderService>().adminAssignOrder(
        orderId: widget.order.id,
        riderId: rider.uid,
        riderName: rider.name,
      ),
    );
  }

  Future<void> _cancel() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Cancel order?'),
        content: const Text(
          'The customer will see the order as cancelled. This cannot be undone.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Keep order'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('Cancel order'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) {
      return;
    }
    await _run(
      () => context.read<OrderService>().adminCancelOrder(widget.order.id),
    );
  }

  @override
  Widget build(BuildContext context) {
    final order = widget.order;
    final textTheme = Theme.of(context).textTheme;
    final terminal =
        order.status == OrderStatuses.delivered ||
        order.status == OrderStatuses.cancelled;

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: GradientAppBar(
        title: 'Order details',
        automaticallyImplyLeading: false,
        actions: [
          IconButton(
            tooltip: 'Close',
            onPressed: _busy ? null : () => Navigator.of(context).pop(),
            icon: const Icon(Icons.close_rounded, color: Colors.white),
          ),
        ],
      ),
      body: SafeArea(
        top: false,
        child: StreamBuilder<List<RiderApplication>>(
          stream: _ridersStream,
          builder: (context, snapshot) {
            final riders = snapshot.data ?? const <RiderApplication>[];
            final activeRiders = riders.where((rider) => rider.active).toList();
            if (_riderId == null) {
              final current = activeRiders.where(
                (rider) => rider.uid == order.riderId,
              );
              if (current.isNotEmpty) {
                _riderId = current.first.uid;
              }
            }
            if (_riderId != null &&
                !activeRiders.any((rider) => rider.uid == _riderId)) {
              _riderId = null;
            }
            return OrderDetailsView(
              order: order,
              showInternal: true,
              actions: terminal
                  ? Container(
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: AppColors.mintLight,
                        borderRadius: BorderRadius.circular(18),
                        border: Border.all(color: AppColors.border),
                      ),
                      child: Text(
                        'This order is closed. No further actions are available.',
                        textAlign: TextAlign.center,
                        style: textTheme.bodySmall?.copyWith(
                          fontSize: 12.5,
                          color: AppColors.textSecondary,
                        ),
                      ),
                    )
                  : AppCard(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Row(
                            children: [
                              Container(
                                width: 34,
                                height: 34,
                                decoration: const BoxDecoration(
                                  color: AppColors.mint,
                                  shape: BoxShape.circle,
                                ),
                                child: const Icon(
                                  Icons.assignment_ind_outlined,
                                  size: 18,
                                  color: AppColors.forest,
                                ),
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Text(
                                  order.riderId == null
                                      ? 'Assign a rider'
                                      : 'Reassign rider',
                                  style: textTheme.titleMedium?.copyWith(
                                    fontSize: 15,
                                    fontWeight: FontWeight.w600,
                                    color: AppColors.charcoal,
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 12),
                          if (activeRiders.isEmpty)
                            Container(
                              padding: const EdgeInsets.all(12),
                              decoration: BoxDecoration(
                                color: AppColors.warningSoft,
                                borderRadius: BorderRadius.circular(14),
                              ),
                              child: Text(
                                'No approved, active riders are available. '
                                'Approve a rider first.',
                                style: textTheme.bodySmall?.copyWith(
                                  fontSize: 12.5,
                                  color: AppColors.warningText,
                                  height: 1.35,
                                ),
                              ),
                            )
                          else
                            DropdownButtonFormField<String>(
                              key: ValueKey<String?>('rider-$_riderId'),
                              initialValue: _riderId,
                              decoration: const InputDecoration(
                                labelText: 'Rider',
                                prefixIcon: Icon(Icons.two_wheeler_outlined),
                              ),
                              items: activeRiders
                                  .map(
                                    (rider) => DropdownMenuItem(
                                      value: rider.uid,
                                      child: Text(
                                        '${rider.name} • '
                                        '${rider.vehicleNumber}',
                                      ),
                                    ),
                                  )
                                  .toList(),
                              onChanged: _busy
                                  ? null
                                  : (value) {
                                      setState(() {
                                        _riderId = value;
                                      });
                                    },
                            ),
                          const SizedBox(height: 12),
                          GradientButton(
                            label: order.riderId == null
                                ? 'Assign rider'
                                : 'Reassign rider',
                            icon: Icons.assignment_ind_outlined,
                            height: 50,
                            isLoading: _busy,
                            onPressed:
                                _busy ||
                                    activeRiders.isEmpty ||
                                    _riderId == null
                                ? null
                                : () {
                                    final rider = activeRiders.firstWhere(
                                      (rider) => rider.uid == _riderId,
                                    );
                                    _assign(rider);
                                  },
                          ),
                          if (order.riderId != null) ...[
                            const SizedBox(height: 10),
                            SizedBox(
                              height: 48,
                              child: OutlinedButton.icon(
                                onPressed: _busy
                                    ? null
                                    : () => _run(
                                        () => context
                                            .read<OrderService>()
                                            .adminUnassignOrder(order.id),
                                      ),
                                icon: const Icon(Icons.person_remove_outlined),
                                label: const Text('Unassign rider'),
                              ),
                            ),
                          ],
                          const SizedBox(height: 10),
                          SizedBox(
                            height: 48,
                            child: OutlinedButton.icon(
                              onPressed: _busy ? null : _cancel,
                              style: OutlinedButton.styleFrom(
                                foregroundColor: AppColors.error,
                                side: const BorderSide(
                                  color: AppColors.errorSoft,
                                ),
                              ),
                              icon: const Icon(Icons.cancel_outlined),
                              label: const Text('Cancel order'),
                            ),
                          ),
                        ],
                      ),
                    ),
            );
          },
        ),
      ),
    );
  }
}
