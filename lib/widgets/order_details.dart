import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../models/order.dart';
import '../theme/app_colors.dart';
import '../utils/formatters.dart';
import 'app_card.dart';

/// Compact rounded status pill shared by customer, rider and admin screens.
class OrderStatusChip extends StatelessWidget {
  const OrderStatusChip({super.key, required this.status});

  final String status;

  @override
  Widget build(BuildContext context) {
    final (label, foreground, background) = switch (status) {
      OrderStatuses.pending => (
        'Pending',
        AppColors.warningText,
        AppColors.warningSoft,
      ),
      OrderStatuses.assigned => (
        'Assigned',
        AppColors.info,
        AppColors.infoSoft,
      ),
      OrderStatuses.delivered => (
        'Delivered',
        AppColors.success,
        AppColors.successSoft,
      ),
      OrderStatuses.cancelled => (
        'Cancelled',
        AppColors.error,
        AppColors.errorSoft,
      ),
      _ => (status, AppColors.textSecondary, AppColors.fieldFill),
    };

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 6,
            height: 6,
            decoration: BoxDecoration(
              color: foreground,
              shape: BoxShape.circle,
            ),
          ),
          const SizedBox(width: 5),
          Text(
            label,
            style: GoogleFonts.inter(
              fontSize: 11.5,
              fontWeight: FontWeight.w600,
              color: foreground,
              height: 1.1,
            ),
          ),
        ],
      ),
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
    this.showDeliveryAttempts = false,
  });

  final Order order;
  final Widget? actions;

  /// Shows weight/line surcharge inputs. Only for admin/rider screens, never
  /// the customer bill.
  final bool showInternal;

  /// Shows failed delivery attempts. Only for admin order details.
  final bool showDeliveryAttempts;

  @override
  Widget build(BuildContext context) {
    final riderName = order.riderName?.trim() ?? '';
    final isSummary = order.isSummary;
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
      children: [
        AppCard(
          padding: const EdgeInsets.all(16),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: const BoxDecoration(
                  gradient: AppColors.ctaGradient,
                  shape: BoxShape.circle,
                ),
                child: const Icon(
                  Icons.receipt_long_rounded,
                  color: Colors.white,
                  size: 22,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Tracking ${order.trackingId}',
                      style: GoogleFonts.poppins(
                        fontSize: 15,
                        fontWeight: FontWeight.w600,
                        color: AppColors.charcoal,
                      ),
                    ),
                    if (order.createdAt != null) ...[
                      const SizedBox(height: 4),
                      Row(
                        children: [
                          const Icon(
                            Icons.schedule_rounded,
                            size: 14,
                            color: AppColors.textHint,
                          ),
                          const SizedBox(width: 5),
                          Expanded(
                            child: Text(
                              formatDateTime(order.createdAt!),
                              style: GoogleFonts.inter(
                                fontSize: 11.5,
                                color: AppColors.textSecondary,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(width: 8),
              OrderStatusChip(status: order.status),
            ],
          ),
        ),
        if (isSummary) ...[
          const SizedBox(height: 16),
          AppCard(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const Icon(
                      Icons.lock_outline_rounded,
                      size: 18,
                      color: AppColors.forest,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'Customer details are private until you accept',
                        style: GoogleFonts.poppins(
                          fontSize: 13.5,
                          fontWeight: FontWeight.w600,
                          color: AppColors.charcoal,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Text(
                  'Available orders show only delivery fee, total, distance and '
                  'line count. Accepting this order assigns it to you and '
                  'unlocks the customer name, phone, address and items.',
                  style: GoogleFonts.inter(
                    fontSize: 12,
                    height: 1.4,
                    color: AppColors.textSecondary,
                  ),
                ),
                const Divider(height: 24),
                _row('Road distance', formatDistance(order.distanceKm)),
                _row('Item lines', '${order.lineCount}', last: true),
              ],
            ),
          ),
        ] else ...[
          const SizedBox(height: 16),
          const SectionHeader(title: 'Customer'),
          const SizedBox(height: 8),
          AppCard(
            padding: const EdgeInsets.all(16),
            child: Column(
              children: [
                _row(
                  'Name',
                  order.customerName.isEmpty ? '—' : order.customerName,
                ),
                _row(
                  'Phone',
                  order.customerPhone.isEmpty ? '—' : order.customerPhone,
                ),
                _row(
                  'Payment method',
                  order.paymentMethod == 'cod'
                      ? 'Cash on Delivery'
                      : 'Card (simulated)',
                ),
                _row(
                  'Payment status',
                  PaymentStatuses.label(order.effectivePaymentStatus),
                  last: true,
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          const SectionHeader(title: 'Delivery'),
          const SizedBox(height: 8),
          AppCard(
            padding: const EdgeInsets.all(16),
            child: Column(
              children: [
                _row('Address', order.deliveryAddress),
                _row('Billing address', order.billingAddress),
                _row('Road distance', formatDistance(order.distanceKm)),
                if (riderName.isNotEmpty) _row('Rider', riderName),
                if (showInternal) ...[
                  _row(
                    'Total weight',
                    '${formatQuantity(order.totalWeightKg)} kg',
                  ),
                  _row('Distinct lines', '${order.lineCount}'),
                ],
              ],
            ),
          ),
          const SizedBox(height: 16),
          const SectionHeader(title: 'Items'),
          const SizedBox(height: 8),
          AppCard(
            padding: const EdgeInsets.all(16),
            child: Column(
              children: [
                for (var i = 0; i < order.items.length; i++) ...[
                  _itemRow(order.items[i]),
                  if (i < order.items.length - 1) const Divider(height: 18),
                ],
              ],
            ),
          ),
        ],
        const SizedBox(height: 16),
        AppCard(
          padding: const EdgeInsets.all(16),
          child: Column(
            children: [
              if (!isSummary) ...[
                _moneyRow('Subtotal', order.subtotal),
                const SizedBox(height: 6),
              ],
              _moneyRow('Delivery fee', order.deliveryFee),
              const Divider(height: 22),
              _moneyRow('Total', order.total, emphasize: true),
            ],
          ),
        ),
        if (!isSummary &&
            showInternal &&
            showDeliveryAttempts &&
            order.deliveryAttempts.isNotEmpty) ...[
          const SizedBox(height: 16),
          const SectionHeader(title: 'Failed delivery attempts'),
          const SizedBox(height: 8),
          AppCard(
            padding: const EdgeInsets.all(16),
            child: Column(
              children: [
                for (var i = 0; i < order.deliveryAttempts.length; i++) ...[
                  _attemptRow(order.deliveryAttempts[i]),
                  if (i < order.deliveryAttempts.length - 1)
                    const Divider(height: 18),
                ],
              ],
            ),
          ),
        ],
        if (actions != null) ...[const SizedBox(height: 18), actions!],
      ],
    );
  }

  Widget _itemRow(OrderItem item) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          constraints: const BoxConstraints(minWidth: 30),
          padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
          decoration: BoxDecoration(
            color: AppColors.mint,
            borderRadius: BorderRadius.circular(10),
          ),
          child: Text(
            '${formatQuantity(item.qty)}×',
            textAlign: TextAlign.center,
            style: GoogleFonts.inter(
              fontSize: 11,
              fontWeight: FontWeight.w700,
              color: AppColors.forest,
            ),
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                item.name,
                style: GoogleFonts.inter(
                  fontSize: 13.5,
                  fontWeight: FontWeight.w600,
                  color: AppColors.charcoal,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                '${formatQuantity(item.qty)} ${item.unit} x '
                '${formatMoney(item.unitPrice)}',
                style: GoogleFonts.inter(
                  fontSize: 11.5,
                  color: AppColors.textSecondary,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(width: 8),
        Text(
          formatMoney(item.lineTotal),
          style: GoogleFonts.poppins(
            fontSize: 13,
            fontWeight: FontWeight.w600,
            color: AppColors.charcoal,
          ),
        ),
      ],
    );
  }

  Widget _attemptRow(DeliveryAttempt attempt) {
    final when = attempt.at == null ? '' : ' • ${formatDateTime(attempt.at!)}';
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          width: 34,
          height: 34,
          decoration: const BoxDecoration(
            color: AppColors.errorSoft,
            shape: BoxShape.circle,
          ),
          child: const Icon(
            Icons.report_outlined,
            size: 17,
            color: AppColors.error,
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                attempt.reason,
                style: GoogleFonts.inter(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: AppColors.charcoal,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                '${attempt.riderName}$when',
                style: GoogleFonts.inter(
                  fontSize: 11.5,
                  color: AppColors.textSecondary,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _row(String label, String value, {bool last = false}) {
    return Padding(
      padding: EdgeInsets.only(bottom: last ? 0 : 9),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Text(
              label,
              style: GoogleFonts.inter(
                fontSize: 12.5,
                color: AppColors.textSecondary,
              ),
            ),
          ),
          const SizedBox(width: 12),
          Flexible(
            child: Text(
              value,
              textAlign: TextAlign.right,
              style: GoogleFonts.inter(
                fontSize: 13,
                fontWeight: FontWeight.w500,
                color: AppColors.charcoal,
                height: 1.35,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _moneyRow(String label, double amount, {bool emphasize = false}) {
    return Row(
      children: [
        Expanded(
          child: Text(
            label,
            style: emphasize
                ? GoogleFonts.poppins(
                    fontSize: 15,
                    fontWeight: FontWeight.w600,
                    color: AppColors.charcoal,
                  )
                : GoogleFonts.inter(
                    fontSize: 13,
                    color: AppColors.textSecondary,
                  ),
          ),
        ),
        Text(
          formatMoney(amount),
          style: emphasize
              ? GoogleFonts.poppins(
                  fontSize: 19,
                  fontWeight: FontWeight.w700,
                  color: AppColors.forestDark,
                )
              : GoogleFonts.inter(
                  fontSize: 13.5,
                  fontWeight: FontWeight.w600,
                  color: AppColors.charcoal,
                ),
        ),
      ],
    );
  }
}
