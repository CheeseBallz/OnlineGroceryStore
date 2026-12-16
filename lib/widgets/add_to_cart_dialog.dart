import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/product.dart';
import '../providers/cart_provider.dart';
import '../utils/formatters.dart';
import '../utils/validators.dart';

/// Shared "add to cart" flow used by Search & Add and Add from Menu.
///
/// If the product is already in the cart, it first asks whether to add more
/// and shows the current quantity. A new line is never created for the same
/// product.
Future<void> showAddToCartDialog(BuildContext context, Product product) async {
  final cart = context.read<CartProvider>();
  final existing = cart.itemFor(product);

  if (existing != null) {
    final addMore = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          title: const Text('Already in cart'),
          content: Text(
            '${product.name} is already in your cart '
            '(${formatQuantity(existing.quantity)} ${product.unit}). '
            'Add more?',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(false),
              child: const Text('No'),
            ),
            FilledButton(
              onPressed: () => Navigator.of(dialogContext).pop(true),
              child: const Text('Yes'),
            ),
          ],
        );
      },
    );

    if (addMore != true || !context.mounted) {
      return;
    }
  }

  final quantity = await showDialog<double>(
    context: context,
    builder: (dialogContext) {
      return _QuantityDialog(
        product: product,
        existingQuantity: existing?.quantity ?? 0,
      );
    },
  );

  if (quantity == null || !context.mounted) {
    return;
  }

  final added = cart.addItem(product, quantity);
  final messenger = ScaffoldMessenger.of(context);
  if (added) {
    messenger.showSnackBar(
      SnackBar(
        content: Text(
          'Added ${formatQuantity(quantity)} ${product.unit} of '
          '${product.name} to the cart.',
        ),
      ),
    );
  } else {
    messenger.showSnackBar(
      const SnackBar(
        content: Text('Total quantity for one item cannot exceed 100.'),
      ),
    );
  }
}

class _QuantityDialog extends StatefulWidget {
  const _QuantityDialog({
    required this.product,
    required this.existingQuantity,
  });

  final Product product;
  final double existingQuantity;

  @override
  State<_QuantityDialog> createState() => _QuantityDialogState();
}

class _QuantityDialogState extends State<_QuantityDialog> {
  final _formKey = GlobalKey<FormState>();
  final _quantityController = TextEditingController();

  @override
  void dispose() {
    _quantityController.dispose();
    super.dispose();
  }

  String? _validateQuantity(String? value) {
    final baseError = Validators.quantity(value);
    if (baseError != null) {
      return baseError;
    }
    final quantity = double.parse(value!.trim());
    if (widget.existingQuantity + quantity > 100) {
      return 'Total quantity for this item cannot exceed 100.';
    }
    return null;
  }

  void _submit() {
    if (!_formKey.currentState!.validate()) {
      return;
    }
    Navigator.of(context).pop(double.parse(_quantityController.text.trim()));
  }

  @override
  Widget build(BuildContext context) {
    final hasExisting = widget.existingQuantity > 0;

    return AlertDialog(
      title: Text(hasExisting ? 'Add more' : 'Add to cart'),
      content: Form(
        key: _formKey,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              '${widget.product.name} - '
              '${formatMoney(widget.product.price)} per ${widget.product.unit}',
            ),
            if (hasExisting)
              Padding(
                padding: const EdgeInsets.only(top: 4),
                child: Text(
                  'Current quantity: '
                  '${formatQuantity(widget.existingQuantity)} '
                  '${widget.product.unit}',
                ),
              ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _quantityController,
              autofocus: true,
              keyboardType: const TextInputType.numberWithOptions(
                decimal: true,
              ),
              textInputAction: TextInputAction.done,
              decoration: InputDecoration(
                labelText: 'Quantity (${widget.product.unit})',
                hintText: 'e.g. 0.5',
              ),
              validator: _validateQuantity,
              onFieldSubmitted: (_) => _submit(),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
        FilledButton(onPressed: _submit, child: const Text('Add')),
      ],
    );
  }
}
