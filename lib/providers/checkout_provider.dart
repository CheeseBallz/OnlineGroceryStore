// Public named parameters cannot be initializing formals because the matching
// fields are private; keeping the friendly parameter names is intentional.
// ignore_for_file: prefer_initializing_formals

import 'dart:math';

import 'package:flutter/foundation.dart';

import '../config/app_config.dart';
import '../models/cart_item.dart';
import '../models/order.dart';
import '../services/order_service.dart';
import '../services/pricing_service.dart';
import '../utils/validators.dart';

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
  late final Random _random = _createRandom();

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
  String? _pendingTrackingId;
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
    _customerPhone = Validators.normalizeDigits(phone);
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
      _lastOrder != null ||
      _pendingTrackingId != null;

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
    _pendingTrackingId = null;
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
    if (Validators.name(_customerName) != null) {
      _errorMessage = 'Please add your full name before checkout.';
      _notify();
      return null;
    }
    if (Validators.phone(_customerPhone) != null) {
      _errorMessage = 'Please add a valid phone number before checkout.';
      _notify();
      return null;
    }
    if (Validators.address(_deliveryAddress) != null) {
      _errorMessage = 'Please choose a valid delivery location on the map.';
      _notify();
      return null;
    }
    final billing = billingAddressForOrder;
    if (Validators.address(billing) != null) {
      _errorMessage = 'Please enter a valid billing address.';
      _notify();
      return null;
    }
    final distance = _distanceKm;
    if (distance == null || !distance.isFinite || distance <= 0) {
      _errorMessage =
          'Please choose a delivery location so we can calculate '
          'the road distance.';
      _notify();
      return null;
    }
    if (distance > AppConfig.maxDeliveryRadiusKm) {
      _errorMessage =
          'This location is outside our '
          '${AppConfig.maxDeliveryRadiusKm.toStringAsFixed(0)} km delivery area.';
      _notify();
      return null;
    }
    final lat = _deliveryLat;
    final lng = _deliveryLng;
    if (lat == null ||
        lng == null ||
        !lat.isFinite ||
        !lng.isFinite ||
        lat < -90 ||
        lat > 90 ||
        lng < -180 ||
        lng > 180 ||
        (lat == 0 && lng == 0)) {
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
      final fee = _pricing.deliveryFeeFor(items: items, distanceKm: distance);
      final order = Order(
        uid: uid,
        items: orderItems,
        subtotal: subtotal,
        deliveryFee: fee,
        total: PricingService.round2(subtotal + fee),
        paymentMethod: method!,
        paymentStatus: PaymentStatuses.forMethod(method),
        deliveryAddress: _deliveryAddress,
        billingAddress: billing,
        distanceKm: distance,
        trackingId: _ensureTrackingId(),
        customerName: _customerName,
        customerPhone: Validators.normalizeDigits(_customerPhone),
        deliveryLat: lat,
        deliveryLng: lng,
        totalWeightKg: _pricing.totalWeightKg(items),
        lineCount: items.length,
        status: OrderStatuses.pending,
        createdAt: DateTime.now(),
      );

      await _orderService.placeOrder(order: order, timeout: placeOrderTimeout);

      // The write was committed. Return the order even if the provider was
      // disposed or the session changed mid-flight so callers do not retry and
      // duplicate a committed order.
      if (!_disposed && _uid == uid) {
        _lastOrder = order;
        _pendingTrackingId = null;
      }
      return order;
    } on OrderFailure catch (failure) {
      if (!_disposed && _uid == uid) {
        _errorMessage = failure.message;
      }
      return null;
    } catch (_) {
      if (!_disposed && _uid == uid) {
        _errorMessage = 'Could not place your order. Please try again.';
      }
      return null;
    } finally {
      if (!_disposed && _uid == uid) {
        _isPlacingOrder = false;
        _notify();
      }
    }
  }

  static Random _createRandom() {
    try {
      return Random.secure();
    } catch (_) {
      return Random();
    }
  }

  /// Reuses the same tracking ID across retries of a pending checkout so a
  /// timed-out commit cannot create a duplicate order.
  String _ensureTrackingId() {
    final existing = _pendingTrackingId;
    if (existing != null) {
      return existing;
    }
    final buffer = StringBuffer('TRK');
    for (var i = 0; i < 3; i++) {
      buffer.write(_random.nextInt(10000).toString().padLeft(4, '0'));
    }
    final trackingId = buffer.toString();
    _pendingTrackingId = trackingId;
    return trackingId;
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
