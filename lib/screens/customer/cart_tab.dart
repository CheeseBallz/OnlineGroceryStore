import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';

import '../../providers/cart_provider.dart';
import '../../theme/app_colors.dart';
import '../../theme/layout_metrics.dart';
import '../../utils/formatters.dart';
import '../../widgets/app_card.dart';
import '../../widgets/cart_line_tile.dart';
import '../../widgets/gradient_button.dart';
import '../../widgets/state_views.dart';

/// Full-screen cart tab embedded in the customer shell.
class CartTab extends StatelessWidget {
  const CartTab({
    super.key,
    required this.onBrowseShop,
    required this.onCheckout,
  });

  final VoidCallback onBrowseShop;
  final VoidCallback onCheckout;

  @override
  Widget build(BuildContext context) {
    final cart = context.watch<CartProvider>();
    final totalQty = cart.items.fold<double>(
      0,
      (sum, item) => sum + item.quantity,
    );

    return ColoredBox(
      color: AppColors.background,
      child: Padding(
        padding: EdgeInsets.only(bottom: customerFloatingContentInset(context)),
        child: Column(
          children: [
            _CartHeader(totalQty: totalQty, lineCount: cart.itemCount),
            Expanded(
              child: cart.isEmpty
                  ? AppEmptyState(
                      emoji: '🛒',
                      title: 'Your cart is empty',
                      message: 'Add fresh groceries from the shop and they will show up here.',
                      actionLabel: 'Browse products',
                      onAction: onBrowseShop,
                    )
                  : ListView.separated(
                      padding: const EdgeInsets.fromLTRB(16, 16, 16, 16),
                      itemCount: cart.items.length,
                      separatorBuilder: (_, _) => const SizedBox(height: 12),
                      itemBuilder: (context, index) => AppCard(
                        padding: const EdgeInsets.all(14),
                        child: CartLineTile(item: cart.items[index]),
                      ),
                    ),
            ),
            if (!cart.isEmpty) _CartTotalsBar(onCheckout: onCheckout),
          ],
        ),
      ),
    );
  }
}

class _CartHeader extends StatelessWidget {
  const _CartHeader({required this.totalQty, required this.lineCount});

  final double totalQty;
  final int lineCount;

  @override
  Widget build(BuildContext context) {
    final subtitle = lineCount == 0
        ? 'Fresh picks, ready when you are'
        : '${formatQuantity(totalQty)} ${totalQty == 1 ? 'item' : 'items'} in ${lineCount == 1 ? '1 product' : '$lineCount products'}';
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light.copyWith(
        statusBarColor: Colors.transparent,
      ),
      child: Container(
        decoration: const BoxDecoration(
          gradient: AppColors.headerGradient,
          borderRadius: BorderRadius.vertical(bottom: Radius.circular(30)),
          boxShadow: [
            BoxShadow(
              color: Color(0x29206A2A),
              blurRadius: 20,
              offset: Offset(0, 8),
            ),
          ],
        ),
        child: SafeArea(
          bottom: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(18, 12, 18, 18),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'My cart',
                        style: GoogleFonts.poppins(
                          fontSize: 25,
                          fontWeight: FontWeight.w700,
                          color: Colors.white,
                          height: 1.15,
                          letterSpacing: -0.3,
                        ),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        subtitle,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: GoogleFonts.inter(
                          fontSize: 12.5,
                          color: Colors.white.withValues(alpha: 0.82),
                        ),
                      ),
                    ],
                  ),
                ),
                Container(
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.14),
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(
                    Icons.shopping_bag_rounded,
                    color: AppColors.limeBright,
                    size: 23,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _CartTotalsBar extends StatelessWidget {
  const _CartTotalsBar({required this.onCheckout});

  final VoidCallback onCheckout;

  @override
  Widget build(BuildContext context) {
    final cart = context.watch<CartProvider>();
    final total = cart.subtotal;

    return Container(
      key: const ValueKey('cart-totals-bar'),
      padding: const EdgeInsets.fromLTRB(18, 14, 18, 14),
      decoration: const BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
        border: Border(top: BorderSide(color: AppColors.border, width: 1)),
        boxShadow: [
          BoxShadow(
            color: Color(0x140B1F10),
            blurRadius: 20,
            offset: Offset(0, -6),
          ),
        ],
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              Text(
                'Subtotal',
                style: GoogleFonts.inter(
                  fontSize: 13,
                  fontWeight: FontWeight.w500,
                  color: AppColors.textSecondary,
                ),
              ),
              const Spacer(),
              Text(
                formatMoney(cart.subtotal),
                style: GoogleFonts.inter(
                  fontSize: 13.5,
                  fontWeight: FontWeight.w600,
                  color: AppColors.charcoal,
                ),
              ),
            ],
          ),
          const SizedBox(height: 5),
          Row(
            children: [
              Text(
                'Delivery fee',
                style: GoogleFonts.inter(
                  fontSize: 13,
                  fontWeight: FontWeight.w500,
                  color: AppColors.textSecondary,
                ),
              ),
              const Spacer(),
              Text(
                'Calculated at checkout',
                style: GoogleFonts.inter(
                  fontSize: 12,
                  fontWeight: FontWeight.w500,
                  color: AppColors.textSecondary,
                ),
              ),
            ],
          ),
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 10),
            child: Divider(height: 1),
          ),
          Row(
            children: [
              Text(
                'Total',
                style: GoogleFonts.poppins(
                  fontSize: 15,
                  fontWeight: FontWeight.w600,
                  color: AppColors.charcoal,
                ),
              ),
              const Spacer(),
              AnimatedSwitcher(
                duration: const Duration(milliseconds: 200),
                transitionBuilder: (child, animation) => FadeTransition(
                  opacity: animation,
                  child: SlideTransition(
                    position: Tween<Offset>(
                      begin: const Offset(0, 0.4),
                      end: Offset.zero,
                    ).animate(animation),
                    child: child,
                  ),
                ),
                child: Text(
                  formatMoney(total),
                  key: ValueKey<String>(
                    'cart-total-${total.toStringAsFixed(2)}',
                  ),
                  style: GoogleFonts.poppins(
                    fontSize: 20,
                    fontWeight: FontWeight.w700,
                    color: AppColors.forestDark,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          GradientButton(
            label: 'Proceed to checkout',
            icon: Icons.arrow_forward_rounded,
            height: 52,
            onPressed: onCheckout,
          ),
        ],
      ),
    );
  }
}
