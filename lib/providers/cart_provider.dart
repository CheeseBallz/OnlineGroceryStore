import 'package:flutter/foundation.dart';

import '../models/cart_item.dart';
import '../models/product.dart';
import '../services/pricing_service.dart';

/// In-memory cart. Totals always come from [PricingService].
class CartProvider extends ChangeNotifier {
  CartProvider(this._pricing);

  final PricingService _pricing;
  final List<CartItem> _items = <CartItem>[];
  String? _uid;

  List<CartItem> get items => List<CartItem>.unmodifiable(_items);
  bool get isEmpty => _items.isEmpty;
  int get itemCount => _items.length;
  int get lineCount => _items.length;
  double get subtotal => _pricing.subtotal(_items);
  double get totalWeightKg => _pricing.totalWeightKg(_items);

  CartItem? itemFor(Product product) {
    for (final item in _items) {
      if (_sameProduct(item.product, product)) {
        return item;
      }
    }
    return null;
  }

  double lineTotal(CartItem item) => _pricing.lineTotal(item);

  bool _sameProduct(Product a, Product b) {
    if (a.id.isNotEmpty && b.id.isNotEmpty) {
      return a.id == b.id;
    }
    return a.name == b.name;
  }

  /// Adds a quantity to the matching line, or creates a new line.
  ///
  /// Returns false when the requested quantity is invalid or when the merged
  /// line would exceed 100. In that case the cart is left unchanged.
  bool addItem(Product product, double quantity) {
    if (!quantity.isFinite || quantity <= 0 || quantity > 100) {
      return false;
    }

    // Enforce the two-decimal rule at the provider boundary too; screens
    // validate it, but the cart is a public API used by tests and dialogs.
    final rounded = double.parse(quantity.toStringAsFixed(2));
    if (rounded != quantity) {
      return false;
    }

    final index = _items.indexWhere(
      (item) => _sameProduct(item.product, product),
    );

    if (index == -1) {
      _items.add(CartItem(product: product, quantity: quantity));
      notifyListeners();
      return true;
    }

    final existing = _items[index];
    // Round to 2 decimals so values like 0.1 + 0.2 never drift to 0.30000000000000004.
    final mergedQuantity = PricingService.round2(existing.quantity + quantity);
    if (mergedQuantity > 100) {
      return false;
    }

    _items[index] = existing.copyWithQuantity(mergedQuantity);
    notifyListeners();
    return true;
  }

  void removeItem(Product product) {
    final index = _items.indexWhere(
      (item) => _sameProduct(item.product, product),
    );
    if (index == -1) {
      return;
    }
    _items.removeAt(index);
    notifyListeners();
  }

  void clear() {
    if (_items.isEmpty) {
      return;
    }
    _items.clear();
    notifyListeners();
  }

  /// Invoked by the proxy provider. Clears the cart on logout or when a
  /// different account signs in, so one user never sees another's cart.
  void setCurrentUser(String? uid) {
    if (_uid == uid) {
      // The proxy can be created before the auth stream emits. Never keep a
      // pre-login cart around once we know the user is signed out.
      if (uid == null && _items.isNotEmpty) {
        _items.clear();
        notifyListeners();
      }
      return;
    }

    final previousUid = _uid;
    _uid = uid;
    final shouldClear = previousUid != null || uid == null;
    if (shouldClear && _items.isNotEmpty) {
      _items.clear();
      notifyListeners();
    }
  }
}
