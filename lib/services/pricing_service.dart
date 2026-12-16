import '../models/cart_item.dart';

/// Single source of truth for all money calculations.
///
/// Pure Dart: this file must not import Flutter or Firebase. The cart screen,
/// checkout bill and saved order all use these same methods, so their totals
/// cannot drift apart.
class PricingService {
  /// Flat delivery fee for every order (distance does not change it).
  static const double flatDeliveryFee = 500.0;

  /// Rounds a money value to 2 decimal places.
  static double round2(double value) => (value * 100).round() / 100;

  /// Price of one cart line, rounded to 2 decimals.
  double lineTotal(CartItem item) {
    return round2(item.product.price * item.quantity);
  }

  /// Sum of all rounded line totals.
  double subtotal(List<CartItem> items) {
    final sum = items.fold<double>(
      0,
      (runningTotal, item) => runningTotal + lineTotal(item),
    );
    return round2(sum);
  }

  /// Flat Rs. 500 delivery fee. Kept as a method so the pricing pipeline stays
  /// in one place.
  double deliveryFee() => flatDeliveryFee;

  /// Final bill: subtotal + flat delivery fee. No discount.
  double total(List<CartItem> items) {
    return round2(subtotal(items) + flatDeliveryFee);
  }
}
