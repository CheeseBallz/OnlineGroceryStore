import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:latlong2/latlong.dart';
import 'package:provider/provider.dart';

import '../models/order.dart';
import '../services/order_service.dart';
import '../theme/app_colors.dart';
import '../utils/formatters.dart';
import 'app_card.dart';
import 'gradient_button.dart';
import 'mini_map.dart';
import 'order_details.dart';

/// Opens the order tracking bottom sheet with mini-map, timeline, rider info
/// and bill summary.
Future<void> showOrderTrackingSheet(BuildContext context, Order order) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    builder: (_) => OrderTrackingSheet(order: order),
  );
}

/// Live bottom sheet showing map preview, status steps, rider, and bill.
class OrderTrackingSheet extends StatefulWidget {
  const OrderTrackingSheet({super.key, required this.order});

  final Order order;

  @override
  State<OrderTrackingSheet> createState() => _OrderTrackingSheetState();
}

class _OrderTrackingSheetState extends State<OrderTrackingSheet> {
  // Watches just this order doc so status updates appear live in the sheet.
  late final Stream<Order?> _orderStream = context
      .read<OrderService>()
      .watchOrder(widget.order.id);

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<Order?>(
      stream: _orderStream,
      initialData: widget.order,
      builder: (context, snapshot) {
        return _buildSheet(context, snapshot.data ?? widget.order);
      },
    );
  }

  Widget _buildSheet(BuildContext context, Order order) {
    final bottomInset = MediaQuery.paddingOf(context).bottom;
    final maxHeight = MediaQuery.sizeOf(context).height * 0.9;
    final hasDeliveryPoint = order.deliveryLat != 0 || order.deliveryLng != 0;
    final destination = hasDeliveryPoint
        ? LatLng(order.deliveryLat, order.deliveryLng)
        : null;

    return ConstrainedBox(
      constraints: BoxConstraints(maxHeight: maxHeight),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 2, 12, 10),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Track order',
                        style: GoogleFonts.poppins(
                          fontSize: 20,
                          fontWeight: FontWeight.w700,
                          color: AppColors.charcoal,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        'Tracking ID: ${order.trackingId}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: GoogleFonts.inter(
                          fontSize: 12,
                          fontWeight: FontWeight.w500,
                          color: AppColors.textSecondary,
                        ),
                      ),
                    ],
                  ),
                ),
                OrderStatusChip(status: order.status),
                const SizedBox(width: 2),
                SizedBox(
                  width: 36,
                  height: 36,
                  child: IconButton(
                    tooltip: 'Close',
                    padding: EdgeInsets.zero,
                    onPressed: () => Navigator.of(context).pop(),
                    icon: const Icon(
                      Icons.close_rounded,
                      color: AppColors.textSecondary,
                    ),
                  ),
                ),
              ],
            ),
          ),
          Flexible(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(20, 2, 20, 8),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  MiniMap(
                    destination: destination,
                    height: 160,
                    placeholderLabel:
                        'No delivery pin was saved for this order.',
                    showLabels: hasDeliveryPoint,
                  ),
                  const SizedBox(height: 16),
                  if (order.status == OrderStatuses.cancelled)
                    _CancelledBanner(order: order)
                  else
                    AppCard(
                      padding: const EdgeInsets.fromLTRB(16, 16, 16, 12),
                      child: _Timeline(order: order),
                    ),
                  if (order.riderName != null &&
                      order.riderName!.trim().isNotEmpty) ...[
                    const SizedBox(height: 12),
                    _RiderCard(order: order),
                  ] else if (order.status == OrderStatuses.pending) ...[
                    const SizedBox(height: 12),
                    AppCard(
                      padding: const EdgeInsets.all(14),
                      color: AppColors.mintLight,
                      shadow: false,
                      child: Row(
                        children: [
                          Container(
                            width: 40,
                            height: 40,
                            decoration: const BoxDecoration(
                              color: AppColors.mint,
                              shape: BoxShape.circle,
                            ),
                            child: const Icon(
                              Icons.delivery_dining_rounded,
                              color: AppColors.forest,
                              size: 21,
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Text(
                              'Waiting for a rider to accept your order.',
                              style: GoogleFonts.inter(
                                fontSize: 12.5,
                                height: 1.4,
                                fontWeight: FontWeight.w500,
                                color: AppColors.forestDark,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                  const SizedBox(height: 12),
                  AppCard(
                    padding: const EdgeInsets.all(14),
                    shadow: false,
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Container(
                          width: 38,
                          height: 38,
                          decoration: const BoxDecoration(
                            color: AppColors.mint,
                            shape: BoxShape.circle,
                          ),
                          child: const Icon(
                            Icons.location_on_rounded,
                            color: AppColors.forest,
                            size: 20,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Delivery address',
                                style: GoogleFonts.poppins(
                                  fontSize: 12.5,
                                  fontWeight: FontWeight.w600,
                                  color: AppColors.charcoal,
                                ),
                              ),
                              const SizedBox(height: 3),
                              Text(
                                order.deliveryAddress,
                                style: GoogleFonts.inter(
                                  fontSize: 12.5,
                                  height: 1.4,
                                  color: AppColors.textSecondary,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),
                  const SectionHeader(title: 'Bill summary'),
                  const SizedBox(height: 8),
                  AppCard(
                    padding: const EdgeInsets.all(16),
                    shadow: false,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        ...order.items.map(
                          (item) => Padding(
                            padding: const EdgeInsets.only(bottom: 8),
                            child: Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Container(
                                  constraints: const BoxConstraints(
                                    minWidth: 28,
                                  ),
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 7,
                                    vertical: 3,
                                  ),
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
                                  child: Text(
                                    '${item.name} (${item.unit})',
                                    style: GoogleFonts.inter(
                                      fontSize: 13,
                                      color: AppColors.charcoal,
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Text(
                                  formatMoney(item.lineTotal),
                                  style: GoogleFonts.inter(
                                    fontSize: 13,
                                    fontWeight: FontWeight.w600,
                                    color: AppColors.charcoal,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                        const Divider(height: 18),
                        _BillRow(
                          label: 'Subtotal',
                          value: formatMoney(order.subtotal),
                        ),
                        const SizedBox(height: 6),
                        _BillRow(
                          label: 'Delivery fee',
                          value: formatMoney(order.deliveryFee),
                        ),
                        const Divider(height: 20),
                        _BillRow(
                          label: 'Total',
                          value: formatMoney(order.total),
                          strong: true,
                        ),
                        const Divider(height: 20),
                        _BillRow(
                          label: 'Payment method',
                          value: order.paymentMethod == 'cod'
                              ? 'Cash on Delivery'
                              : 'Card (simulated)',
                        ),
                        const SizedBox(height: 6),
                        _BillRow(
                          label: 'Payment status',
                          value: PaymentStatuses.label(
                            order.effectivePaymentStatus,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
          Padding(
            padding: EdgeInsets.fromLTRB(20, 8, 20, bottomInset + 12),
            child: GradientButton(
              label: 'Done',
              height: 52,
              onPressed: () => Navigator.of(context).pop(),
            ),
          ),
        ],
      ),
    );
  }
}

class _BillRow extends StatelessWidget {
  const _BillRow({
    required this.label,
    required this.value,
    this.strong = false,
  });

  final String label;
  final String value;
  final bool strong;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: Text(
            label,
            style: strong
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
        const SizedBox(width: 10),
        Flexible(
          child: Text(
            value,
            textAlign: TextAlign.right,
            style: strong
                ? GoogleFonts.poppins(
                    fontSize: 18,
                    fontWeight: FontWeight.w700,
                    color: AppColors.forestDark,
                  )
                : GoogleFonts.inter(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w600,
                    color: AppColors.charcoal,
                  ),
          ),
        ),
      ],
    );
  }
}

class _RiderCard extends StatelessWidget {
  const _RiderCard({required this.order});

  final Order order;

  @override
  Widget build(BuildContext context) {
    final delivered = order.status == OrderStatuses.delivered;
    return AppCard(
      padding: const EdgeInsets.all(14),
      color: AppColors.forest,
      borderColor: AppColors.forest,
      child: Row(
        children: [
          Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.14),
              shape: BoxShape.circle,
            ),
            child: const Icon(
              Icons.delivery_dining_rounded,
              color: AppColors.limeBright,
              size: 24,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  delivered ? 'Delivered by' : 'Your rider',
                  style: GoogleFonts.inter(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w500,
                    color: Colors.white.withValues(alpha: 0.78),
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  order.riderName!.trim(),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: GoogleFonts.poppins(
                    fontSize: 15,
                    fontWeight: FontWeight.w600,
                    color: Colors.white,
                  ),
                ),
              ],
            ),
          ),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.14),
              borderRadius: BorderRadius.circular(16),
            ),
            child: Text(
              delivered ? 'Completed' : 'On the way',
              style: GoogleFonts.inter(
                fontSize: 11,
                fontWeight: FontWeight.w600,
                color: AppColors.limeBright,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _CancelledBanner extends StatelessWidget {
  const _CancelledBanner({required this.order});

  final Order order;

  @override
  Widget build(BuildContext context) {
    return AppCard(
      padding: const EdgeInsets.all(16),
      color: AppColors.errorSoft,
      borderColor: AppColors.error.withValues(alpha: 0.25),
      shadow: false,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Icon(Icons.cancel_rounded, color: AppColors.error, size: 24),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Order cancelled',
                  style: GoogleFonts.poppins(
                    fontSize: 15,
                    fontWeight: FontWeight.w600,
                    color: AppColors.charcoal,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  order.cancelledAt != null
                      ? 'This order was cancelled on ${_formatDateTime(order.cancelledAt!)}.'
                      : 'This order was cancelled.',
                  style: GoogleFonts.inter(
                    fontSize: 12.5,
                    height: 1.4,
                    color: AppColors.textSecondary,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _Timeline extends StatelessWidget {
  const _Timeline({required this.order});

  final Order order;

  @override
  Widget build(BuildContext context) {
    final status = order.status;
    final placedDone = true;
    final assignedDone =
        status == OrderStatuses.assigned || status == OrderStatuses.delivered;
    final deliveredDone = status == OrderStatuses.delivered;
    final riderName = order.riderName?.trim();

    return Column(
      children: [
        _TimelineStep(
          title: 'Order placed',
          subtitle: order.createdAt != null
              ? _formatDateTime(order.createdAt!)
              : 'We received your order',
          done: placedDone,
          active: status == OrderStatuses.pending,
          isLast: false,
          lineDone: assignedDone,
        ),
        _TimelineStep(
          title: 'Rider assigned',
          subtitle: assignedDone
              ? (riderName != null && riderName.isNotEmpty
                    ? '$riderName is handling your delivery'
                    : (order.assignedAt != null
                          ? _formatDateTime(order.assignedAt!)
                          : 'A rider is handling your delivery'))
              : 'Waiting for a rider to accept your order',
          done: assignedDone,
          active: status == OrderStatuses.assigned,
          isLast: false,
          lineDone: deliveredDone,
        ),
        _TimelineStep(
          title: 'Delivered',
          subtitle: deliveredDone
              ? (order.deliveredAt != null
                    ? _formatDateTime(order.deliveredAt!)
                    : 'Your order has arrived')
              : (status == OrderStatuses.assigned
                    ? 'Your rider is on the way'
                    : 'Not delivered yet'),
          done: deliveredDone,
          active: false,
          isLast: true,
          lineDone: false,
        ),
      ],
    );
  }
}

class _TimelineStep extends StatelessWidget {
  const _TimelineStep({
    required this.title,
    required this.subtitle,
    required this.done,
    required this.active,
    required this.isLast,
    required this.lineDone,
  });

  final String title;
  final String subtitle;
  final bool done;
  final bool active;
  final bool isLast;
  final bool lineDone;

  @override
  Widget build(BuildContext context) {
    final marker = Container(
      width: 28,
      height: 28,
      decoration: BoxDecoration(
        gradient: done ? AppColors.ctaGradient : null,
        color: done ? null : (active ? AppColors.mint : AppColors.fieldFill),
        shape: BoxShape.circle,
        border: Border.all(
          color: done
              ? Colors.transparent
              : (active ? AppColors.leaf : AppColors.borderStrong),
          width: 1.5,
        ),
      ),
      child: done
          ? TweenAnimationBuilder<double>(
              tween: Tween<double>(begin: 0.5, end: 1),
              duration: const Duration(milliseconds: 360),
              curve: Curves.easeOutBack,
              builder: (context, scale, child) =>
                  Transform.scale(scale: scale, child: child),
              child: const Icon(
                Icons.check_rounded,
                size: 17,
                color: Colors.white,
              ),
            )
          : active
          ? const Center(
              child: SizedBox(
                width: 9,
                height: 9,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    color: AppColors.leaf,
                    shape: BoxShape.circle,
                  ),
                ),
              ),
            )
          : null,
    );

    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Column(
            children: [
              marker,
              if (!isLast)
                Expanded(
                  child: Container(
                    width: 2.4,
                    margin: const EdgeInsets.symmetric(vertical: 3),
                    decoration: BoxDecoration(
                      color: lineDone ? AppColors.leaf : AppColors.border,
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Padding(
              padding: EdgeInsets.only(bottom: isLast ? 2 : 18),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: GoogleFonts.poppins(
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                      color: done || active
                          ? AppColors.charcoal
                          : AppColors.textSecondary,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    subtitle,
                    style: GoogleFonts.inter(
                      fontSize: 12,
                      height: 1.35,
                      color: AppColors.textSecondary,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

String _formatDateTime(DateTime value) {
  const months = [
    'Jan',
    'Feb',
    'Mar',
    'Apr',
    'May',
    'Jun',
    'Jul',
    'Aug',
    'Sep',
    'Oct',
    'Nov',
    'Dec',
  ];
  final local = value.toLocal();
  final hour = local.hour % 12 == 0 ? 12 : local.hour % 12;
  final minute = local.minute.toString().padLeft(2, '0');
  final period = local.hour >= 12 ? 'PM' : 'AM';
  return '${local.day} ${months[local.month - 1]}, $hour:$minute $period';
}
