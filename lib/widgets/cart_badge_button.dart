import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../app_routes.dart';
import '../providers/cart_provider.dart';

/// Cart icon with a Material 3 badge.
///
/// Uses `context.select` so only this small widget rebuilds when the number of
/// cart lines changes.
class CartBadgeButton extends StatelessWidget {
  const CartBadgeButton({super.key});

  @override
  Widget build(BuildContext context) {
    final itemCount = context.select<CartProvider, int>(
      (cart) => cart.itemCount,
    );

    return IconButton(
      tooltip: 'Cart',
      onPressed: () {
        Navigator.of(context).pushNamed(AppRoutes.cart);
      },
      icon: Badge(
        isLabelVisible: itemCount > 0,
        label: Text('$itemCount'),
        child: const Icon(Icons.shopping_cart_outlined),
      ),
    );
  }
}
