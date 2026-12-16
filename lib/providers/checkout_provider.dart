// Public named parameters cannot be initializing formals because the matching
// fields are private; keeping the friendly parameter names is intentional.
// ignore_for_file: prefer_initializing_formals

import 'dart:math';

import 'package:flutter/foundation.dart';

import '../models/cart_item.dart';
import '../models/order.dart';
import '../services/order_service.dart';
import '../services/pricing_service.dart';

/// Checkout form state and the order-placement workflow.
class CheckoutProvider extends ChangeNotifier {
  CheckoutProvider({
    required OrderService orderService,
    required PricingService pricingService,
  }) : _orderService = orderService,
       _pricing = pricingService;

  static const Duration placeOrderTimeout = Duration(seconds: 15);

  final OrderService _orderService;
  final PricingService _pricing;
  final Random _random = Random();

  String? _uid;
  String _deliveryAddress = '';
  String _billingAddress = '';
  bool _sameAsDelivery = false;
  double? _distanceKm;
  String? _paymentMethod;
  bool _isPlacingOrder = false;
  String? _errorMessage;
  Order? _lastOrder;
  bool _disposed = false;

  String get deliveryAddress => _deliveryAddress;
  String get billingAddress => _billingAddress;
  bool get sameAsDelivery => _sameAsDelivery;
  double? get distanceKm => _distanceKm;
  String? get paymentMethod => _paymentMethod;
  bool get isPlacingOrder => _isPlacingOrder;
  String? get errorMessage => _errorMessage;
  Order? get lastOrder => _lastOrder;

  String get billingAddressForOrder =>
      _sameAsDelivery ? _deliveryAddress : _billingAddress;

  void setAddresses({required String delivery, required String billing}) {
    _deliveryAddress = delivery.trim();
    _billingAddress = billing.trim();
    _notify();
  }

  void setSameAsDelivery(bool value) {
    if (_sameAsDelivery == value) {
      return;
    }
    _sameAsDelivery = value;
    _notify();
  }

  void setDistance(double value) {
    _distanceKm = value;
    _notify();
  }

  void setPaymentMethod(String? method) {
    if (_paymentMethod == method) {
      return;
    }
    _paymentMethod = method;
    _notify();
  }

  /// Called by the proxy provider on login/logout/account change.
  void setCurrentUser(String? uid) {
    if (_uid == uid) {
      if (uid == null && _hasState) {
        _clearState();
        _notify();
      }
      return;
    }

    final previousUid = _uid;
    _uid = uid;
    final shouldClear = previousUid != null || uid == null;
    if (shouldClear && _hasState) {
      _clearState();
      _notify();
    }
  }

  bool get _hasState =>
      _deliveryAddress.isNotEmpty ||
      _billingAddress.isNotEmpty ||
      _sameAsDelivery ||
      _distanceKm != null ||
      _paymentMethod != null ||
      _isPlacingOrder ||
      _errorMessage != null ||
      _lastOrder != null;

  /// Fresh checkout form. Safe to call from a post-frame callback.
  void reset() {
    _clearState();
    _notify();
  }

  void _clearState() {
    _deliveryAddress = '';
    _billingAddress = '';
    _sameAsDelivery = false;
    _distanceKm = null;
    _paymentMethod = null;
    _isPlacingOrder = false;
    _errorMessage = null;
    _lastOrder = null;
  }

  /// Builds an order, writes it once with a 15 s timeout, and returns it.
  ///
  /// Returns null on failure and leaves the cart untouched; the caller clears
  /// the cart only after this method returns a non-null order.
  Future<Order?> placeOrder(List<CartItem> items) async {
    if (_isPlacingOrder) {
      return null;
    }

    _errorMessage = null;

    final uid = _uid;
    if (uid == null) {
      _errorMessage = 'You must be signed in to place an order.';
      _notify();
      return null;
    }
    if (items.isEmpty) {
      _errorMessage = 'Your cart is empty. Add items before checking out.';
      _notify();
      return null;
    }
    if (_deliveryAddress.length < 5) {
      _errorMessage = 'Please enter a valid delivery address.';
      _notify();
      return null;
    }
    final billing = billingAddressForOrder;
    if (billing.length < 5) {
      _errorMessage = 'Please enter a valid billing address.';
      _notify();
      return null;
    }
    final distance = _distanceKm;
    if (distance == null || !distance.isFinite || distance <= 0) {
      _errorMessage = 'Please enter a distance greater than 0 km.';
      _notify();
      return null;
    }
    final method = _paymentMethod;
    if (method != 'cod' && method != 'card') {
      _errorMessage = 'Please choose a payment method.';
      _notify();
      return null;
    }

    _isPlacingOrder = true;
    _notify();

    try {
      final orderItems = items.map((item) {
        return OrderItem(
          name: item.product.name,
          qty: item.quantity,
          unit: item.product.unit,
          unitPrice: item.product.price,
          lineTotal: _pricing.lineTotal(item),
        );
      }).toList();

      final order = Order(
        uid: uid,
        items: orderItems,
        subtotal: _pricing.subtotal(items),
        deliveryFee: _pricing.deliveryFee(),
        total: _pricing.total(items),
        paymentMethod: method!,
        deliveryAddress: _deliveryAddress,
        billingAddress: billing,
        distanceKm: distance,
        trackingId: _generateTrackingId(),
        createdAt: DateTime.now(),
      );

      await _orderService.placeOrder(order: order, timeout: placeOrderTimeout);

      if (_disposed || _uid != uid) {
        _errorMessage = 'Your session changed before the order completed.';
        return null;
      }

      _lastOrder = order;
      return order;
    } on OrderFailure catch (failure) {
      _errorMessage = failure.message;
      return null;
    } catch (_) {
      _errorMessage = 'Could not place your order. Please try again.';
      return null;
    } finally {
      _isPlacingOrder = false;
      _notify();
    }
  }

  String _generateTrackingId() {
    final digits = 1000 + _random.nextInt(9000);
    return 'TRK$digits';
  }

  void _notify() {
    if (!_disposed) {
      notifyListeners();
    }
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
