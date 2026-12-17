import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/order.dart';
import '../providers/auth_provider.dart';
import '../services/order_service.dart';
import '../theme/app_colors.dart';
import '../widgets/gradient_app_bar.dart';
import '../widgets/gradient_button.dart';
import '../widgets/order_details.dart';
import '../widgets/tracking_sheet.dart';
import 'customer/customer_shell.dart';

/// Legacy route wrapper: orders now live in the customer shell.
class MyOrdersScreen extends StatelessWidget {
  const MyOrdersScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return const CustomerShell(initialIndex: 1);
  }
}

/// Customer order detail page with live status updates.
class MyOrderDetailScreen extends StatelessWidget {
  const MyOrderDetailScreen({super.key, required this.order});

  final Order order;

  bool _isActive(Order value) =>
      value.status == OrderStatuses.pending ||
      value.status == OrderStatuses.assigned;

  Order _resolve(List<Order> orders) {
    for (final candidate in orders) {
      if (candidate.id == order.id ||
          candidate.trackingId == order.trackingId) {
        return candidate;
      }
    }
    return order;
  }

  Widget _details(BuildContext context, Order current) {
    return OrderDetailsView(
      order: current,
      actions: _isActive(current)
          ? GradientButton(
              label: 'Track order',
              icon: Icons.local_shipping_outlined,
              onPressed: () => showOrderTrackingSheet(context, current),
            )
          : null,
    );
  }

  @override
  Widget build(BuildContext context) {
    final uid = context.read<AuthProvider>().user?.uid;
    final service = context.read<OrderService>();
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: GradientAppBar(
        title: 'Order details',
        subtitle: order.trackingId,
      ),
      body: SafeArea(
        top: false,
        child: uid == null
            ? _details(context, order)
            : StreamBuilder<List<Order>>(
                stream: service.watchCustomerOrders(uid),
                builder: (context, snapshot) {
                  final orders = snapshot.data ?? const <Order>[];
                  return _details(context, _resolve(orders));
                },
              ),
      ),
    );
  }
}
