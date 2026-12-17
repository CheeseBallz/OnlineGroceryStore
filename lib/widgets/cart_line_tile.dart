import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';

import '../models/cart_item.dart';
import '../providers/cart_provider.dart';
import '../theme/app_colors.dart';
import '../utils/cart_actions.dart';
import '../utils/formatters.dart';
import 'product_image.dart';

/// One cart line with product thumbnail, steppers, line total and remove.
class CartLineTile extends StatelessWidget {
  const CartLineTile({super.key, required this.item, this.compact = false});

  final CartItem item;
  final bool compact;

  Future<void> _confirmRemove(BuildContext context) async {
    final shouldRemove = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          title: const Text('Remove item?'),
          content: Text('Remove ${item.product.name} from your cart?'),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(false),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () => Navigator.of(dialogContext).pop(true),
              child: const Text('Remove'),
            ),
          ],
        );
      },
    );

    if (shouldRemove == true && context.mounted) {
      context.read<CartProvider>().removeItem(item.product);
    }
  }

  void _decrease(BuildContext context) {
    final lower = cartStepDown(item.quantity);
    if (lower == null) {
      return;
    }
    updateCartQuantity(context, item.product, lower);
  }

  void _increase(BuildContext context) {
    final upper = cartStepUp(item.quantity);
    if (upper == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Total quantity for this item cannot exceed 100.'),
        ),
      );
      return;
    }
    final ok = updateCartQuantity(context, item.product, upper);
    if (!ok) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Total quantity for this item cannot exceed 100.'),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final cart = context.read<CartProvider>();
    final product = item.product;
    final lineTotal = cart.lineTotal(item);
    final lower = cartStepDown(item.quantity);
    final upper = cartStepUp(item.quantity);
    final imageSize = compact ? 54.0 : 68.0;

    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        ProductImage(
          product: product,
          size: imageSize,
          radius: 16,
          fit: BoxFit.contain,
          padding: 4,
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          product.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: GoogleFonts.poppins(
                            fontSize: compact ? 13.5 : 15,
                            fontWeight: FontWeight.w600,
                            color: AppColors.charcoal,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          '${formatMoney(product.price)} / ${product.unit}',
                          style: GoogleFonts.inter(
                            fontSize: 12,
                            fontWeight: FontWeight.w400,
                            color: AppColors.textSecondary,
                          ),
                        ),
                      ],
                    ),
                  ),
                  SizedBox(
                    width: 32,
                    height: 32,
                    child: IconButton(
                      tooltip: 'Remove ${product.name}',
                      padding: EdgeInsets.zero,
                      onPressed: () => _confirmRemove(context),
                      icon: const Icon(
                        Icons.delete_outline_rounded,
                        size: 19,
                        color: AppColors.textSecondary,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  _MiniStepButton(
                    icon: Icons.remove_rounded,
                    tooltip: 'Decrease quantity',
                    onTap: lower == null ? null : () => _decrease(context),
                  ),
                  Container(
                    constraints: const BoxConstraints(minWidth: 52),
                    padding: const EdgeInsets.symmetric(horizontal: 10),
                    alignment: Alignment.center,
                    child: Text(
                      '${formatQuantity(item.quantity)} ${product.unit}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: GoogleFonts.poppins(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w600,
                        color: AppColors.charcoal,
                      ),
                    ),
                  ),
                  _MiniStepButton(
                    icon: Icons.add_rounded,
                    tooltip: 'Increase quantity',
                    onTap: upper == null ? null : () => _increase(context),
                  ),
                  const Spacer(),
                  Text(
                    formatMoney(lineTotal),
                    style: GoogleFonts.poppins(
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                      color: AppColors.forestDark,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _MiniStepButton extends StatelessWidget {
  const _MiniStepButton({
    required this.icon,
    required this.tooltip,
    required this.onTap,
  });

  final IconData icon;
  final String tooltip;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final enabled = onTap != null;
    return Tooltip(
      message: tooltip,
      child: Material(
        color: enabled ? AppColors.mint : AppColors.fieldFill,
        shape: const CircleBorder(),
        child: InkWell(
          onTap: onTap,
          customBorder: const CircleBorder(),
          child: SizedBox(
            width: 30,
            height: 30,
            child: Icon(
              icon,
              size: 17,
              color: enabled ? AppColors.forest : AppColors.textHint,
            ),
          ),
        ),
      ),
    );
  }
}
