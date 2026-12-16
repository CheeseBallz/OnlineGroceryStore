import 'package:flutter/material.dart';

import '../data/catalog.dart';
import '../widgets/cart_badge_button.dart';
import '../widgets/product_tile.dart';

class MenuAddScreen extends StatelessWidget {
  const MenuAddScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Add from Menu'),
        actions: const [CartBadgeButton()],
      ),
      body: SafeArea(
        child: ListView.separated(
          padding: const EdgeInsets.all(16),
          itemCount: catalog.length,
          separatorBuilder: (_, _) => const Divider(height: 1),
          itemBuilder: (context, index) {
            return ProductTile(product: catalog[index]);
          },
        ),
      ),
    );
  }
}
