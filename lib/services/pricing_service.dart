import '../models/cart_item.dart';

/// Single source of truth for all money calculations.
///
/// Pure Dart: this file must not import Flutter or Firebase. The cart screen,
/// checkout bill and saved order all use these same methods, so their totals
/// cannot drift apart.
class PricingService {
  /// Distance tiers: up to 5 km = 100, up to 10 km = 200, otherwise 300.
  static const double distanceTier1Fee = 100.0;
  static const double distanceTier2Fee = 200.0;
  static const double distanceTier3Fee = 300.0;

  /// Weight surcharge: <= 5 kg = 0, <= 10 kg = 50, > 10 kg = 100.
  static const double weightTier1Fee = 0.0;
  static const double weightTier2Fee = 50.0;
  static const double weightTier3Fee = 100.0;

  /// Distinct-line surcharge: <= 2 lines = 0, <= 5 lines = 25, > 5 lines = 50.
  static const double itemTier1Fee = 0.0;
  static const double itemTier2Fee = 25.0;
  static const double itemTier3Fee = 50.0;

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

  /// Total hidden shipping weight of the cart, in kilograms.
  double totalWeightKg(List<CartItem> items) {
    final sum = items.fold<double>(
      0,
      (runningTotal, item) => runningTotal + item.weightKg,
    );
    return round2(sum);
  }

  /// Number of distinct cart lines.
  int lineCount(List<CartItem> items) => items.length;

  /// ORS road-distance fee in rupees.
  double distanceFee(double distanceKm) {
    if (distanceKm <= 5) {
      return distanceTier1Fee;
    }
    if (distanceKm <= 10) {
      return distanceTier2Fee;
    }
    return distanceTier3Fee;
  }

  /// Hidden weight surcharge in rupees.
  double weightSurcharge(double totalWeightKg) {
    if (totalWeightKg <= 5) {
      return weightTier1Fee;
    }
    if (totalWeightKg <= 10) {
      return weightTier2Fee;
    }
    return weightTier3Fee;
  }

  /// Hidden distinct-item surcharge in rupees.
  double itemSurcharge(int lines) {
    if (lines <= 2) {
      return itemTier1Fee;
    }
    if (lines <= 5) {
      return itemTier2Fee;
    }
    return itemTier3Fee;
  }

  /// Final delivery fee = distance fee + weight surcharge + item surcharge.
  double deliveryFee({
    required double distanceKm,
    required double totalWeightKg,
    required int lineCount,
  }) {
    return round2(
      distanceFee(distanceKm) +
          weightSurcharge(totalWeightKg) +
          itemSurcharge(lineCount),
    );
  }

  /// Delivery fee for a concrete cart and route distance.
  double deliveryFeeFor({
    required List<CartItem> items,
    required double distanceKm,
  }) {
    return deliveryFee(
      distanceKm: distanceKm,
      totalWeightKg: totalWeightKg(items),
      lineCount: lineCount(items),
    );
  }

  /// Final bill: subtotal + delivery fee. No discount.
  double totalFor({
    required List<CartItem> items,
    required double distanceKm,
  }) {
    return round2(
      subtotal(items) +
          deliveryFeeFor(items: items, distanceKm: distanceKm),
    );
  }
}
