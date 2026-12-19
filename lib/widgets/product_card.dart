import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';

import '../app_routes.dart';
import '../models/product.dart';
import '../providers/cart_provider.dart';
import '../theme/app_colors.dart';
import '../utils/formatters.dart';
import 'app_card.dart';
import 'product_image.dart';
import 'quick_add_sheet.dart';

/// Shared Hero tag between the product grid card and the detail page.
String productHeroTag(Product product) {
  return 'product-${product.id.isNotEmpty ? product.id : product.name}';
}

/// Product card used by the Home and Shop grids.
///
/// Tapping the card opens the product detail page; the "+" button opens the
/// quick-add bottom sheet.
class ProductCard extends StatelessWidget {
  const ProductCard({
    super.key,
    required this.product,
    this.heroEnabled = true,
  });

  final Product product;
  final bool heroEnabled;

  @override
  Widget build(BuildContext context) {
    final quantity = context.select<CartProvider, double?>(
      (cart) => cart.itemFor(product)?.quantity,
    );

    void openDetail() {
      Navigator.of(context)
          .pushNamed(AppRoutes.productDetail, arguments: product);
    }

    Widget image = ProductImage(
      product: product,
      fit: BoxFit.contain,
      radius: 18,
      padding: 6,
    );
    if (heroEnabled) {
      image = Hero(tag: productHeroTag(product), child: image);
    }

    return AppCard(
      padding: EdgeInsets.zero,
      radius: 22,
      onTap: openDetail,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Stack(
              children: [
                Positioned.fill(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(10, 10, 10, 2),
                    child: image,
                  ),
                ),
                if (quantity != null && quantity > 0)
                  Positioned(
                    top: 10,
                    left: 10,
                    child: Container(
                      constraints: const BoxConstraints(maxWidth: 112),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.94),
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(color: AppColors.mint),
                        boxShadow: const [
                          BoxShadow(
                            color: Color(0x140B1F10),
                            blurRadius: 8,
                            offset: Offset(0, 3),
                          ),
                        ],
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(
                            Icons.check_circle_rounded,
                            size: 13,
                            color: AppColors.leaf,
                          ),
                          const SizedBox(width: 4),
                          Flexible(
                            child: Text(
                              formatQuantityWithUnit(quantity, product.unit),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: GoogleFonts.inter(
                                fontSize: 10.5,
                                fontWeight: FontWeight.w600,
                                color: AppColors.forestDark,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 4, 12, 12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  product.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: GoogleFonts.poppins(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    color: AppColors.charcoal,
                    height: 1.25,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  'per ${product.unit}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: GoogleFonts.inter(
                    fontSize: 11.5,
                    color: AppColors.textSecondary,
                  ),
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        formatMoney(product.price),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: GoogleFonts.poppins(
                          fontSize: 14.5,
                          fontWeight: FontWeight.w700,
                          color: AppColors.forestDark,
                        ),
                      ),
                    ),
                    const SizedBox(width: 6),
                    _AddButton(
                      onTap: () => showQuickAddSheet(context, product),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _AddButton extends StatelessWidget {
  const _AddButton({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: 'Add to cart',
      child: Material(
        color: Colors.transparent,
        child: Ink(
          width: 34,
          height: 34,
          decoration: BoxDecoration(
            gradient: AppColors.ctaGradient,
            borderRadius: BorderRadius.circular(12),
            boxShadow: [
              BoxShadow(
                color: AppColors.leaf.withValues(alpha: 0.3),
                blurRadius: 10,
                offset: const Offset(0, 4),
              ),
            ],
          ),
          child: InkWell(
            onTap: onTap,
            borderRadius: BorderRadius.circular(12),
            child: const Icon(Icons.add_rounded, color: Colors.white, size: 21),
          ),
        ),
      ),
    );
  }
}
