import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';

import '../models/order.dart';
import '../theme/app_colors.dart';
import '../utils/formatters.dart';
import '../widgets/app_card.dart';
import '../widgets/gradient_app_bar.dart';
import '../widgets/gradient_button.dart';
import '../widgets/motion.dart';
import '../widgets/state_views.dart';
import '../widgets/tracking_sheet.dart';
import 'customer/customer_shell.dart';

/// Confirmation screen shown right after a customer places an order.
class OrderSuccessScreen extends StatelessWidget {
  const OrderSuccessScreen({super.key, this.order});

  final Order? order;

  @override
  Widget build(BuildContext context) {
    final placedOrder = order;
    if (placedOrder == null) {
      return Scaffold(
        backgroundColor: AppColors.background,
        appBar: const GradientAppBar(
          title: 'Order placed',
          automaticallyImplyLeading: false,
        ),
        body: const SafeArea(
          top: false,
          child: AppEmptyState(
            icon: Icons.receipt_long_outlined,
            title: 'Order details unavailable',
            message: 'The order details could not be loaded.',
          ),
        ),
      );
    }

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light.copyWith(
        statusBarColor: Colors.transparent,
        systemNavigationBarColor: AppColors.surface,
        systemNavigationBarIconBrightness: Brightness.dark,
      ),
      child: Scaffold(
        backgroundColor: AppColors.background,
        body: ListView(
          padding: EdgeInsets.zero,
          physics: const BouncingScrollPhysics(),
          children: [
            _SuccessHeader(order: placedOrder),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 18, 16, 32),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const SectionHeader(title: 'Items'),
                  const SizedBox(height: 8),
                  AppCard(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      children: [
                        for (var i = 0; i < placedOrder.items.length; i++) ...[
                          _ItemRow(item: placedOrder.items[i]),
                          if (i < placedOrder.items.length - 1)
                            const Divider(height: 18),
                        ],
                      ],
                    ),
                  ),
                  const SizedBox(height: 18),
                  const SectionHeader(title: 'Bill summary'),
                  const SizedBox(height: 8),
                  AppCard(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      children: [
                        _SummaryRow(
                          label: 'Subtotal',
                          value: formatMoney(placedOrder.subtotal),
                        ),
                        const SizedBox(height: 7),
                        _SummaryRow(
                          label: 'Delivery fee',
                          value: formatMoney(placedOrder.deliveryFee),
                        ),
                        const Divider(height: 22),
                        _SummaryRow(
                          label: 'Total',
                          value: formatMoney(placedOrder.total),
                          emphasize: true,
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 18),
                  const SectionHeader(title: 'Order details'),
                  const SizedBox(height: 8),
                  AppCard(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      children: [
                        _SummaryRow(
                          label: 'Payment method',
                          value: placedOrder.paymentMethod == 'cod'
                              ? 'Cash on Delivery'
                              : 'Card (simulated)',
                        ),
                        const SizedBox(height: 7),
                        _SummaryRow(
                          label: 'Payment status',
                          value: PaymentStatuses.label(
                            placedOrder.effectivePaymentStatus,
                          ),
                        ),
                        const SizedBox(height: 7),
                        _SummaryRow(
                          label: 'Phone',
                          value: placedOrder.customerPhone,
                        ),
                        const SizedBox(height: 7),
                        _SummaryRow(
                          label: 'Delivery address',
                          value: placedOrder.deliveryAddress,
                        ),
                        const SizedBox(height: 7),
                        _SummaryRow(
                          label: 'Billing address',
                          value: placedOrder.billingAddress,
                        ),
                        const SizedBox(height: 7),
                        _SummaryRow(
                          label: 'Distance',
                          value: formatDistance(placedOrder.distanceKm),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 22),
                  GradientButton(
                    label: 'Continue shopping',
                    icon: Icons.storefront_outlined,
                    onPressed: () {
                      CustomerShell.requestTab(CustomerShell.shopPage);
                      Navigator.of(context).popUntil((route) => route.isFirst);
                    },
                  ),
                  const SizedBox(height: 10),
                  OutlinedButton.icon(
                    onPressed: () =>
                        showOrderTrackingSheet(context, placedOrder),
                    icon: const Icon(Icons.local_shipping_outlined),
                    label: const Text('Track order'),
                  ),
                  const SizedBox(height: 6),
                  TextButton(
                    onPressed: () {
                      CustomerShell.requestTab(CustomerShell.homeTab);
                      Navigator.of(context).popUntil((route) => route.isFirst);
                    },
                    child: const Text('Back to home'),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _SuccessHeader extends StatefulWidget {
  const _SuccessHeader({required this.order});

  final Order order;

  @override
  State<_SuccessHeader> createState() => _SuccessHeaderState();
}

class _SuccessHeaderState extends State<_SuccessHeader>
    with SingleTickerProviderStateMixin {
  late final AnimationController _pulseController;
  bool _pulseStarted = false;

  @override
  void initState() {
    super.initState();
    _pulseController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 620),
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (prefersReducedMotion(context)) {
      _pulseController.value = 1;
    }
  }

  void _startPulse() {
    if (_pulseStarted || !mounted || prefersReducedMotion(context)) {
      return;
    }
    _pulseStarted = true;
    _pulseController.forward(from: 0);
  }

  @override
  void dispose() {
    _pulseController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final order = widget.order;
    final reduceMotion = prefersReducedMotion(context);
    return Container(
      width: double.infinity,
      decoration: const BoxDecoration(
        gradient: AppColors.headerGradient,
        borderRadius: BorderRadius.vertical(bottom: Radius.circular(34)),
        boxShadow: [
          BoxShadow(
            color: Color(0x33206A2A),
            blurRadius: 22,
            offset: Offset(0, 10),
          ),
        ],
      ),
      child: SafeArea(
        bottom: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(22, 26, 22, 26),
          child: Column(
            children: [
              TweenAnimationBuilder<double>(
                tween: Tween<double>(begin: reduceMotion ? 1 : 0.4, end: 1),
                duration: reduceMotion
                    ? Duration.zero
                    : const Duration(milliseconds: 460),
                curve: Curves.easeOutBack,
                onEnd: _startPulse,
                builder: (context, scale, child) {
                  return Transform.scale(
                    key: const ValueKey('success-badge-pop'),
                    scale: scale,
                    child: child,
                  );
                },
                child: _SuccessBadge(pulse: _pulseController),
              ),
              const SizedBox(height: 16),
              Text(
                'Order placed successfully',
                textAlign: TextAlign.center,
                style: GoogleFonts.poppins(
                  fontSize: 23,
                  fontWeight: FontWeight.w700,
                  color: Colors.white,
                  height: 1.2,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                'Tracking ID: ${order.trackingId}',
                textAlign: TextAlign.center,
                style: GoogleFonts.inter(
                  fontSize: 13.5,
                  fontWeight: FontWeight.w600,
                  color: Colors.white.withValues(alpha: 0.9),
                ),
              ),
              const SizedBox(height: 10),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 7,
                ),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(
                      Icons.schedule_rounded,
                      size: 15,
                      color: AppColors.limeBright,
                    ),
                    const SizedBox(width: 6),
                    Flexible(
                      child: Text(
                        'Status: Pending - waiting for a rider',
                        textAlign: TextAlign.center,
                        style: GoogleFonts.inter(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w500,
                          color: AppColors.limeBright,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SuccessBadge extends StatelessWidget {
  const _SuccessBadge({required this.pulse});

  final Animation<double> pulse;

  @override
  Widget build(BuildContext context) {
    final badge = Container(
      width: 92,
      height: 92,
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.16),
        shape: BoxShape.circle,
        border: Border.all(
          color: Colors.white.withValues(alpha: 0.3),
          width: 1.5,
        ),
      ),
      alignment: Alignment.center,
      child: Container(
        width: 72,
        height: 72,
        decoration: const BoxDecoration(
          color: Colors.white,
          shape: BoxShape.circle,
        ),
        child: const Icon(Icons.check_rounded, color: AppColors.leaf, size: 42),
      ),
    );

    return SizedBox(
      width: 92,
      height: 92,
      child: AnimatedBuilder(
        animation: pulse,
        child: badge,
        builder: (context, child) {
          final t = pulse.value.clamp(0.0, 1.0);
          if (t <= 0 || t >= 1) {
            return child!;
          }
          final ringScale = 1 + 0.65 * Curves.easeOutCubic.transform(t);
          final ringOpacity = (1 - t) * 0.6;
          final pulseScale = 1 + 0.075 * math.sin(math.pi * t);
          return Stack(
            alignment: Alignment.center,
            clipBehavior: Clip.none,
            children: [
              Opacity(
                opacity: ringOpacity,
                child: Transform.scale(
                  scale: ringScale,
                  child: Container(
                    key: const ValueKey('success-pulse-ring'),
                    width: 92,
                    height: 92,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      border: Border.all(color: Colors.white, width: 2.5),
                    ),
                  ),
                ),
              ),
              Transform.scale(
                key: const ValueKey('success-badge-pulse'),
                scale: pulseScale,
                child: child,
              ),
            ],
          );
        },
      ),
    );
  }
}

class _ItemRow extends StatelessWidget {
  const _ItemRow({required this.item});

  final OrderItem item;

  @override
  Widget build(BuildContext context) {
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
                '${formatMoney(item.unitPrice)} per ${item.unit}',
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
}

class _SummaryRow extends StatelessWidget {
  const _SummaryRow({
    required this.label,
    required this.value,
    this.emphasize = false,
  });

  final String label;
  final String value;
  final bool emphasize;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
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
            style: emphasize
                ? GoogleFonts.poppins(
                    fontSize: 18,
                    fontWeight: FontWeight.w700,
                    color: AppColors.forestDark,
                  )
                : GoogleFonts.inter(
                    fontSize: 13,
                    fontWeight: FontWeight.w500,
                    color: AppColors.charcoal,
                    height: 1.35,
                  ),
          ),
        ),
      ],
    );
  }
}
