import 'package:flutter/material.dart';

import '../models/product.dart';
import '../utils/formatters.dart';
import 'add_to_cart_dialog.dart';

/// Catalog row used by both search results and the full menu.
class ProductTile extends StatelessWidget {
  const ProductTile({super.key, required this.product});

  final Product product;

  @override
  Widget build(BuildContext context) {
    return ListTile(
      title: Text(product.name),
      subtitle: Text('${formatMoney(product.price)} per ${product.unit}'),
      trailing: FilledButton.tonal(
        onPressed: () => showAddToCartDialog(context, product),
        child: const Text('Add'),
      ),
    );
  }
}
