import 'package:flutter/material.dart';

import '../models/order.dart';
import '../utils/formatters.dart';

class OrderStatusChip extends StatelessWidget {
  const OrderStatusChip({super.key, required this.status});

  final String status;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final (label, color) = switch (status) {
      OrderStatuses.pending => ('Pending', Colors.orange),
      OrderStatuses.assigned => ('Assigned', Colors.blue),
      OrderStatuses.delivered => ('Delivered', Colors.green),
      OrderStatuses.cancelled => ('Cancelled', scheme.error),
      _ => (status, scheme.outline),
    };
    return Chip(
      label: Text(label),
      labelStyle: TextStyle(color: color, fontWeight: FontWeight.w600),
      side: BorderSide(color: color.withValues(alpha: 0.5)),
      backgroundColor: color.withValues(alpha: 0.08),
      visualDensity: VisualDensity.compact,
    );
  }
}

/// Reusable order body for customer, rider and admin screens.
class OrderDetailsView extends StatelessWidget {
  const OrderDetailsView({
    super.key,
    required this.order,
    this.actions,
    this.showInternal = false,
  });

  final Order order;
  final Widget? actions;

  /// Shows weight/line surcharge inputs and delivery attempts. Only for
  /// admin/rider screens, never the customer bill.
  final bool showInternal;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                'Tracking ${order.trackingId}',
                style: theme.textTheme.titleMedium,
              ),
            ),
            OrderStatusChip(status: order.status),
          ],
        ),
        if (order.createdAt != null)
          Text(
            order.createdAt!.toLocal().toString(),
            style: theme.textTheme.bodySmall,
          ),
        const Divider(height: 24),
        _sectionTitle(context, 'Customer'),
        _row(context, 'Name', order.customerName.isEmpty ? '—' : order.customerName),
        _row(
          context,
          'Phone',
          order.customerPhone.isEmpty ? '—' : order.customerPhone,
        ),
        _row(context, 'Payment', order.paymentMethod == 'cod'
            ? 'Cash on Delivery'
            : 'Card (simulated)'),
        const Divider(height: 24),
        _sectionTitle(context, 'Delivery'),
        _row(context, 'Address', order.deliveryAddress),
        _row(context, 'Billing address', order.billingAddress),
        _row(context, 'Road distance', formatDistance(order.distanceKm)),
        if (order.riderName != null && order.riderName!.isNotEmpty)
          _row(context, 'Rider', order.riderName!),
        if (showInternal) ...[
          _row(context, 'Total weight', '${formatQuantity(order.totalWeightKg)} kg'),
          _row(context, 'Distinct lines', '${order.lineCount}'),
        ],
        const Divider(height: 24),
        _sectionTitle(context, 'Items'),
        ...order.items.map(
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
        const Divider(height: 24),
        _moneyRow(context, 'Subtotal', order.subtotal),
        _moneyRow(context, 'Delivery fee', order.deliveryFee),
        const Divider(height: 12),
        _moneyRow(context, 'Total', order.total, emphasize: true),
        if (showInternal && order.deliveryAttempts.isNotEmpty) ...[
          const Divider(height: 24),
          _sectionTitle(context, 'Failed delivery attempts'),
          ...order.deliveryAttempts.map(
            (attempt) => ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const Icon(Icons.report_outlined),
              title: Text(attempt.reason),
              subtitle: Text(
                '${attempt.riderName}'
                '${attempt.at == null ? '' : ' • ${attempt.at!.toLocal()}'}',
              ),
            ),
          ),
        ],
        if (actions != null) ...[
          const SizedBox(height: 16),
          actions!,
        ],
      ],
    );
  }

  Widget _sectionTitle(BuildContext context, String text) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 4),
      child: Text(text, style: Theme.of(context).textTheme.titleMedium),
    );
  }

  Widget _row(BuildContext context, String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(child: Text(label)),
          const SizedBox(width: 12),
          Flexible(
            child: Text(
              value,
              textAlign: TextAlign.right,
              style: const TextStyle(fontWeight: FontWeight.w500),
            ),
          ),
        ],
      ),
    );
  }

  Widget _moneyRow(
    BuildContext context,
    String label,
    double amount, {
    bool emphasize = false,
  }) {
    final style = emphasize
        ? Theme.of(context).textTheme.titleMedium
        : Theme.of(context).textTheme.bodyLarge;
    return Row(
      children: [
        Expanded(child: Text(label, style: style)),
        Text(formatMoney(amount), style: style),
      ],
    );
  }
}
