import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../providers/catalog_provider.dart';
import '../widgets/cart_badge_button.dart';
import '../widgets/product_tile.dart';

class MenuAddScreen extends StatelessWidget {
  const MenuAddScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final catalog = context.watch<CatalogProvider>();
    return Scaffold(
      appBar: AppBar(
        title: const Text('Add from Menu'),
        actions: const [CartBadgeButton()],
      ),
      body: SafeArea(child: _buildBody(context, catalog)),
    );
  }

  Widget _buildBody(BuildContext context, CatalogProvider catalog) {
    if (catalog.isLoading) {
      return const Center(child: CircularProgressIndicator());
    }
    if (catalog.errorMessage != null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(catalog.errorMessage!, textAlign: TextAlign.center),
              const SizedBox(height: 12),
              FilledButton(
                onPressed: catalog.refresh,
                child: const Text('Retry'),
              ),
            ],
          ),
        ),
      );
    }
    if (catalog.products.isEmpty) {
      return const Center(
        child: Padding(
          padding: EdgeInsets.all(24),
          child: Text(
            'No products are available yet. Ask an admin to add products.',
            textAlign: TextAlign.center,
          ),
        ),
      );
    }
    return ListView.separated(
      padding: const EdgeInsets.all(16),
      itemCount: catalog.products.length,
      separatorBuilder: (_, _) => const Divider(height: 1),
      itemBuilder: (context, index) {
        return ProductTile(product: catalog.products[index]);
      },
    );
  }
}
