import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../models/order.dart';
import '../../providers/auth_provider.dart';
import '../../services/order_service.dart';
import '../../utils/formatters.dart';
import '../../widgets/order_details.dart';
import 'rider_order_detail.dart';

class RiderHomeScreen extends StatelessWidget {
  const RiderHomeScreen({super.key});

  Future<void> _logout(BuildContext context) async {
    final auth = context.read<AuthProvider>();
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
    final service = context.read<OrderService>();
    return DefaultTabController(
      length: 2,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('Rider panel'),
          actions: [
            IconButton(
              tooltip: 'Logout',
              onPressed: auth.isBusy ? null : () => _logout(context),
              icon: const Icon(Icons.logout),
            ),
          ],
          bottom: const TabBar(
            tabs: [
              Tab(text: 'Available'),
              Tab(text: 'My deliveries'),
            ],
          ),
        ),
        body: SafeArea(
          child: TabBarView(
            children: [
              StreamBuilder<List<Order>>(
                stream: service.watchAvailableOrders(),
                builder: (context, snapshot) {
                  if (snapshot.connectionState == ConnectionState.waiting) {
                    return const Center(child: CircularProgressIndicator());
                  }
                  if (snapshot.hasError) {
                    return const _ErrorView(
                      message: 'Could not load available orders.',
                    );
                  }
                  final orders = (snapshot.data ?? const <Order>[])
                      .where(
                        (order) =>
                            uid != null &&
                            order.canBeClaimed &&
                            !order.isBlockedFor(uid),
                      )
                      .toList();
                  if (orders.isEmpty) {
                    return const _EmptyView(
                      icon: Icons.inbox_outlined,
                      title: 'No available orders',
                      message:
                          'New customer orders appear here. Pull in another '
                          'tab or wait for a new order.',
                    );
                  }
                  return ListView.separated(
                    padding: const EdgeInsets.all(12),
                    itemCount: orders.length,
                    separatorBuilder: (_, _) => const SizedBox(height: 8),
                    itemBuilder: (context, index) {
                      final order = orders[index];
                      return _RiderOrderCard(
                        order: order,
                        onTap: () => Navigator.of(context).push(
                          MaterialPageRoute<void>(
                            builder: (_) => RiderOrderDetailScreen(
                              order: order,
                              canClaim: true,
                            ),
                          ),
                        ),
                      );
                    },
                  );
                },
              ),
              if (uid == null)
                const Center(child: Text('Not signed in.'))
              else
                StreamBuilder<List<Order>>(
                  stream: service.watchRiderOrders(uid),
                  builder: (context, snapshot) {
                    if (snapshot.connectionState == ConnectionState.waiting) {
                      return const Center(child: CircularProgressIndicator());
                    }
                    if (snapshot.hasError) {
                      return const _ErrorView(
                        message: 'Could not load your deliveries.',
                      );
                    }
                    final orders = snapshot.data ?? const <Order>[];
                    if (orders.isEmpty) {
                      return const _EmptyView(
                        icon: Icons.delivery_dining,
                        title: 'No deliveries yet',
                        message: 'Accept an available order to start delivering.',
                      );
                    }
                    return ListView.separated(
                      padding: const EdgeInsets.all(12),
                      itemCount: orders.length,
                      separatorBuilder: (_, _) => const SizedBox(height: 8),
                      itemBuilder: (context, index) {
                        final order = orders[index];
                        return _RiderOrderCard(
                          order: order,
                          onTap: () => Navigator.of(context).push(
                            MaterialPageRoute<void>(
                              builder: (_) => RiderOrderDetailScreen(
                                order: order,
                                canClaim: false,
                              ),
                            ),
                          ),
                        );
                      },
                    );
                  },
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _RiderOrderCard extends StatelessWidget {
  const _RiderOrderCard({required this.order, required this.onTap});

  final Order order;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: ListTile(
        leading: const Icon(Icons.receipt_long_outlined),
        title: Row(
          children: [
            Expanded(
              child: Text(
                order.customerName.isEmpty ? order.trackingId : order.customerName,
              ),
            ),
            OrderStatusChip(status: order.status),
          ],
        ),
        subtitle: Text(
          '${formatDistance(order.distanceKm)} • '
          '${formatMoney(order.deliveryFee)} delivery fee\n'
          '${order.deliveryAddress}\n'
          '${order.items.length} item line(s) • ${formatMoney(order.total)} total',
        ),
        isThreeLine: true,
        trailing: const Icon(Icons.chevron_right),
        onTap: onTap,
      ),
    );
  }
}

class _EmptyView extends StatelessWidget {
  const _EmptyView({
    required this.icon,
    required this.title,
    required this.message,
  });

  final IconData icon;
  final String title;
  final String message;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 56),
            const SizedBox(height: 12),
            Text(title, style: const TextStyle(fontSize: 18)),
            const SizedBox(height: 4),
            Text(message, textAlign: TextAlign.center),
          ],
        ),
      ),
    );
  }
}

class _ErrorView extends StatelessWidget {
  const _ErrorView({required this.message});

  final String message;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Text(message, textAlign: TextAlign.center),
      ),
    );
  }
}
