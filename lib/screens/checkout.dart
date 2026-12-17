import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:latlong2/latlong.dart';
import 'package:provider/provider.dart';

import '../app_routes.dart';
import '../models/cart_item.dart';
import '../providers/auth_provider.dart';
import '../providers/cart_provider.dart';
import '../providers/checkout_provider.dart';
import '../services/route_service.dart';
import '../utils/formatters.dart';
import '../utils/validators.dart';
import 'map_picker.dart';

/// Three-step checkout: delivery details -> bill -> payment.
class CheckoutScreen extends StatefulWidget {
  const CheckoutScreen({super.key});

  @override
  State<CheckoutScreen> createState() => _CheckoutScreenState();
}

class _CheckoutScreenState extends State<CheckoutScreen> {
  final _addressFormKey = GlobalKey<FormState>();
  final _paymentFormKey = GlobalKey<FormState>();

  final _nameController = TextEditingController();
  final _phoneController = TextEditingController();
  final _deliveryController = TextEditingController();
  final _billingController = TextEditingController();
  final _cardNumberController = TextEditingController();
  final _pinController = TextEditingController();
  final _cvvController = TextEditingController();

  int _step = 0;
  bool _showPaymentError = false;
  bool _savingPhone = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      if (!mounted) {
        return;
      }
      final checkout = context.read<CheckoutProvider>();
      checkout.reset();
      try {
        final profile = await context.read<AuthProvider>().fetchProfile();
        if (!mounted || profile == null) {
          return;
        }
        if (_nameController.text.isEmpty) {
          _nameController.text = profile.name;
        }
        if (_phoneController.text.isEmpty) {
          _phoneController.text = profile.phone;
        }
        checkout.setCustomer(
          name: _nameController.text,
          phone: _phoneController.text,
        );
      } catch (_) {
        // Leave the fields editable; checkout validates them again before
        // saving the phone and building the order.
      }
    });
  }

  @override
  void dispose() {
    _nameController.dispose();
    _phoneController.dispose();
    _deliveryController.dispose();
    _billingController.dispose();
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

  Future<void> _pickLocation() async {
    final checkout = context.read<CheckoutProvider>();
    final initial = checkout.deliveryLat != null && checkout.deliveryLng != null
        ? LatLng(checkout.deliveryLat!, checkout.deliveryLng!)
        : null;
    final result = await Navigator.of(context).push<DeliveryLocation>(
      MaterialPageRoute<DeliveryLocation>(
        builder: (_) => MapPickerScreen(initialPoint: initial),
      ),
    );
    if (result == null || !mounted) {
      return;
    }
    _deliveryController.text = result.address;
    checkout.setDeliveryLocation(
      lat: result.point.latitude,
      lng: result.point.longitude,
      address: result.address,
      distanceKm: result.distanceKm,
    );
  }

  Future<void> _goToBill() async {
    if (_addressFormKey.currentState?.validate() != true) {
      return;
    }
    final checkout = context.read<CheckoutProvider>();
    if (checkout.distanceKm == null || checkout.deliveryLat == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Choose your delivery location on the map so we can calculate the '
            'road distance.',
          ),
        ),
      );
      return;
    }

    setState(() {
      _savingPhone = true;
    });
    final auth = context.read<AuthProvider>();
    final saved = await auth.updatePhone(_phoneController.text.trim());
    if (!mounted) {
      return;
    }
    setState(() {
      _savingPhone = false;
    });
    if (!saved) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            auth.errorMessage ?? 'Could not save your phone number.',
          ),
        ),
      );
      return;
    }

    checkout.setCustomer(
      name: _nameController.text,
      phone: _phoneController.text,
    );
    checkout.setAddresses(
      delivery: _deliveryController.text,
      billing: _billingController.text,
    );
    setState(() {
      _step = 1;
      _showPaymentError = false;
    });
  }

  void _selectPayment(String method) {
    if (method == 'cod') {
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
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Your cart is empty.')),
      );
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
    final distance = checkout.distanceKm;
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
            key: const ValueKey('checkout-name'),
            controller: _nameController,
            textInputAction: TextInputAction.next,
            decoration: const InputDecoration(
              labelText: 'Full name',
              prefixIcon: Icon(Icons.person_outline),
              border: OutlineInputBorder(),
            ),
            validator: Validators.name,
          ),
          const SizedBox(height: 12),
          TextFormField(
            key: const ValueKey('checkout-phone'),
            controller: _phoneController,
            keyboardType: TextInputType.phone,
            textInputAction: TextInputAction.next,
            decoration: const InputDecoration(
              labelText: 'Phone number',
              helperText: 'Required so the rider can contact you.',
              prefixIcon: Icon(Icons.phone_outlined),
              border: OutlineInputBorder(),
            ),
            validator: Validators.phone,
          ),
          const SizedBox(height: 12),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      const Icon(Icons.map_outlined),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          distance == null
                              ? 'Choose your delivery pin'
                              : 'Road distance: ${formatDistance(distance)}',
                          style: Theme.of(context).textTheme.titleSmall,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  OutlinedButton.icon(
                    onPressed: _pickLocation,
                    icon: const Icon(Icons.pin_drop_outlined),
                    label: const Text('Choose on map'),
                  ),
                  if (distance != null)
                    Padding(
                      padding: const EdgeInsets.only(top: 8),
                      child: Text(
                        'The final delivery fee is shown on the bill before '
                        'payment.',
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                    ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),
          TextFormField(
            key: const ValueKey('checkout-delivery'),
            controller: _deliveryController,
            maxLines: 2,
            decoration: const InputDecoration(
              labelText: 'Delivery address',
              hintText: 'House, street, area, city',
              helperText: 'Prefilled from the map and editable.',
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
              key: const ValueKey('checkout-billing'),
              controller: _billingController,
              maxLines: 2,
              decoration: const InputDecoration(
                labelText: 'Billing address',
                hintText: 'House, street, area, city',
                border: OutlineInputBorder(),
              ),
              validator: Validators.address,
            ),
          const SizedBox(height: 24),
          FilledButton.icon(
            onPressed: _savingPhone ? null : _goToBill,
            icon: _savingPhone
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(Icons.arrow_forward),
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

    final deliveryFee = checkout.deliveryFeeFor(items);
    final total = checkout.totalFor(items);

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Text('Customer', style: Theme.of(context).textTheme.titleMedium),
        const SizedBox(height: 4),
        Text('${checkout.customerName} • ${checkout.customerPhone}'),
        const SizedBox(height: 8),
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
          'Road distance: ${formatDistance(checkout.distanceKm ?? 0)}',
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
        _summaryRow('Delivery fee', deliveryFee),
        const Divider(height: 24),
        _summaryRow('Total', total, emphasize: true),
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
    final total = checkout.totalFor(cart.items);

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
          _summaryRow('Total', total, emphasize: true),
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
