import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';

import '../models/product.dart';
import '../providers/cart_provider.dart';
import '../theme/app_colors.dart';
import '../utils/formatters.dart';
import 'gradient_button.dart';
import 'product_image.dart';
import 'quantity_input.dart';

/// Compact bottom sheet opened by the "+" button on product cards.
Future<void> showQuickAddSheet(BuildContext context, Product product) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    builder: (_) => QuickAddSheet(product: product),
  );
}

class QuickAddSheet extends StatefulWidget {
  const QuickAddSheet({super.key, required this.product});

  final Product product;

  @override
  State<QuickAddSheet> createState() => _QuickAddSheetState();
}

class _QuickAddSheetState extends State<QuickAddSheet> {
  double? _quantity;
  String? _submitError;

  @override
  Widget build(BuildContext context) {
    final cart = context.watch<CartProvider>();
    final product = widget.product;
    final existing = cart.itemFor(product)?.quantity ?? 0;
    final remaining = 100 - existing;
    final maxed = remaining <= 0;
    final total = product.price * (_quantity ?? 0);

    return Padding(
      padding: EdgeInsets.fromLTRB(
        20,
        4,
        20,
        MediaQuery.viewInsetsOf(context).bottom + 20,
      ),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                ProductImage(
                  product: product,
                  size: 76,
                  radius: 20,
                  padding: 6,
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        product.name,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: GoogleFonts.poppins(
                          fontSize: 19,
                          fontWeight: FontWeight.w700,
                          color: AppColors.charcoal,
                          height: 1.2,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        '${formatMoney(product.price)} per ${product.unit}',
                        style: GoogleFonts.inter(
                          fontSize: 13.5,
                          fontWeight: FontWeight.w500,
                          color: AppColors.textSecondary,
                        ),
                      ),
                      if (existing > 0) ...[
                        const SizedBox(height: 8),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 5,
                          ),
                          decoration: BoxDecoration(
                            color: AppColors.mint,
                            borderRadius: BorderRadius.circular(20),
                          ),
                          child: Text(
                            'In cart: ${formatQuantityWithUnit(existing, product.unit)}',
                            style: GoogleFonts.inter(
                              fontSize: 11.5,
                              fontWeight: FontWeight.w600,
                              color: AppColors.forest,
                            ),
                          ),
                        ),
                      ],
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
            const SizedBox(height: 20),
            Text(
              'Quantity',
              style: GoogleFonts.poppins(
                fontSize: 13.5,
                fontWeight: FontWeight.w600,
                color: AppColors.charcoal,
              ),
            ),
            const SizedBox(height: 10),
            if (maxed)
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: AppColors.warningSoft,
                  borderRadius: BorderRadius.circular(18),
                ),
                child: Text(
                  'You already have the maximum quantity '
                  '(${formatQuantityWithUnit(100, product.unit)}) of this '
                  'item in your cart.',
                  style: GoogleFonts.inter(
                    fontSize: 12.5,
                    height: 1.4,
                    fontWeight: FontWeight.w500,
                    color: AppColors.warningText,
                  ),
                ),
              )
            else
              QuantityInput(
                key: ValueKey('quick-add-${product.id}-$existing'),
                unit: product.unit,
                existingQuantity: existing,
                maxQuantity: remaining,
                initialQuantity: remaining >= 1 ? 1 : remaining,
                onChanged: (value) {
                  setState(() {
                    _quantity = value;
                    _submitError = null;
                  });
                },
              ),
            const SizedBox(height: 18),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
              decoration: BoxDecoration(
                gradient: AppColors.softMintGradient,
                borderRadius: BorderRadius.circular(20),
                border: Border.all(color: AppColors.border),
              ),
              child: Row(
                children: [
                  Text(
                    'Total',
                    style: GoogleFonts.inter(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w500,
                      color: AppColors.textSecondary,
                    ),
                  ),
                  const Spacer(),
                  AnimatedSwitcher(
                    duration: const Duration(milliseconds: 200),
                    transitionBuilder: (child, animation) => FadeTransition(
                      opacity: animation,
                      child: SizeTransition(
                        sizeFactor: animation,
                        alignment: AlignmentDirectional(-1.0, -1.0),
                        child: child,
                      ),
                    ),
                    child: Text(
                      formatMoney(total),
                      key: ValueKey<String>(
                        'quick-total-${total.toStringAsFixed(2)}',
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
            ),
            if (_submitError != null) ...[
              const SizedBox(height: 10),
              Text(
                _submitError!,
                style: GoogleFonts.inter(
                  fontSize: 12,
                  fontWeight: FontWeight.w500,
                  color: AppColors.error,
                ),
              ),
            ],
            const SizedBox(height: 18),
            GradientButton(
              label: 'Add to cart',
              icon: Icons.add_shopping_cart_rounded,
              onPressed: () {
                if (maxed || _quantity == null) {
                  return;
                }
                final qty = _quantity!;
                final ok = cart.addItem(product, qty);
                if (!ok) {
                  setState(() {
                    _submitError = 'Could not add that quantity. Please check and try again.';
                  });
                  return;
                }
                final messenger = ScaffoldMessenger.of(context);
                Navigator.of(context).pop();
                messenger.showSnackBar(
                  SnackBar(
                    content: Text(
                      'Added ${formatQuantityWithUnit(qty, product.unit)} of '
                      '${product.name} to the cart.',
                    ),
                  ),
                );
              },
            ),
          ],
        ),
      ),
    );
  }
}
