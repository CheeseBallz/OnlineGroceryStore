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

/// Quick filter pills shown at the top of the admin orders screen.
enum AdminOrderFilter {
  all('All'),
  unassigned('Unassigned'),
  pending('Pending'),
  assigned('Assigned'),
  delivered('Delivered'),
  cancelled('Cancelled');

  const AdminOrderFilter(this.label);

  final String label;

  bool matches(Order order) {
    switch (this) {
      case AdminOrderFilter.all:
        return true;
      case AdminOrderFilter.unassigned:
        return order.canBeClaimed;
      case AdminOrderFilter.pending:
        return order.status == OrderStatuses.pending;
      case AdminOrderFilter.assigned:
        return order.status == OrderStatuses.assigned;
      case AdminOrderFilter.delivered:
        return order.status == OrderStatuses.delivered;
      case AdminOrderFilter.cancelled:
        return order.status == OrderStatuses.cancelled;
    }
  }
}

/// Admin list of all orders with search, status filters, and assignment sheet.
class AdminOrdersScreen extends StatefulWidget {
  const AdminOrdersScreen({
    super.key,
    this.initialFilter = AdminOrderFilter.all,
  });

  final AdminOrderFilter initialFilter;

  @override
  State<AdminOrdersScreen> createState() => _AdminOrdersScreenState();
}

class _AdminOrdersScreenState extends State<AdminOrdersScreen> {
  late final Stream<List<Order>> _ordersStream;
  late final TextEditingController _searchController;
  late AdminOrderFilter _filter;
  String _query = '';

  @override
  void initState() {
    super.initState();
    _ordersStream = context.read<OrderService>().watchAllOrders();
    _searchController = TextEditingController();
    _filter = widget.initialFilter;
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  bool _matchesQuery(Order order) {
    final query = _query.trim().toLowerCase();
    if (query.isEmpty) {
      return true;
    }
    return order.trackingId.toLowerCase().contains(query) ||
        order.customerName.toLowerCase().contains(query) ||
        (order.riderName ?? '').toLowerCase().contains(query) ||
        order.customerPhone.toLowerCase().contains(query) ||
        order.uid.toLowerCase().contains(query);
  }

  void _clearFilters() {
    _searchController.clear();
    setState(() {
      _query = '';
      _filter = AdminOrderFilter.all;
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: const GradientAppBar(title: 'All orders'),
      body: SafeArea(
        top: false,
        child: StreamBuilder<List<Order>>(
          stream: _ordersStream,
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

            final searchedOrders = orders
                .where(_matchesQuery)
                .toList(growable: false);
            final visibleOrders = searchedOrders
                .where((order) => _filter.matches(order))
                .toList(growable: false);
            final hasActiveFilters =
                _query.trim().isNotEmpty || _filter != AdminOrderFilter.all;

            return Column(
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 14, 16, 6),
                  child: Column(
                    children: [
                      TextField(
                        controller: _searchController,
                        onChanged: (value) {
                          setState(() {
                            _query = value;
                          });
                        },
                        textInputAction: TextInputAction.search,
                        decoration: InputDecoration(
                          hintText: 'Search tracking ID, customer or rider',
                          prefixIcon: const Icon(
                            Icons.search_rounded,
                            size: 20,
                          ),
                          suffixIcon: _query.trim().isEmpty
                              ? null
                              : IconButton(
                                  tooltip: 'Clear search',
                                  onPressed: () {
                                    _searchController.clear();
                                    setState(() {
                                      _query = '';
                                    });
                                  },
                                  icon: const Icon(
                                    Icons.close_rounded,
                                    size: 19,
                                  ),
                                ),
                        ),
                      ),
                      const SizedBox(height: 10),
                      SizedBox(
                        height: 38,
                        child: ListView.separated(
                          key: const ValueKey('order-filter-list'),
                          scrollDirection: Axis.horizontal,
                          itemCount: AdminOrderFilter.values.length,
                          separatorBuilder: (_, _) => const SizedBox(width: 8),
                          itemBuilder: (context, index) {
                            final filter = AdminOrderFilter.values[index];
                            final count = searchedOrders
                                .where((order) => filter.matches(order))
                                .length;
                            return _OrderFilterChip(
                              label: filter.label,
                              count: count,
                              selected: _filter == filter,
                              onTap: () {
                                setState(() {
                                  _filter = filter;
                                });
                              },
                            );
                          },
                        ),
                      ),
                    ],
                  ),
                ),
                Expanded(
                  child: visibleOrders.isEmpty
                      ? AppEmptyState(
                          icon: Icons.search_off_rounded,
                          title: 'No matching orders',
                          message: hasActiveFilters
                              ? 'Try a different search or filter.'
                              : 'New customer orders will appear here.',
                          actionLabel: hasActiveFilters
                              ? 'Clear filters'
                              : null,
                          onAction: hasActiveFilters ? _clearFilters : null,
                        )
                      : ListView.builder(
                          padding: const EdgeInsets.fromLTRB(16, 8, 16, 28),
                          itemCount: visibleOrders.length,
                          itemBuilder: (context, index) {
                            final order = visibleOrders[index];
                            return _AdminOrderCard(
                              order: order,
                              onTap: () => _showOrder(context, order),
                            );
                          },
                        ),
                ),
              ],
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

class _OrderFilterChip extends StatelessWidget {
  const _OrderFilterChip({
    required this.label,
    required this.count,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final int count;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(999),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 7),
          decoration: BoxDecoration(
            color: selected ? AppColors.leaf : AppColors.surface,
            borderRadius: BorderRadius.circular(999),
            border: Border.all(
              color: selected ? AppColors.leaf : AppColors.border,
            ),
          ),
          child: Text(
            '$label ($count)',
            style: textTheme.labelMedium?.copyWith(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: selected ? Colors.white : AppColors.textSecondary,
            ),
          ),
        ),
      ),
    );
  }
}

class _UnassignedChip extends StatelessWidget {
  const _UnassignedChip();

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
      decoration: BoxDecoration(
        color: AppColors.warningSoft,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: AppColors.warning.withValues(alpha: 0.25)),
      ),
      child: Text(
        'Unassigned',
        style: textTheme.labelSmall?.copyWith(
          fontSize: 10.5,
          fontWeight: FontWeight.w700,
          color: AppColors.warningText,
        ),
      ),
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
              if (order.canBeClaimed)
                const _UnassignedChip()
              else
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
  late final Stream<Order?> _orderStream;
  String? _riderId;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _ridersStream = context.read<RoleService>().watchApprovedRiders();
    _orderStream = context.read<OrderService>().watchOrder(widget.order.id);
  }

