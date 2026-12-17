import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../app_routes.dart';
import '../providers/cart_provider.dart';
import '../utils/formatters.dart';
import '../widgets/cart_badge_button.dart';

class StoreMenuScreen extends StatelessWidget {
  const StoreMenuScreen({super.key});

  void _openCheckout(BuildContext context) {
    final cart = context.read<CartProvider>();
    if (cart.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Your cart is empty. Add items before checking out.'),
        ),
      );
      return;
    }
    Navigator.of(context).pushNamed(AppRoutes.checkout);
  }

  @override
  Widget build(BuildContext context) {
    final cart = context.watch<CartProvider>();

    return Scaffold(
      appBar: AppBar(
        title: const Text('Store'),
        actions: const [CartBadgeButton()],
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Card(
              child: ListTile(
                leading: const Icon(Icons.shopping_basket_outlined),
                title: const Text('Your cart'),
                subtitle: Text(
                  cart.isEmpty
                      ? 'Empty'
                      : '${cart.itemCount} '
                            '${cart.itemCount == 1 ? 'line' : 'lines'} - '
                            '${formatMoney(cart.subtotal)} subtotal',
                ),
              ),
            ),
            const SizedBox(height: 12),
            Card(
              child: Column(
                children: [
                  ListTile(
                    leading: const Icon(Icons.search),
                    title: const Text('Search & Add'),
                    subtitle: const Text('Find an item by name'),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: () {
                      Navigator.of(context).pushNamed(AppRoutes.searchAdd);
                    },
                  ),
                  const Divider(height: 1),
                  ListTile(
                    leading: const Icon(Icons.list_alt),
                    title: const Text('Add from Menu'),
                    subtitle: const Text('Browse all catalog items'),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: () {
                      Navigator.of(context).pushNamed(AppRoutes.menuAdd);
                    },
                  ),
                  const Divider(height: 1),
                  ListTile(
                    leading: const Icon(Icons.shopping_cart_outlined),
                    title: const Text('View Cart'),
                    subtitle: const Text('Review items and totals'),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: () {
                      Navigator.of(context).pushNamed(AppRoutes.cart);
                    },
                  ),
                  const Divider(height: 1),
                  ListTile(
                    leading: const Icon(Icons.remove_shopping_cart_outlined),
                    title: const Text('Remove Item'),
                    subtitle: const Text('Tap a line in the cart to remove it'),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: () {
                      Navigator.of(context).pushNamed(AppRoutes.cart);
                    },
                  ),
                  const Divider(height: 1),
                  ListTile(
                    leading: const Icon(Icons.payment_outlined),
                    title: const Text('Checkout'),
                    subtitle: const Text('Address, bill and payment'),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: () => _openCheckout(context),
                  ),
                  const Divider(height: 1),
                  ListTile(
                    leading: const Icon(Icons.support_agent),
                    title: const Text('Support & Feedback'),
                    subtitle: const Text('Complaints, FAQ and rating'),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: () {
                      Navigator.of(context).pushNamed(AppRoutes.support);
                    },
                  ),
                  const Divider(height: 1),
                  ListTile(
                    leading: const Icon(Icons.arrow_back),
                    title: const Text('Back'),
                    onTap: () => Navigator.of(context).pop(),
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
