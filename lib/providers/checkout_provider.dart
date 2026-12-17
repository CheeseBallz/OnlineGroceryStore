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
  String _customerName = '';
  String _customerPhone = '';
  double? _deliveryLat;
  double? _deliveryLng;
  String _deliveryAddress = '';
  String _billingAddress = '';
  bool _sameAsDelivery = false;
  double? _distanceKm;
  String? _paymentMethod;
  bool _isPlacingOrder = false;
  String? _errorMessage;
  Order? _lastOrder;
  bool _disposed = false;

  String get customerName => _customerName;
  String get customerPhone => _customerPhone;
  double? get deliveryLat => _deliveryLat;
  double? get deliveryLng => _deliveryLng;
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

  double get distanceFee => _pricing.distanceFee(_distanceKm ?? 0);

  double weightSurchargeFor(List<CartItem> items) =>
      _pricing.weightSurcharge(_pricing.totalWeightKg(items));

  double itemSurchargeFor(List<CartItem> items) =>
      _pricing.itemSurcharge(items.length);

  double deliveryFeeFor(List<CartItem> items) {
    return _pricing.deliveryFee(
      distanceKm: _distanceKm ?? 0,
      totalWeightKg: _pricing.totalWeightKg(items),
      lineCount: items.length,
    );
  }

  double totalFor(List<CartItem> items) {
    return PricingService.round2(
      _pricing.subtotal(items) + deliveryFeeFor(items),
    );
  }

  void setCustomer({required String name, required String phone}) {
    _customerName = name.trim();
    _customerPhone = phone.trim();
    _notify();
  }

  void setDeliveryLocation({
    required double lat,
    required double lng,
    required String address,
    required double distanceKm,
  }) {
    _deliveryLat = lat;
    _deliveryLng = lng;
    _deliveryAddress = address.trim();
    _distanceKm = distanceKm;
    _notify();
  }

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
      _customerName.isNotEmpty ||
      _customerPhone.isNotEmpty ||
      _deliveryLat != null ||
      _deliveryLng != null ||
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
    _customerName = '';
    _customerPhone = '';
    _deliveryLat = null;
    _deliveryLng = null;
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
    if (_customerName.length < 2) {
      _errorMessage = 'Please add your full name before checkout.';
      _notify();
      return null;
    }
    final digits = _customerPhone.replaceAll(RegExp(r'\D'), '');
    if (digits.length < 10 || digits.length > 15) {
      _errorMessage = 'Please add a valid phone number before checkout.';
      _notify();
      return null;
    }
    if (_deliveryAddress.length < 5) {
      _errorMessage = 'Please choose a valid delivery location on the map.';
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
      _errorMessage = 'Please choose a delivery location so we can calculate '
          'the road distance.';
      _notify();
      return null;
    }
    final lat = _deliveryLat;
    final lng = _deliveryLng;
    if (lat == null || lng == null) {
      _errorMessage = 'Please choose your delivery location on the map.';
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
          productId: item.product.id,
          weightKg: item.weightKg,
        );
      }).toList();

      final subtotal = _pricing.subtotal(items);
      final fee = _pricing.deliveryFeeFor(
        items: items,
        distanceKm: distance,
      );
      final order = Order(
        uid: uid,
        items: orderItems,
        subtotal: subtotal,
        deliveryFee: fee,
        total: PricingService.round2(subtotal + fee),
        paymentMethod: method!,
        deliveryAddress: _deliveryAddress,
        billingAddress: billing,
        distanceKm: distance,
        trackingId: _generateTrackingId(),
        customerName: _customerName,
        customerPhone: _customerPhone,
        deliveryLat: lat,
        deliveryLng: lng,
        totalWeightKg: _pricing.totalWeightKg(items),
        lineCount: items.length,
        status: OrderStatuses.pending,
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
