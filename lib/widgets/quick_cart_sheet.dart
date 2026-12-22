import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';

import '../app_routes.dart';
import '../providers/cart_provider.dart';
import '../theme/app_colors.dart';
import '../utils/formatters.dart';
import 'app_card.dart';
import 'cart_line_tile.dart';
import 'gradient_button.dart';
import 'state_views.dart';

/// Quick cart preview opened from the floating cart bar on the Shop tab.
Future<void> showQuickCartSheet(
  BuildContext context, {
  VoidCallback? onOpenCart,
  VoidCallback? onCheckout,
}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    builder: (sheetContext) {
      return QuickCartSheet(
        onOpenCart: onOpenCart == null
            ? null
            : () {
                Navigator.of(sheetContext).pop();
                onOpenCart();
              },
        onCheckout: onCheckout == null
            ? null
            : () {
                Navigator.of(sheetContext).pop();
                onCheckout();
              },
      );
    },
  );
}

class QuickCartSheet extends StatelessWidget {
  const QuickCartSheet({super.key, this.onOpenCart, this.onCheckout});

  final VoidCallback? onOpenCart;
  final VoidCallback? onCheckout;

  void _closeThen(BuildContext context, String routeName) {
    final navigator = Navigator.of(context);
    navigator.pop();
    navigator.pushNamed(routeName);
  }

  @override
  Widget build(BuildContext context) {
    final cart = context.watch<CartProvider>();
    final bottomInset = MediaQuery.paddingOf(context).bottom;
    final maxHeight = MediaQuery.sizeOf(context).height * 0.72;
    final totalQty = cart.items.fold<double>(
      0,
      (sum, item) => sum + item.quantity,
    );

    return ConstrainedBox(
      constraints: BoxConstraints(maxHeight: maxHeight),
      child: Padding(
        padding: EdgeInsets.fromLTRB(20, 4, 20, bottomInset + 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Your cart',
                        style: GoogleFonts.poppins(
                          fontSize: 19,
                          fontWeight: FontWeight.w700,
                          color: AppColors.charcoal,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        cart.isEmpty
                            ? 'Nothing added yet'
                            : '${formatQuantity(totalQty)} ${totalQty == 1 ? 'item' : 'items'} ready for checkout',
                        style: GoogleFonts.inter(
                          fontSize: 12.5,
                          color: AppColors.textSecondary,
                        ),
                      ),
                    ],
                  ),
                ),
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
            const SizedBox(height: 12),
            if (cart.isEmpty)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 28),
                child: AppEmptyState(
                  emoji: '🛒',
                  title: 'Your cart is empty',
                  message: 'Tap + on any product to add it to your cart.',
                ),
              )
            else ...[
              Flexible(
                child: ListView.separated(
                  shrinkWrap: true,
                  padding: const EdgeInsets.only(bottom: 8),
                  itemCount: cart.items.length,
                  separatorBuilder: (_, _) => const Divider(height: 18),
                  itemBuilder: (context, index) =>
                      CartLineTile(item: cart.items[index], compact: true),
                ),
              ),
              const SizedBox(height: 10),
              AppCard(
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 14,
                ),
                color: AppColors.mintLight,
                shadow: false,
                radius: 20,
                child: Row(
                  children: [
                    Text(
                      'Subtotal',
                      style: GoogleFonts.inter(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w500,
                        color: AppColors.textSecondary,
                      ),
                    ),
                    const Spacer(),
                    Text(
                      formatMoney(cart.subtotal),
                      style: GoogleFonts.poppins(
                        fontSize: 18,
                        fontWeight: FontWeight.w700,
                        color: AppColors.forestDark,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 14),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      onPressed:
                          onOpenCart ??
                          () => _closeThen(context, AppRoutes.cart),
                      child: const Text('Open cart'),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    flex: 2,
                    child: GradientButton(
                      label: 'Checkout',
                      height: 52,
                      icon: Icons.arrow_forward_rounded,
                      onPressed:
                          onCheckout ??
                          () => _closeThen(context, AppRoutes.checkout),
                    ),
                  ),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }
}
