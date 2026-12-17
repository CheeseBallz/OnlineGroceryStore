import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/order.dart';
import '../providers/auth_provider.dart';
import '../services/order_service.dart';
import '../utils/formatters.dart';
import '../widgets/order_details.dart';

class MyOrdersScreen extends StatelessWidget {
  const MyOrdersScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final uid = context.watch<AuthProvider>().user?.uid;
    final service = context.read<OrderService>();
    return Scaffold(
      appBar: AppBar(title: const Text('My orders')),
      body: SafeArea(
        child: uid == null
            ? const Center(child: Text('Please sign in again.'))
            : StreamBuilder<List<Order>>(
                stream: service.watchCustomerOrders(uid),
                builder: (context, snapshot) {
                  if (snapshot.connectionState == ConnectionState.waiting) {
                    return const Center(child: CircularProgressIndicator());
                  }
                  if (snapshot.hasError) {
                    return const Center(
                      child: Padding(
                        padding: EdgeInsets.all(24),
                        child: Text(
                          'Could not load your orders. Check your connection.',
                          textAlign: TextAlign.center,
                        ),
                      ),
                    );
                  }
                  final orders = snapshot.data ?? const <Order>[];
                  if (orders.isEmpty) {
                    return const Center(
                      child: Padding(
                        padding: EdgeInsets.all(24),
                        child: Text(
                          'No orders yet. Add items to your cart and checkout.',
                          textAlign: TextAlign.center,
                        ),
                      ),
                    );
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
                              Expanded(child: Text(order.trackingId)),
                              OrderStatusChip(status: order.status),
                            ],
                          ),
                          subtitle: Text(
                            '${formatMoney(order.total)} • '
                            '${order.items.length} item line(s)\n'
                            '${order.deliveryAddress}'
                            '${order.riderName == null ? '' : '\nRider: ${order.riderName}'}',
                          ),
                          isThreeLine: true,
                          trailing: const Icon(Icons.chevron_right),
                          onTap: () => Navigator.of(context).push(
                            MaterialPageRoute<void>(
                              builder: (_) => MyOrderDetailScreen(order: order),
                            ),
                          ),
                        ),
                      );
                    },
                  );
                },
              ),
      ),
    );
  }
}

class MyOrderDetailScreen extends StatelessWidget {
  const MyOrderDetailScreen({super.key, required this.order});

  final Order order;

  @override
  Widget build(BuildContext context) {
    final uid = context.read<AuthProvider>().user?.uid;
    final service = context.read<OrderService>();
    return Scaffold(
      appBar: AppBar(title: const Text('Order details')),
      body: SafeArea(
        child: uid == null
            ? OrderDetailsView(order: order)
            : StreamBuilder<List<Order>>(
                stream: service.watchCustomerOrders(uid),
                builder: (context, snapshot) {
                  final orders = snapshot.data ?? const <Order>[];
                  Order current = order;
                  for (final candidate in orders) {
                    if (candidate.id == order.id ||
                        candidate.trackingId == order.trackingId) {
                      current = candidate;
                      break;
                    }
                  }
                  return OrderDetailsView(order: current);
                },
              ),
      ),
    );
  }
}