  Future<void> _run(Future<void> Function() action) async {
    if (_busy) {
      return;
    }
    setState(() {
      _busy = true;
    });
    final messenger = ScaffoldMessenger.of(context);
    var closed = false;
    try {
      await action();
      if (!mounted) {
        return;
      }
      closed = true;
      Navigator.of(context).pop();
      messenger.showSnackBar(const SnackBar(content: Text('Order updated.')));
    } on OrderFailure catch (failure) {
      if (!mounted) {
        return;
      }
      messenger.showSnackBar(SnackBar(content: Text(failure.message)));
    } catch (_) {
      if (!mounted) {
        return;
      }
      messenger.showSnackBar(
        const SnackBar(content: Text('Could not update this order.')),
      );
    } finally {
      if (mounted && !closed) {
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
    if (_busy) {
      return;
    }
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
    return StreamBuilder<Order?>(
      stream: _orderStream,
      initialData: widget.order,
      builder: (context, snapshot) {
        if (snapshot.hasError && !snapshot.hasData) {
          return Scaffold(
            backgroundColor: AppColors.background,
            appBar: const GradientAppBar(
              title: 'Order details',
              automaticallyImplyLeading: false,
            ),
            body: const SafeArea(
              top: false,
              child: AppErrorState(
                message: 'Could not load this order. Check your connection.',
              ),
            ),
          );
        }
        return _buildSheet(context, snapshot.data ?? widget.order);
      },
    );
  }

  Widget _buildSheet(BuildContext context, Order order) {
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
            final activeRiders =
                riders.where((rider) => rider.active).toList(growable: false)
                  ..sort((a, b) {
                    if (a.isOnline != b.isOnline) {
                      return a.isOnline ? -1 : 1;
                    }
                    return a.name.toLowerCase().compareTo(b.name.toLowerCase());
                  });
            final onlineRiders = activeRiders
                .where((rider) => rider.isOnline)
                .toList(growable: false);
            final offlineRiderCount = activeRiders.length - onlineRiders.length;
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
            RiderApplication? selectedRider;
            if (_riderId != null) {
              for (final rider in activeRiders) {
                if (rider.uid == _riderId) {
                  selectedRider = rider;
                  break;
                }
              }
            }
            final canAssign =
                !_busy && selectedRider != null && selectedRider.isOnline;
            return OrderDetailsView(
              order: order,
              showInternal: true,
              showDeliveryAttempts: true,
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
                              isExpanded: true,
                              decoration: const InputDecoration(
                                labelText: 'Rider',
                                prefixIcon: Icon(Icons.two_wheeler_outlined),
                              ),
                              items: activeRiders
                                  .map(
                                    (rider) => DropdownMenuItem(
                                      value: rider.uid,
                                      enabled: rider.isOnline,
                                      child: Text(
                                        '${rider.name} • '
                                        '${rider.vehicleNumber} • '
                                        '${rider.isOnline ? 'Online' : 'Offline'}',
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: TextStyle(
                                          color: rider.isOnline
                                              ? AppColors.charcoal
                                              : AppColors.textHint,
                                        ),
                                      ),
                                    ),
                                  )
                                  .toList(),
                              onChanged: _busy
                                  ? null
                                  : (value) {
                                      RiderApplication? rider;
                                      for (final candidate in activeRiders) {
                                        if (candidate.uid == value) {
                                          rider = candidate;
                                          break;
                                        }
                                      }
                                      if (value != null &&
                                          (rider == null || !rider.isOnline)) {
                                        return;
                                      }
                                      setState(() {
                                        _riderId = value;
                                      });
                                    },
                            ),
                          if (activeRiders.isNotEmpty &&
                              offlineRiderCount > 0 &&
                              (selectedRider == null ||
                                  selectedRider.isOnline)) ...[
                            const SizedBox(height: 8),
                            Row(
                              key: const ValueKey('offline-riders-note'),
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const Padding(
                                  padding: EdgeInsets.only(top: 1),
                                  child: Icon(
                                    Icons.wifi_off_rounded,
                                    size: 15,
                                    color: AppColors.textSecondary,
                                  ),
                                ),
                                const SizedBox(width: 6),
                                Expanded(
                                  child: Text(
                                    onlineRiders.isEmpty
                                        ? 'No approved riders are online right '
                                              'now. Assignments are disabled '
                                              'until a rider goes online.'
                                        : offlineRiderCount == 1
                                        ? '1 offline rider is disabled. Only '
                                              'online riders can be assigned.'
                                        : '$offlineRiderCount offline riders are '
                                              'disabled. Only online riders can '
                                              'be assigned.',
                                    style: textTheme.bodySmall?.copyWith(
                                      fontSize: 11.5,
                                      height: 1.35,
                                      color: AppColors.textSecondary,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ],
                          if (selectedRider != null &&
                              !selectedRider.isOnline) ...[
                            const SizedBox(height: 10),
                            Container(
                              key: const ValueKey('offline-rider-warning'),
                              padding: const EdgeInsets.all(12),
                              decoration: BoxDecoration(
                                color: AppColors.warningSoft,
                                borderRadius: BorderRadius.circular(14),
                                border: Border.all(
                                  color: AppColors.warning.withValues(
                                    alpha: 0.25,
                                  ),
                                ),
                              ),
                              child: Row(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  const Padding(
                                    padding: EdgeInsets.only(top: 1),
                                    child: Icon(
                                      Icons.wifi_off_rounded,
                                      size: 17,
                                      color: AppColors.warningText,
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  Expanded(
                                    child: Text(
                                      '${selectedRider.name} is offline and '
                                      'cannot be assigned. Choose an online '
                                      'rider or wait until they go online.',
                                      style: textTheme.bodySmall?.copyWith(
                                        fontSize: 12,
                                        height: 1.35,
                                        color: AppColors.warningText,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                          const SizedBox(height: 12),
                          GradientButton(
                            label: order.riderId == null
                                ? 'Assign rider'
                                : 'Reassign rider',
                            icon: Icons.assignment_ind_outlined,
                            height: 50,
                            isLoading: _busy,
                            onPressed: canAssign
                                ? () => _assign(selectedRider!)
                                : null,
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
