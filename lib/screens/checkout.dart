import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../app_routes.dart';
import '../models/cart_item.dart';
import '../providers/cart_provider.dart';
import '../providers/checkout_provider.dart';
import '../utils/formatters.dart';
import '../utils/validators.dart';

/// Three-step checkout: delivery details -> bill -> payment.
class CheckoutScreen extends StatefulWidget {
  const CheckoutScreen({super.key});

  @override
  State<CheckoutScreen> createState() => _CheckoutScreenState();
}

class _CheckoutScreenState extends State<CheckoutScreen> {
  final _addressFormKey = GlobalKey<FormState>();
  final _paymentFormKey = GlobalKey<FormState>();

  final _deliveryController = TextEditingController();
  final _billingController = TextEditingController();
  final _distanceController = TextEditingController();
  final _cardNumberController = TextEditingController();
  final _pinController = TextEditingController();
  final _cvvController = TextEditingController();

  int _step = 0;
  bool _showPaymentError = false;

  @override
  void initState() {
    super.initState();
    // Starting a new checkout should not reuse stale form state from a
    // previous visit. Post-frame avoids changing a notifier during build.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) {
        return;
      }
      context.read<CheckoutProvider>().reset();
    });
  }

  @override
  void dispose() {
    _deliveryController.dispose();
    _billingController.dispose();
    _distanceController.dispose();
    _cardNumberController.dispose();
    _pinController.dispose();
    _cvvController.dispose();
    super.dispose();
  }

  String get _title {
    switch (_step) {
      case 0:
        return 'Delivery details';
      case 1:
        return 'Bill summary';
      default:
        return 'Payment';
    }
  }

  void _goToBill() {
    if (_addressFormKey.currentState?.validate() != true) {
      return;
    }

    final checkout = context.read<CheckoutProvider>();
    checkout.setAddresses(
      delivery: _deliveryController.text,
      billing: _billingController.text,
    );
    checkout.setDistance(double.parse(_distanceController.text.trim()));

    setState(() {
      _step = 1;
      _showPaymentError = false;
    });
  }

  void _selectPayment(String method) {
    if (method == 'cod') {
      // Card details are never needed for cash on delivery, so drop them from
      // memory as soon as the user switches.
      _cardNumberController.clear();
      _pinController.clear();
      _cvvController.clear();
    }

    context.read<CheckoutProvider>().setPaymentMethod(method);
    setState(() {
      _showPaymentError = false;
    });
  }

  Future<void> _placeOrder() async {
    if (!mounted) {
      return;
    }

    final checkout = context.read<CheckoutProvider>();
    if (checkout.isPlacingOrder) {
      return;
    }

    final method = checkout.paymentMethod;
    if (method == null) {
      setState(() {
        _showPaymentError = true;
      });
      return;
    }

    if (method == 'card' && _paymentFormKey.currentState?.validate() != true) {
      return;
    }

    final cart = context.read<CartProvider>();
    if (cart.isEmpty) {
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('Your cart is empty.')));
      return;
    }

    FocusManager.instance.primaryFocus?.unfocus();
    final items = List<CartItem>.from(cart.items);

    final order = await checkout.placeOrder(items);

    if (!mounted) {
      return;
    }

    if (order == null) {
      final message =
          checkout.errorMessage ?? 'Could not place your order. Try again.';
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(message),
          action: SnackBarAction(label: 'Retry', onPressed: _placeOrder),
        ),
      );
      return;
    }

    // Clear only after the Firestore write has completed successfully.
    context.read<CartProvider>().clear();
    Navigator.of(context).pushNamedAndRemoveUntil(
      AppRoutes.orderSuccess,
      (route) => route.isFirst,
      arguments: order,
    );
  }

  @override
  Widget build(BuildContext context) {
    final checkout = context.watch<CheckoutProvider>();
    final cart = context.watch<CartProvider>();

    return PopScope<void>(
      canPop: _step == 0,
      onPopInvokedWithResult: (didPop, result) {
        if (!didPop && _step > 0) {
          setState(() {
            _step -= 1;
          });
        }
      },
      child: Scaffold(
        appBar: AppBar(title: Text(_title)),
        body: SafeArea(
          child: Column(
            children: [
              LinearProgressIndicator(value: (_step + 1) / 3),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 10, 16, 0),
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: Text('Step ${_step + 1} of 3'),
                ),
              ),
              Expanded(
                child: switch (_step) {
                  0 => _buildAddressStep(checkout),
                  1 => _buildBillStep(checkout, cart),
                  _ => _buildPaymentStep(checkout, cart),
                },
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildAddressStep(CheckoutProvider checkout) {
    return Form(
      key: _addressFormKey,
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Text(
            'Where should we deliver?',
            style: Theme.of(context).textTheme.titleLarge,
          ),
          const SizedBox(height: 12),
          TextFormField(
            controller: _deliveryController,
            maxLines: 2,
            decoration: const InputDecoration(
              labelText: 'Delivery address',
              hintText: 'House, street, area, city',
              border: OutlineInputBorder(),
            ),
            validator: Validators.address,
          ),
          CheckboxListTile(
            value: checkout.sameAsDelivery,
            onChanged: (value) {
              if (value == null) {
                return;
              }
              context.read<CheckoutProvider>().setSameAsDelivery(value);
            },
            title: const Text('Billing address is the same as delivery'),
            contentPadding: EdgeInsets.zero,
            controlAffinity: ListTileControlAffinity.leading,
          ),
          if (!checkout.sameAsDelivery)
            TextFormField(
              controller: _billingController,
              maxLines: 2,
              decoration: const InputDecoration(
                labelText: 'Billing address',
                hintText: 'House, street, area, city',
                border: OutlineInputBorder(),
              ),
              validator: Validators.address,
            ),
          const SizedBox(height: 12),
          TextFormField(
            controller: _distanceController,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            decoration: const InputDecoration(
              labelText: 'Distance in km',
              hintText: 'e.g. 4.5',
              helperText:
                  'Saved with the order. Delivery is always a flat Rs. 500.',
              border: OutlineInputBorder(),
            ),
            validator: Validators.distance,
          ),
          const SizedBox(height: 24),
          FilledButton.icon(
            onPressed: _goToBill,
            icon: const Icon(Icons.arrow_forward),
            label: const Text('Review bill'),
          ),
        ],
      ),
    );
  }

  Widget _buildBillStep(CheckoutProvider checkout, CartProvider cart) {
    final items = cart.items;

    if (items.isEmpty) {
      return const Center(
        child: Padding(
          padding: EdgeInsets.all(24),
          child: Text('Your cart is empty. Add items before checking out.'),
        ),
      );
    }

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Text('Deliver to', style: Theme.of(context).textTheme.titleMedium),
        const SizedBox(height: 4),
        Text(checkout.deliveryAddress),
        const SizedBox(height: 8),
        Text('Billing address', style: Theme.of(context).textTheme.titleMedium),
        const SizedBox(height: 4),
        Text(
          checkout.sameAsDelivery
              ? 'Same as delivery address'
              : checkout.billingAddressForOrder,
        ),
        const SizedBox(height: 8),
        Text(
          'Distance: ${formatDistance(checkout.distanceKm ?? 0)} '
          '(flat delivery fee)',
        ),
        const Divider(height: 24),
        Text('Items', style: Theme.of(context).textTheme.titleMedium),
        const SizedBox(height: 4),
        ...items.map(
          (item) => ListTile(
            contentPadding: EdgeInsets.zero,
            title: Text(item.product.name),
            subtitle: Text(
              '${formatQuantity(item.quantity)} ${item.product.unit} x '
              '${formatMoney(item.product.price)}',
            ),
            trailing: Text(formatMoney(cart.lineTotal(item))),
          ),
        ),
        const Divider(height: 24),
        _summaryRow('Subtotal', cart.subtotal),
        const SizedBox(height: 4),
        _summaryRow('Delivery fee (flat)', cart.deliveryFee),
        const Divider(height: 24),
        _summaryRow('Total', cart.total, emphasize: true),
        const SizedBox(height: 24),
        Row(
          children: [
            Expanded(
              child: OutlinedButton(
                onPressed: () {
                  setState(() {
                    _step = 0;
                  });
                },
                child: const Text('Back'),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: FilledButton(
                onPressed: () {
                  setState(() {
                    _step = 2;
                  });
                },
                child: const Text('Continue to payment'),
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildPaymentStep(CheckoutProvider checkout, CartProvider cart) {
    final isCard = checkout.paymentMethod == 'card';

    return Form(
      key: _paymentFormKey,
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Text(
            'Choose a payment method',
            style: Theme.of(context).textTheme.titleLarge,
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 12,
            runSpacing: 8,
            children: [
              ChoiceChip(
                label: const Text('Cash on Delivery'),
                selected: checkout.paymentMethod == 'cod',
                onSelected: (_) => _selectPayment('cod'),
              ),
              ChoiceChip(
                label: const Text('Card (simulated)'),
                selected: isCard,
                onSelected: (_) => _selectPayment('card'),
              ),
            ],
          ),
          if (_showPaymentError && checkout.paymentMethod == null) ...[
            const SizedBox(height: 8),
            Text(
              'Please choose a payment method.',
              style: TextStyle(color: Theme.of(context).colorScheme.error),
            ),
          ],
          if (isCard) ...[
            const SizedBox(height: 16),
            TextFormField(
              controller: _cardNumberController,
              keyboardType: TextInputType.number,
              obscureText: true,
              enableSuggestions: false,
              autocorrect: false,
              inputFormatters: [
                FilteringTextInputFormatter.digitsOnly,
                LengthLimitingTextInputFormatter(16),
              ],
              decoration: const InputDecoration(
                labelText: 'Card number',
                hintText: '16 digits',
                border: OutlineInputBorder(),
              ),
              validator: Validators.cardNumber,
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _pinController,
              keyboardType: TextInputType.number,
              obscureText: true,
              enableSuggestions: false,
              autocorrect: false,
              inputFormatters: [
                FilteringTextInputFormatter.digitsOnly,
                LengthLimitingTextInputFormatter(4),
              ],
              decoration: const InputDecoration(
                labelText: 'PIN',
                hintText: '4 digits',
                border: OutlineInputBorder(),
              ),
              validator: Validators.cardPin,
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _cvvController,
              keyboardType: TextInputType.number,
              obscureText: true,
              enableSuggestions: false,
              autocorrect: false,
              inputFormatters: [
                FilteringTextInputFormatter.digitsOnly,
                LengthLimitingTextInputFormatter(3),
              ],
              decoration: const InputDecoration(
                labelText: 'CVV',
                hintText: '3 digits',
                border: OutlineInputBorder(),
              ),
              validator: Validators.cvv,
            ),
            const SizedBox(height: 8),
            const Text(
              'Card payment is simulated. The card number, PIN and CVV are '
              'never stored or sent anywhere.',
            ),
          ],
          const Divider(height: 32),
          _summaryRow('Total', cart.total, emphasize: true),
          const SizedBox(height: 16),
          FilledButton.icon(
            onPressed: checkout.isPlacingOrder ? null : _placeOrder,
            icon: checkout.isPlacingOrder
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(Icons.lock_outline),
            label: Text(
              checkout.isPlacingOrder ? 'Placing order...' : 'Place order',
            ),
          ),
          TextButton(
            onPressed: checkout.isPlacingOrder
                ? null
                : () {
                    setState(() {
                      _step = 1;
                    });
                  },
            child: const Text('Back to bill'),
          ),
        ],
      ),
    );
  }

  Widget _summaryRow(String label, double amount, {bool emphasize = false}) {
    final style = emphasize
        ? Theme.of(context).textTheme.titleMedium
        : Theme.of(context).textTheme.bodyLarge;
    return Row(
      children: [
        Expanded(child: Text(label, style: style)),
        Text(formatMoney(amount), style: style),
      ],
    );
  }
}
