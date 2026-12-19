import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:latlong2/latlong.dart' show LatLng;
import 'package:provider/provider.dart';

import '../app_routes.dart';
import '../models/cart_item.dart';
import '../providers/auth_provider.dart';
import '../providers/cart_provider.dart';
import '../providers/checkout_provider.dart';
import '../services/route_service.dart';
import '../theme/app_colors.dart';
import '../utils/formatters.dart';
import '../utils/validators.dart';
import '../widgets/app_card.dart';
import '../widgets/gradient_app_bar.dart';
import '../widgets/gradient_button.dart';
import '../widgets/product_image.dart';
import '../widgets/state_views.dart';
import 'map_picker.dart';

/// Three-step checkout: delivery details -> bill -> payment.
class CheckoutScreen extends StatefulWidget {
  const CheckoutScreen({super.key});

  @override
  State<CheckoutScreen> createState() => _CheckoutScreenState();
}

class _CheckoutScreenState extends State<CheckoutScreen>
    with SingleTickerProviderStateMixin {
  final _addressFormKey = GlobalKey<FormState>();
  final _billingToggleKey = GlobalKey();

  final _nameController = TextEditingController();
  final _phoneController = TextEditingController();
  final _deliveryController = TextEditingController();
  final _billingController = TextEditingController();

  int _step = 0;
  bool _showPaymentError = false;
  bool _cardUnsupportedVisible = false;
  bool _savingPhone = false;
  bool _usingSavedAddress = false;
  String _savedAddress = '';
  late final AnimationController _billingBlinkController;

  @override
  void initState() {
    super.initState();
    _billingBlinkController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 900),
    );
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
        final savedAddress = profile.address.trim();
        if (savedAddress.isNotEmpty) {
          setState(() => _savedAddress = savedAddress);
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
    _billingBlinkController.dispose();
    _nameController.dispose();
    _phoneController.dispose();
    _deliveryController.dispose();
    _billingController.dispose();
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

  void _handleBack() {
    if (_step > 0) {
      FocusManager.instance.primaryFocus?.unfocus();
      setState(() {
        _step -= 1;
        _cardUnsupportedVisible = false;
      });
      return;
    }
    Navigator.of(context).maybePop();
  }

  /// Opens the map picker and stores the confirmed pin and road distance.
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

  /// Looks up the customer's saved address text and calculates its road distance.
  Future<void> _useSavedAddress() async {
    if (_usingSavedAddress) {
      return;
    }
    final saved = _savedAddress.trim();
    if (saved.isEmpty) {
      return;
    }
    FocusManager.instance.primaryFocus?.unfocus();
    final checkout = context.read<CheckoutProvider>();
    final routes = context.read<RouteService>();
    setState(() => _usingSavedAddress = true);
    try {
      final matches = await routes.searchPlaces(saved);
      if (!mounted) {
        return;
      }
      if (matches.isEmpty) {
        _showSavedAddressFailure(
          'Could not locate the saved address. Pick it on the map instead.',
        );
        return;
      }
      final location = await routes.resolveDestination(matches.first.point);
      if (!mounted) {
        return;
      }
      _deliveryController.text = location.address;
      checkout.setDeliveryLocation(
        lat: location.point.latitude,
        lng: location.point.longitude,
        address: location.address,
        distanceKm: location.distanceKm,
      );
    } on RouteFailure catch (failure) {
      if (!mounted) {
        return;
      }
      _showSavedAddressFailure(failure.message);
    } catch (_) {
      if (!mounted) {
        return;
      }
      _showSavedAddressFailure(
        'Could not use the saved address. Pick it on the map instead.',
      );
    } finally {
      if (mounted) {
        setState(() => _usingSavedAddress = false);
      }
    }
  }

  void _showSavedAddressFailure(String message) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  /// Scrolls to and highlights the "same as delivery" toggle when billing is empty.
  void _guideToBillingToggle() {
    FocusManager.instance.primaryFocus?.unfocus();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) {
        return;
      }
      final targetContext = _billingToggleKey.currentContext;
      if (targetContext == null || !targetContext.mounted) {
        return;
      }
      Scrollable.ensureVisible(
        targetContext,
        duration: const Duration(milliseconds: 420),
        curve: Curves.easeOutCubic,
        alignment: 0.42,
      ).whenComplete(() {
        if (mounted) {
          _billingBlinkController.forward(from: 0);
        }
      });
    });
  }

  /// Validates step 1, saves phone/address to profile, and opens the bill step.
  Future<void> _goToBill() async {
    final checkout = context.read<CheckoutProvider>();
    if (_addressFormKey.currentState?.validate() != true) {
      final deliveryValid =
          Validators.address(_deliveryController.text) == null;
      final billingInvalid =
          Validators.address(_billingController.text) != null;
      if (!checkout.sameAsDelivery && deliveryValid && billingInvalid) {
        _guideToBillingToggle();
      }
      return;
    }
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

    if (_savingPhone) {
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
    if (!saved) {
      setState(() {
        _savingPhone = false;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            auth.errorMessage ?? 'Could not save your phone number.',
          ),
        ),
      );
      return;
    }

    // Keep Home's "Deliver to" label in sync with the checkout map choice.
    // A failed save must not block checkout; the order carries its own address.
    await auth.updateAddress(_deliveryController.text.trim());
    if (!mounted) {
      return;
    }
    setState(() {
      _savingPhone = false;
    });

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

  void _openPaymentStep() {
    final checkout = context.read<CheckoutProvider>();
    if (checkout.paymentMethod != 'cod') {
      checkout.setPaymentMethod('cod');
    }
    setState(() {
      _step = 2;
      _showPaymentError = false;
      _cardUnsupportedVisible = false;
    });
  }

  void _selectPayment(String method) {
    context.read<CheckoutProvider>().setPaymentMethod(method);
    setState(() {
      _showPaymentError = false;
    });
  }

  void _showCardUnsupported() {
    FocusManager.instance.primaryFocus?.unfocus();
    if (_cardUnsupportedVisible) {
      return;
    }
    setState(() {
      _cardUnsupportedVisible = true;
    });
  }

  /// Places the order, clears the cart on success, and navigates to the receipt.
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

    final Widget stepBody;
    final Widget? bottomBar;
    switch (_step) {
      case 0:
        stepBody = _buildAddressStep(checkout);
        bottomBar = GradientButton(
          label: 'Review bill',
          icon: Icons.arrow_forward_rounded,
          isLoading: _savingPhone,
          onPressed: _savingPhone ? null : _goToBill,
        );
      case 1:
        stepBody = _buildBillStep(checkout, cart);
        bottomBar = cart.isEmpty
            ? null
            : Row(
                children: [
                  Expanded(
                    child: SizedBox(
                      height: 54,
                      child: OutlinedButton(
                        onPressed: () => setState(() => _step = 0),
                        child: const Text('Back'),
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    flex: 2,
                    child: GradientButton(
                      label: 'Continue to payment',
                      icon: Icons.arrow_forward_rounded,
                      height: 54,
                      onPressed: _openPaymentStep,
                    ),
                  ),
                ],
              );
      default:
        stepBody = _buildPaymentStep(checkout, cart);
        bottomBar = cart.isEmpty
            ? null
            : _PaymentBottomBar(
                checkout: checkout,
                total: checkout.totalFor(cart.items),
                onPlaceOrder: _placeOrder,
              );
    }

    return PopScope<void>(
      canPop: _step == 0,
      onPopInvokedWithResult: (didPop, result) {
        if (!didPop && _step > 0) {
          setState(() {
            _step -= 1;
            _cardUnsupportedVisible = false;
          });
        }
      },
      child: Scaffold(
        backgroundColor: AppColors.background,
        appBar: GradientAppBar(
          title: _title,
          leading: IconButton(
            tooltip: _step > 0 ? 'Back' : 'Close',
            onPressed: _handleBack,
            icon: const Icon(Icons.arrow_back_rounded, color: Colors.white),
          ),
          bottom: _StepProgressBottom(step: _step),
        ),
        body: Column(
          children: [
            Expanded(child: stepBody),
            if (bottomBar != null)
              Container(
                decoration: const BoxDecoration(
                  color: AppColors.surface,
                  border: Border(
                    top: BorderSide(color: AppColors.border, width: 1),
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: Color(0x140B1F10),
                      blurRadius: 20,
                      offset: Offset(0, -6),
                    ),
                  ],
                ),
                child: SafeArea(
                  top: false,
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(18, 12, 18, 12),
                    child: bottomBar,
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildAddressStep(CheckoutProvider checkout) {
    final distance = checkout.distanceKm;
    final textTheme = Theme.of(context).textTheme;
    // Keep the read-only delivery field in sync when the map result (or a
    // preloaded checkout state) updates the provider.
    if (checkout.deliveryAddress.isNotEmpty &&
        _deliveryController.text != checkout.deliveryAddress) {
      _deliveryController.value = TextEditingValue(
        text: checkout.deliveryAddress,
      );
    }

    return Form(
      key: _addressFormKey,
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'Where should we deliver?',
              style: textTheme.titleLarge?.copyWith(
                fontWeight: FontWeight.w700,
                color: AppColors.charcoal,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              'Add your contact details and pin your address on the map.',
              style: textTheme.bodySmall?.copyWith(
                color: AppColors.textSecondary,
                fontSize: 12.5,
              ),
            ),
            const SizedBox(height: 16),
            AppCard(
              padding: const EdgeInsets.all(16),
              child: Column(
                children: [
                  Row(
                    children: [
                      Container(
                        width: 34,
                        height: 34,
                        decoration: const BoxDecoration(
                          color: AppColors.mint,
                          shape: BoxShape.circle,
                        ),
                        child: const Icon(
                          Icons.person_outline_rounded,
                          size: 18,
                          color: AppColors.forest,
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          'Contact details',
                          style: textTheme.titleMedium?.copyWith(
                            fontSize: 15,
                            color: AppColors.charcoal,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  TextFormField(
                    key: const ValueKey('checkout-name'),
                    controller: _nameController,
                    textInputAction: TextInputAction.next,
                    inputFormatters: [
                      LengthLimitingTextInputFormatter(
                        Validators.maxNameLength,
                      ),
                    ],
                    decoration: const InputDecoration(
                      labelText: 'Full name',
                      prefixIcon: Icon(Icons.person_outline_rounded),
                    ),
                    validator: Validators.name,
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    key: const ValueKey('checkout-phone'),
                    controller: _phoneController,
                    keyboardType: TextInputType.phone,
                    textInputAction: TextInputAction.next,
                    inputFormatters: [
                      FilteringTextInputFormatter.digitsOnly,
                      LengthLimitingTextInputFormatter(11),
                    ],
                    decoration: const InputDecoration(
                      labelText: 'Phone number',
                      hintText: '03xxxxxxxxx',
                      helperText:
                          'Exactly 11 digits so the rider can contact you.',
                      prefixIcon: Icon(Icons.phone_outlined),
                    ),
                    validator: Validators.phone,
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),
            _MapPreviewCard(distance: distance, onPick: _pickLocation),
            const SizedBox(height: 14),
            AppCard(
              padding: const EdgeInsets.all(16),
              child: Column(
                children: [
                  Row(
                    children: [
                      Container(
                        width: 34,
                        height: 34,
                        decoration: const BoxDecoration(
                          color: AppColors.mint,
                          shape: BoxShape.circle,
                        ),
                        child: const Icon(
                          Icons.location_on_outlined,
                          size: 18,
                          color: AppColors.forest,
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          'Addresses',
                          style: textTheme.titleMedium?.copyWith(
                            fontSize: 15,
                            color: AppColors.charcoal,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  if (_savedAddress.isNotEmpty) ...[
                    Container(
                      key: const ValueKey('checkout-saved-address'),
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: AppColors.mint.withValues(alpha: 0.55),
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(color: AppColors.border),
                      ),
                      child: Row(
                        children: [
                          const Icon(
                            Icons.bookmark_rounded,
                            size: 19,
                            color: AppColors.forest,
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'Previously saved address',
                                  style: textTheme.labelSmall?.copyWith(
                                    fontSize: 11.5,
                                    fontWeight: FontWeight.w600,
                                    color: AppColors.forest,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  _savedAddress,
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                  style: textTheme.bodySmall?.copyWith(
                                    fontSize: 12.5,
                                    color: AppColors.charcoal,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(width: 8),
                          TextButton(
                            key: const ValueKey('checkout-saved-address-use'),
                            onPressed: _usingSavedAddress
                                ? null
                                : _useSavedAddress,
                            style: TextButton.styleFrom(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                              ),
                              minimumSize: const Size(0, 36),
                              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                            ),
                            child: _usingSavedAddress
                                ? const SizedBox(
                                    width: 16,
                                    height: 16,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                    ),
                                  )
                                : const Text('Use'),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 12),
                  ],
                  TextFormField(
                    key: const ValueKey('checkout-delivery'),
                    controller: _deliveryController,
                    readOnly: true,
                    maxLines: 2,
                    decoration: const InputDecoration(
                      labelText: 'Delivery address',
                      hintText: 'Choose a pin on the map',
                      helperText: "Set from the map pin and locked so the rider's route matches.",
                    ),
                    validator: Validators.address,
                  ),
                  Semantics(
                    checked: checkout.sameAsDelivery,
                    button: true,
                    label: 'Billing address is the same as delivery',
                    child: Material(
                      color: Colors.transparent,
                      child: InkWell(
                        key: _billingToggleKey,
                        onTap: () {
                          _billingBlinkController.reset();
                          context.read<CheckoutProvider>().setSameAsDelivery(
                            !checkout.sameAsDelivery,
                          );
                        },
                        borderRadius: BorderRadius.circular(14),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(vertical: 6),
                          child: Row(
                            children: [
                              AnimatedBuilder(
                                key: const ValueKey(
                                  'checkout-billing-highlight',
                                ),
                                animation: _billingBlinkController,
                                builder: (context, child) {
                                  final pulse = math
                                      .sin(
                                        _billingBlinkController.value *
                                            math.pi *
                                            2,
                                      )
                                      .abs();
                                  return DecoratedBox(
                                    decoration: BoxDecoration(
                                      color: Color.lerp(
                                        Colors.transparent,
                                        AppColors.limeBright.withValues(
                                          alpha: 0.3,
                                        ),
                                        pulse,
                                      ),
                                      borderRadius: BorderRadius.circular(11),
                                      border: Border.all(
                                        color:
                                            Color.lerp(
                                              Colors.transparent,
                                              AppColors.leaf.withValues(
                                                alpha: 0.9,
                                              ),
                                              pulse,
                                            ) ??
                                            Colors.transparent,
                                        width: 1.4,
                                      ),
                                      boxShadow: pulse > 0.02
                                          ? [
                                              BoxShadow(
                                                color: AppColors.leaf
                                                    .withValues(
                                                      alpha: 0.2 * pulse,
                                                    ),
                                                blurRadius: 14,
                                                spreadRadius: 1,
                                                offset: const Offset(0, 3),
                                              ),
                                            ]
                                          : null,
                                    ),
                                    child: child,
                                  );
                                },
                                child: Padding(
                                  padding: const EdgeInsets.all(4),
                                  child: AnimatedContainer(
                                    key: const ValueKey(
                                      'checkout-billing-toggle',
                                    ),
                                    duration: const Duration(milliseconds: 180),
                                    curve: Curves.easeOut,
                                    width: 24,
                                    height: 24,
                                    decoration: BoxDecoration(
                                      color: checkout.sameAsDelivery
                                          ? AppColors.leaf
                                          : Colors.transparent,
                                      borderRadius: BorderRadius.circular(7),
                                      border: Border.all(
                                        color: checkout.sameAsDelivery
                                            ? AppColors.leaf
                                            : AppColors.borderStrong,
                                        width: 1.6,
                                      ),
                                    ),
                                    child: AnimatedScale(
                                      duration: const Duration(
                                        milliseconds: 180,
                                      ),
                                      curve: Curves.easeOut,
                                      scale: checkout.sameAsDelivery ? 1 : 0,
                                      child: const Icon(
                                        Icons.check_rounded,
                                        size: 16,
                                        color: Colors.white,
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  'Billing address is the same as delivery',
                                  key: const ValueKey('checkout-billing-label'),
                                  style: Theme.of(context).textTheme.bodyMedium
                                      ?.copyWith(
                                        fontSize: 14,
                                        fontWeight: FontWeight.w500,
                                        color: AppColors.charcoal,
                                      ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                  if (!checkout.sameAsDelivery)
                    TextFormField(
                      key: const ValueKey('checkout-billing'),
                      controller: _billingController,
                      maxLines: 2,
                      inputFormatters: [
                        LengthLimitingTextInputFormatter(
                          Validators.maxAddressLength,
                        ),
                      ],
                      decoration: const InputDecoration(
                        labelText: 'Billing address',
                        hintText: 'House, street, area, city',
                      ),
                      validator: Validators.address,
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildBillStep(CheckoutProvider checkout, CartProvider cart) {
    final items = cart.items;
    if (items.isEmpty) {
      return const Center(
        child: Padding(
          padding: EdgeInsets.all(24),
          child: AppEmptyState(
            emoji: '🛒',
            title: 'Your cart is empty',
            message: 'Add items before checking out.',
          ),
        ),
      );
    }

    final deliveryFee = checkout.deliveryFeeFor(items);
    final total = checkout.totalFor(items);
    final textTheme = Theme.of(context).textTheme;

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
      children: [
        AppCard(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _BillInfoRow(
                icon: Icons.person_outline_rounded,
                label: 'Customer',
                value: '${checkout.customerName} • ${checkout.customerPhone}',
              ),
              const Divider(height: 20),
              _BillInfoRow(
                icon: Icons.location_on_outlined,
                label: 'Deliver to',
                value: checkout.deliveryAddress,
              ),
              const Divider(height: 20),
              _BillInfoRow(
                icon: Icons.home_work_outlined,
                label: 'Billing address',
                value: checkout.sameAsDelivery
                    ? 'Same as delivery address'
                    : checkout.billingAddressForOrder,
              ),
              const SizedBox(height: 12),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 6,
                ),
                decoration: BoxDecoration(
                  color: AppColors.mintLight,
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(color: AppColors.border),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(
                      Icons.route_rounded,
                      size: 15,
                      color: AppColors.leaf,
                    ),
                    const SizedBox(width: 5),
                    Text(
                      'Road distance: ${formatDistance(checkout.distanceKm ?? 0)}',
                      style: textTheme.bodySmall?.copyWith(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: AppColors.forest,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 18),
        const SectionHeader(title: 'Items'),
        const SizedBox(height: 8),
        AppCard(
          padding: const EdgeInsets.all(16),
          child: Column(
            children: [
              for (var i = 0; i < items.length; i++) ...[
                _CheckoutItemRow(
                  item: items[i],
                  lineTotal: cart.lineTotal(items[i]),
                ),
                if (i < items.length - 1) const Divider(height: 18),
              ],
            ],
          ),
        ),
        const SizedBox(height: 18),
        AppCard(
          padding: const EdgeInsets.all(16),
          child: Column(
            children: [
              _summaryRow('Subtotal', cart.subtotal),
              const SizedBox(height: 8),
              _summaryRow('Delivery fee', deliveryFee),
              const Divider(height: 22),
              _summaryRow('Total', total, emphasize: true),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildPaymentStep(CheckoutProvider checkout, CartProvider cart) {
    final textTheme = Theme.of(context).textTheme;

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
      children: [
        Text(
          'How would you like to pay?',
          style: textTheme.titleLarge?.copyWith(
            fontWeight: FontWeight.w700,
            color: AppColors.charcoal,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          'Choose how you want to pay for this order.',
          style: textTheme.bodySmall?.copyWith(
            color: AppColors.textSecondary,
            fontSize: 12.5,
          ),
        ),
        const SizedBox(height: 16),
        _PaymentMethodCard(
          key: const ValueKey('checkout-payment-cod'),
          title: 'Cash on Delivery',
          subtitle: 'Pay the rider in cash when your order arrives.',
          icon: Icons.payments_outlined,
          selected: checkout.paymentMethod == 'cod',
          onTap: () => _selectPayment('cod'),
        ),
        const SizedBox(height: 12),
        _PaymentMethodCard(
          key: const ValueKey('checkout-payment-card'),
          title: 'Card',
          subtitle: 'Card payments are not available yet.',
          icon: Icons.credit_card_rounded,
          selected: false,
          onTap: _showCardUnsupported,
        ),
        if (_cardUnsupportedVisible) ...[
          const SizedBox(height: 10),
          Container(
            key: const ValueKey('checkout-card-unsupported'),
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: AppColors.warningSoft,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(
                color: AppColors.warning.withValues(alpha: 0.35),
              ),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Icon(
                  Icons.info_outline_rounded,
                  size: 18,
                  color: AppColors.warningText,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Card payment is not supported yet.',
                    style: textTheme.bodySmall?.copyWith(
                      fontSize: 12.5,
                      height: 1.35,
                      fontWeight: FontWeight.w500,
                      color: AppColors.warningText,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
        if (_showPaymentError && checkout.paymentMethod == null) ...[
          const SizedBox(height: 10),
          Row(
            children: [
              const Icon(
                Icons.info_outline_rounded,
                size: 16,
                color: AppColors.error,
              ),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  'Please choose a payment method.',
                  style: textTheme.bodySmall?.copyWith(
                    color: AppColors.error,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ),
            ],
          ),
        ],
        const SizedBox(height: 14),
        Align(
          alignment: Alignment.centerLeft,
          child: TextButton.icon(
            onPressed: checkout.isPlacingOrder
                ? null
                : () {
                    setState(() {
                      _step = 1;
                      _cardUnsupportedVisible = false;
                    });
                  },
            icon: const Icon(Icons.chevron_left_rounded),
            label: const Text('Back to bill'),
          ),
        ),
      ],
    );
  }

  Widget _summaryRow(String label, double amount, {bool emphasize = false}) {
    final textTheme = Theme.of(context).textTheme;
    final labelStyle = emphasize
        ? textTheme.titleMedium?.copyWith(
            fontSize: 15,
            fontWeight: FontWeight.w600,
            color: AppColors.charcoal,
          )
        : textTheme.bodyMedium?.copyWith(
            fontSize: 13,
            color: AppColors.textSecondary,
          );
    final valueStyle = emphasize
        ? textTheme.titleLarge?.copyWith(
            fontSize: 20,
            fontWeight: FontWeight.w700,
            color: AppColors.forestDark,
          )
        : textTheme.bodyMedium?.copyWith(
            fontSize: 13.5,
            fontWeight: FontWeight.w600,
            color: AppColors.charcoal,
          );
    return Row(
      children: [
        Expanded(child: Text(label, style: labelStyle)),
        Text(formatMoney(amount), style: valueStyle),
      ],
    );
  }
}

class _StepProgressBottom extends StatelessWidget
    implements PreferredSizeWidget {
  const _StepProgressBottom({required this.step});

  final int step;

  @override
  Size get preferredSize => const Size.fromHeight(44);

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return Padding(
      padding: const EdgeInsets.fromLTRB(18, 0, 18, 12),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              for (var i = 0; i < 3; i++) ...[
                Expanded(
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 220),
                    height: 5,
                    decoration: BoxDecoration(
                      color: i <= step
                          ? AppColors.limeBright
                          : Colors.white.withValues(alpha: 0.22),
                      borderRadius: BorderRadius.circular(4),
                    ),
                  ),
                ),
                if (i < 2) const SizedBox(width: 6),
              ],
            ],
          ),
          const SizedBox(height: 7),
          Text(
            'Step ${step + 1} of 3',
            style: textTheme.labelSmall?.copyWith(
              color: Colors.white.withValues(alpha: 0.86),
              fontWeight: FontWeight.w600,
              fontSize: 11.5,
            ),
          ),
        ],
      ),
    );
  }
}

class _MapPreviewCard extends StatelessWidget {
  const _MapPreviewCard({required this.distance, required this.onPick});

  final double? distance;
  final VoidCallback onPick;

  @override
  Widget build(BuildContext context) {
    final hasPin = distance != null;
    final textTheme = Theme.of(context).textTheme;
    return AppCard(
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Container(
                width: 34,
                height: 34,
                decoration: const BoxDecoration(
                  color: AppColors.mint,
                  shape: BoxShape.circle,
                ),
                child: const Icon(
                  Icons.map_outlined,
                  size: 18,
                  color: AppColors.forest,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      hasPin ? 'Delivery pin selected' : 'Delivery location',
                      style: textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.w600,
                        color: AppColors.charcoal,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      hasPin ? 'Road distance: ${formatDistance(distance!)}' : 'Choose your pin so we can calculate the road distance.',
                      style: textTheme.bodySmall?.copyWith(
                        fontSize: 12,
                        color: AppColors.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          ClipRRect(
            borderRadius: BorderRadius.circular(18),
            child: SizedBox(
              height: 132,
              child: LayoutBuilder(
                builder: (context, constraints) {
                  final width = constraints.maxWidth;
                  final height = constraints.maxHeight;
                  const storeAnchor = Offset(0.22, 0.72);
                  const destAnchor = Offset(0.78, 0.3);
                  return Stack(
                    children: [
                      Positioned.fill(
                        child: DecoratedBox(
                          decoration: const BoxDecoration(
                            gradient: AppColors.softMintGradient,
                          ),
                          child: CustomPaint(
                            painter: _MapPreviewPainter(hasRoute: hasPin),
                          ),
                        ),
                      ),
                      if (!hasPin)
                        Center(
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Container(
                                width: 40,
                                height: 40,
                                decoration: BoxDecoration(
                                  color: Colors.white.withValues(alpha: 0.86),
                                  shape: BoxShape.circle,
                                ),
                                child: const Icon(
                                  Icons.pin_drop_outlined,
                                  color: AppColors.leaf,
                                  size: 21,
                                ),
                              ),
                              const SizedBox(height: 6),
                              Text(
                                'No delivery pin yet',
                                style: textTheme.bodySmall?.copyWith(
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.w500,
                                  color: AppColors.textSecondary,
                                ),
                              ),
                            ],
                          ),
                        )
                      else ...[
                        Positioned(
                          left: width * storeAnchor.dx - 17,
                          top: height * storeAnchor.dy - 17,
                          child: const _PreviewMarker(
                            background: AppColors.forest,
                            icon: Icons.storefront_rounded,
                          ),
                        ),
                        Positioned(
                          left: width * destAnchor.dx - 17,
                          top: height * destAnchor.dy - 17,
                          child: const _PreviewMarker(
                            background: AppColors.leaf,
                            icon: Icons.home_rounded,
                          ),
                        ),
                      ],
                    ],
                  );
                },
              ),
            ),
          ),
          const SizedBox(height: 12),
          OutlinedButton.icon(
            onPressed: onPick,
            icon: const Icon(Icons.pin_drop_outlined, size: 19),
            label: const Text('Choose on map'),
          ),
          if (hasPin) ...[
            const SizedBox(height: 8),
            Text(
              'The final delivery fee is shown on the bill before payment.',
              style: textTheme.bodySmall?.copyWith(
                fontSize: 12,
                color: AppColors.textSecondary,
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _PreviewMarker extends StatelessWidget {
  const _PreviewMarker({required this.background, required this.icon});

  final Color background;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 34,
      height: 34,
      decoration: BoxDecoration(
        color: background,
        shape: BoxShape.circle,
        border: Border.all(color: Colors.white, width: 2.4),
        boxShadow: const [
          BoxShadow(
            color: Color(0x33206A2A),
            blurRadius: 10,
            offset: Offset(0, 4),
          ),
        ],
      ),
      child: Icon(icon, color: Colors.white, size: 17),
    );
  }
}

class _MapPreviewPainter extends CustomPainter {
  const _MapPreviewPainter({required this.hasRoute});

  final bool hasRoute;

  @override
  void paint(Canvas canvas, Size size) {
    final roadPaint = Paint()
      ..color = Colors.white.withValues(alpha: 0.72)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 10
      ..strokeCap = StrokeCap.round;
    final thinRoadPaint = Paint()
      ..color = Colors.white.withValues(alpha: 0.55)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 5
      ..strokeCap = StrokeCap.round;

    final road = Path()
      ..moveTo(-8, size.height * 0.78)
      ..quadraticBezierTo(
        size.width * 0.32,
        size.height * 0.2,
        size.width + 8,
        size.height * 0.42,
      );
    canvas.drawPath(road, roadPaint);

    final crossRoad = Path()
      ..moveTo(size.width * 0.62, -8)
      ..quadraticBezierTo(
        size.width * 0.55,
        size.height * 0.55,
        size.width * 0.18,
        size.height + 8,
      );
    canvas.drawPath(crossRoad, thinRoadPaint);

    final blockPaint = Paint()
      ..color = AppColors.mint.withValues(alpha: 0.55)
      ..style = PaintingStyle.fill;
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(
          size.width * 0.06,
          size.height * 0.08,
          size.width * 0.22,
          size.height * 0.2,
        ),
        const Radius.circular(10),
      ),
      blockPaint,
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(
          size.width * 0.72,
          size.height * 0.62,
          size.width * 0.22,
          size.height * 0.26,
        ),
        const Radius.circular(10),
      ),
      blockPaint,
    );

    if (hasRoute) {
      final routePaint = Paint()
        ..color = AppColors.leaf
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3.4
        ..strokeCap = StrokeCap.round;
      final route = Path()
        ..moveTo(size.width * 0.22, size.height * 0.72)
        ..cubicTo(
          size.width * 0.42,
          size.height * 0.55,
          size.width * 0.52,
          size.height * 0.42,
          size.width * 0.78,
          size.height * 0.3,
        );
      canvas.drawPath(route, routePaint);

      final dashPaint = Paint()
        ..color = Colors.white
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.4
        ..strokeCap = StrokeCap.round;
      canvas.drawPath(route, dashPaint);
    }
  }

  @override
  bool shouldRepaint(covariant _MapPreviewPainter oldDelegate) {
    return oldDelegate.hasRoute != hasRoute;
  }
}

class _BillInfoRow extends StatelessWidget {
  const _BillInfoRow({
    required this.icon,
    required this.label,
    required this.value,
  });

  final IconData icon;
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          width: 34,
          height: 34,
          decoration: const BoxDecoration(
            color: AppColors.mintLight,
            shape: BoxShape.circle,
          ),
          child: Icon(icon, size: 18, color: AppColors.forest),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                label,
                style: textTheme.bodySmall?.copyWith(
                  fontSize: 11.5,
                  color: AppColors.textSecondary,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                value,
                style: textTheme.bodyMedium?.copyWith(
                  fontSize: 13,
                  fontWeight: FontWeight.w500,
                  color: AppColors.charcoal,
                  height: 1.35,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _CheckoutItemRow extends StatelessWidget {
  const _CheckoutItemRow({required this.item, required this.lineTotal});

  final CartItem item;
  final double lineTotal;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final product = item.product;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        SizedBox(
          width: 54,
          height: 54,
          child: Stack(
            clipBehavior: Clip.none,
            children: [
              ProductImage(
                product: product,
                size: 48,
                radius: 14,
                padding: 3,
                fit: BoxFit.contain,
              ),
              Positioned(
                right: -2,
                bottom: -2,
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 6,
                    vertical: 2,
                  ),
                  decoration: BoxDecoration(
                    color: AppColors.forest,
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: Colors.white, width: 1.5),
                  ),
                  child: Text(
                    '${formatQuantity(item.quantity)}×',
                    style: textTheme.labelSmall?.copyWith(
                      fontSize: 10,
                      fontWeight: FontWeight.w700,
                      color: Colors.white,
                      height: 1.1,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                product.name,
                style: textTheme.titleSmall?.copyWith(
                  fontSize: 13.5,
                  fontWeight: FontWeight.w600,
                  color: AppColors.charcoal,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                '${formatMoney(product.price)} per ${product.unit}',
                style: textTheme.bodySmall?.copyWith(
                  fontSize: 12,
                  color: AppColors.textSecondary,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(width: 8),
        Text(
          formatMoney(lineTotal),
          style: textTheme.titleSmall?.copyWith(
            fontSize: 13.5,
            fontWeight: FontWeight.w600,
            color: AppColors.charcoal,
          ),
        ),
      ],
    );
  }
}

class _PaymentMethodCard extends StatelessWidget {
  const _PaymentMethodCard({
    super.key,
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.selected,
    required this.onTap,
  });

  final String title;
  final String subtitle;
  final IconData icon;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(22),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            gradient: selected ? AppColors.softMintGradient : null,
            color: selected ? null : AppColors.surface,
            borderRadius: BorderRadius.circular(22),
            border: Border.all(
              color: selected ? AppColors.leaf : AppColors.border,
              width: selected ? 1.6 : 1,
            ),
            boxShadow: const [
              BoxShadow(
                color: Color(0x0D0B1F10),
                blurRadius: 14,
                offset: Offset(0, 5),
              ),
            ],
          ),
          child: Row(
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: selected ? AppColors.leaf : AppColors.mint,
                  borderRadius: BorderRadius.circular(15),
                ),
                child: Icon(
                  icon,
                  size: 22,
                  color: selected ? Colors.white : AppColors.forest,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: textTheme.titleSmall?.copyWith(
                        fontSize: 14.5,
                        fontWeight: FontWeight.w600,
                        color: AppColors.charcoal,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      subtitle,
                      style: textTheme.bodySmall?.copyWith(
                        fontSize: 12,
                        height: 1.35,
                        color: AppColors.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Container(
                width: 24,
                height: 24,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: selected ? AppColors.ctaGradient : null,
                  color: selected ? null : AppColors.fieldFill,
                  border: Border.all(
                    color: selected
                        ? Colors.transparent
                        : AppColors.borderStrong,
                    width: 1.4,
                  ),
                ),
                child: selected
                    ? const Icon(
                        Icons.check_rounded,
                        size: 16,
                        color: Colors.white,
                      )
                    : null,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _PaymentBottomBar extends StatelessWidget {
  const _PaymentBottomBar({
    required this.checkout,
    required this.total,
    required this.onPlaceOrder,
  });

  final CheckoutProvider checkout;
  final double total;
  final VoidCallback onPlaceOrder;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return Row(
      children: [
        Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Total',
              style: textTheme.bodySmall?.copyWith(
                fontSize: 11.5,
                color: AppColors.textSecondary,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              formatMoney(total),
              style: textTheme.titleLarge?.copyWith(
                fontSize: 20,
                fontWeight: FontWeight.w700,
                color: AppColors.forestDark,
              ),
            ),
          ],
        ),
        const SizedBox(width: 14),
        Expanded(
          child: GradientButton(
            label: checkout.isPlacingOrder ? 'Placing order...' : 'Place order',
            icon: checkout.isPlacingOrder ? null : Icons.lock_outline_rounded,
            height: 54,
            isLoading: checkout.isPlacingOrder,
            onPressed: checkout.isPlacingOrder ? null : onPlaceOrder,
          ),
        ),
      ],
    );
  }
}
