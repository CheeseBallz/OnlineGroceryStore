import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../models/order.dart';
import '../../models/role_models.dart';
import '../../services/order_service.dart';
import '../../services/role_service.dart';
import '../../utils/formatters.dart';
import '../../widgets/order_details.dart';

class AdminOrdersScreen extends StatelessWidget {
  const AdminOrdersScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final orderService = context.read<OrderService>();
    return Scaffold(
      appBar: AppBar(title: const Text('All orders')),
      body: SafeArea(
        child: StreamBuilder<List<Order>>(
          stream: orderService.watchAllOrders(),
          builder: (context, snapshot) {
            if (snapshot.connectionState == ConnectionState.waiting) {
              return const Center(child: CircularProgressIndicator());
            }
            if (snapshot.hasError) {
              return const Center(
                child: Padding(
                  padding: EdgeInsets.all(24),
                  child: Text(
                    'Could not load orders. Check your connection.',
                    textAlign: TextAlign.center,
                  ),
                ),
              );
            }
            final orders = snapshot.data ?? const <Order>[];
            if (orders.isEmpty) {
              return const Center(child: Text('No orders yet.'));
            }
            return ListView.separated(
              padding: const EdgeInsets.all(12),
              itemCount: orders.length,
              separatorBuilder: (_, _) => const SizedBox(height: 8),
              itemBuilder: (context, index) {
                final order = orders[index];
                return Card(
                  child: ListTile(
                    leading: const Icon(Icons.receipt_long_outlined),
                    title: Row(
                      children: [
                        Expanded(
                          child: Text(
                            order.customerName.isEmpty
                                ? order.trackingId
                                : order.customerName,
                          ),
                        ),
                        OrderStatusChip(status: order.status),
                      ],
                    ),
                    subtitle: Text(
                      '${order.trackingId} • ${formatMoney(order.total)}\n'
                      '${order.deliveryAddress}'
                      '${order.riderName == null ? '' : '\nRider: ${order.riderName}'}',
                    ),
                    isThreeLine: true,
                    trailing: const Icon(Icons.chevron_right),
                    onTap: () => _showOrder(context, order),
                  ),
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
      builder: (sheetContext) {
        return FractionallySizedBox(
          heightFactor: 0.94,
          child: _AdminOrderSheet(order: order),
        );
      },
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
    final terminal =
        order.status == OrderStatuses.delivered ||
        order.status == OrderStatuses.cancelled;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Order details'),
        automaticallyImplyLeading: false,
        actions: [
          IconButton(
            onPressed: _busy ? null : () => Navigator.of(context).pop(),
            icon: const Icon(Icons.close),
          ),
        ],
      ),
      body: StreamBuilder<List<RiderApplication>>(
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
                ? const Text(
                    'This order is closed. No further actions are available.',
                    textAlign: TextAlign.center,
                  )
                : Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      const Divider(height: 24),
                      Text(
                        order.riderId == null
                            ? 'Assign a rider'
                            : 'Reassign rider',
                        style: Theme.of(context).textTheme.titleMedium,
                      ),
                      const SizedBox(height: 8),
                      if (activeRiders.isEmpty)
                        const Text(
                          'No approved, active riders are available. Approve a '
                          'rider first.',
                        )
                      else
                        DropdownButtonFormField<String>(
                          key: ValueKey<String?>('rider-$_riderId'),
                          initialValue: _riderId,
                          decoration: const InputDecoration(
                            labelText: 'Rider',
                            border: OutlineInputBorder(),
                          ),
                          items: activeRiders
                              .map(
                                (rider) => DropdownMenuItem(
                                  value: rider.uid,
                                  child: Text(
                                    '${rider.name} • ${rider.vehicleNumber}',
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
                      const SizedBox(height: 8),
                      FilledButton.icon(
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
                        icon: const Icon(Icons.assignment_ind_outlined),
                        label: Text(
                          order.riderId == null
                              ? 'Assign rider'
                              : 'Reassign rider',
                        ),
                      ),
                      if (order.riderId != null) ...[
                        const SizedBox(height: 8),
                        OutlinedButton.icon(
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
                      ],
                      const SizedBox(height: 8),
                      OutlinedButton.icon(
                        onPressed: _busy ? null : _cancel,
                        icon: const Icon(Icons.cancel_outlined),
                        label: const Text('Cancel order'),
                      ),
                      if (_busy) ...[
                        const SizedBox(height: 12),
                        const Center(child: CircularProgressIndicator()),
                      ],
                    ],
                  ),
          );
        },
      ),
    );
  }
}
