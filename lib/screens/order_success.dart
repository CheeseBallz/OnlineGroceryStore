import 'package:flutter/material.dart';

import '../app_routes.dart';
import '../models/order.dart';
import '../utils/formatters.dart';

class OrderSuccessScreen extends StatelessWidget {
  const OrderSuccessScreen({super.key, this.order});

  final Order? order;

  @override
  Widget build(BuildContext context) {
    final placedOrder = order;
    if (placedOrder == null) {
      return Scaffold(
        appBar: AppBar(title: const Text('Order placed')),
        body: const Center(
          child: Padding(
            padding: EdgeInsets.all(24),
            child: Text('The order details could not be loaded.'),
          ),
        ),
      );
    }

    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Order placed'),
        automaticallyImplyLeading: false,
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Icon(
              Icons.check_circle,
              color: theme.colorScheme.primary,
              size: 72,
            ),
            const SizedBox(height: 8),
            Text(
              'Order placed successfully',
              textAlign: TextAlign.center,
              style: theme.textTheme.headlineSmall,
            ),
            const SizedBox(height: 8),
            Text(
              'Tracking ID: ${placedOrder.trackingId}',
              textAlign: TextAlign.center,
              style: theme.textTheme.titleMedium,
            ),
            const SizedBox(height: 4),
            Text(
              'Status: Pending - waiting for a rider',
              textAlign: TextAlign.center,
              style: TextStyle(color: theme.colorScheme.primary),
            ),
            const Divider(height: 32),
            Text('Items', style: theme.textTheme.titleMedium),
            const SizedBox(height: 4),
            ...placedOrder.items.map(
              (item) => ListTile(
                contentPadding: EdgeInsets.zero,
                title: Text(item.name),
                subtitle: Text(
                  '${formatQuantity(item.qty)} ${item.unit} x '
                  '${formatMoney(item.unitPrice)}',
                ),
                trailing: Text(formatMoney(item.lineTotal)),
              ),
            ),
            const Divider(),
            _summaryRow(context, 'Subtotal', placedOrder.subtotal),
            const SizedBox(height: 4),
            _summaryRow(
              context,
              'Delivery fee',
              placedOrder.deliveryFee,
            ),
            const SizedBox(height: 4),
            _summaryRow(context, 'Total', placedOrder.total, emphasize: true),
            const SizedBox(height: 12),
            _summaryRow(
              context,
              'Payment',
              null,
              textValue: placedOrder.paymentMethod == 'cod'
                  ? 'Cash on Delivery'
                  : 'Card (simulated)',
            ),
            _summaryRow(
              context,
              'Phone',
              null,
              textValue: placedOrder.customerPhone,
            ),
            _summaryRow(
              context,
              'Delivery address',
              null,
              textValue: placedOrder.deliveryAddress,
            ),
            _summaryRow(
              context,
              'Billing address',
              null,
              textValue: placedOrder.billingAddress,
            ),
            _summaryRow(
              context,
              'Distance',
              null,
              textValue: formatDistance(placedOrder.distanceKm),
            ),
            const SizedBox(height: 20),
            FilledButton.icon(
              onPressed: () {
                Navigator.of(context).pushNamedAndRemoveUntil(
                  AppRoutes.storeMenu,
                  (route) => route.isFirst,
                );
              },
              icon: const Icon(Icons.storefront_outlined),
              label: const Text('Continue shopping'),
            ),
            const SizedBox(height: 8),
            OutlinedButton(
              onPressed: () => Navigator.of(context).pop(),
              child: const Text('Back to Account Menu'),
            ),
          ],
        ),
      ),
    );
  }

  Widget _summaryRow(
    BuildContext context,
    String label,
    double? amount, {
    String? textValue,
    bool emphasize = false,
  }) {
    final style = emphasize
        ? Theme.of(context).textTheme.titleMedium
        : Theme.of(context).textTheme.bodyLarge;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(child: Text(label, style: style)),
          const SizedBox(width: 12),
          Flexible(
            child: Text(
              amount != null ? formatMoney(amount) : (textValue ?? ''),
              style: style,
              textAlign: TextAlign.right,
            ),
          ),
        ],
      ),
    );
  }
}
