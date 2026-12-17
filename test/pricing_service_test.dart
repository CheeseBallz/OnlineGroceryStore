import 'package:flutter_test/flutter_test.dart';
import 'package:onlinegrocerystore/data/catalog.dart';
import 'package:onlinegrocerystore/models/cart_item.dart';
import 'package:onlinegrocerystore/models/product.dart';
import 'package:onlinegrocerystore/services/pricing_service.dart';

void main() {
  final pricing = PricingService();

  Product productNamed(String name) {
    return catalog.firstWhere((product) => product.name == name);
  }

  group('PricingService', () {
    test('subtotal is the sum of price * quantity', () {
      final items = [
        CartItem(product: productNamed('apple'), quantity: 1),
        CartItem(product: productNamed('milk'), quantity: 2),
      ];

      expect(pricing.lineTotal(items.first), 200.0);
      expect(pricing.subtotal(items), 640.0);
      expect(pricing.totalWeightKg(items), 3.06);
      expect(pricing.lineCount(items), 2);
    });

    test('distance fee uses the three ORS tiers', () {
      expect(pricing.distanceFee(2), 100.0);
      expect(pricing.distanceFee(5), 100.0);
      expect(pricing.distanceFee(5.01), 200.0);
      expect(pricing.distanceFee(10), 200.0);
      expect(pricing.distanceFee(10.01), 300.0);
    });

    test('weight surcharge uses the approved tiers', () {
      expect(pricing.weightSurcharge(5), 0.0);
      expect(pricing.weightSurcharge(5.01), 50.0);
      expect(pricing.weightSurcharge(10), 50.0);
      expect(pricing.weightSurcharge(10.01), 100.0);
    });

    test('item surcharge uses distinct line count', () {
      expect(pricing.itemSurcharge(0), 0.0);
      expect(pricing.itemSurcharge(2), 0.0);
      expect(pricing.itemSurcharge(3), 25.0);
      expect(pricing.itemSurcharge(5), 25.0);
      expect(pricing.itemSurcharge(6), 50.0);
    });

    test('delivery fee adds distance, weight and item surcharges', () {
      expect(
        pricing.deliveryFee(
          distanceKm: 7.5,
          totalWeightKg: 6,
          lineCount: 3,
        ),
        275.0,
      );
      expect(
        pricing.deliveryFeeFor(
          items: [CartItem(product: productNamed('apple'), quantity: 1.5)],
          distanceKm: 2,
        ),
        100.0,
      );
    });

    test('total combines subtotal and the calculated delivery fee', () {
      final items = [
        CartItem(product: productNamed('apple'), quantity: 1.5),
        CartItem(product: productNamed('milk'), quantity: 2),
      ];

      expect(pricing.subtotal(items), 740.0);
      expect(
        pricing.totalFor(items: items, distanceKm: 7.5),
        940.0,
      );
    });

    test('line total and totals round to 2 decimal places', () {
      const product = Product(name: 'test', price: 10.006, unit: 'kg');
      final items = [CartItem(product: product, quantity: 1)];

      expect(pricing.lineTotal(items.first), 10.01);
      expect(pricing.subtotal(items), 10.01);
      expect(
        pricing.totalFor(items: items, distanceKm: 1),
        110.01,
      );
    });

    test('round2 rounds to two decimal places', () {
      expect(PricingService.round2(1.239), 1.24);
      expect(PricingService.round2(10.0), 10.0);
    });

    test('empty cart pays only the distance fee', () {
      expect(pricing.subtotal(const []), 0.0);
      expect(
        pricing.deliveryFee(
          distanceKm: 2,
          totalWeightKg: 0,
          lineCount: 0,
        ),
        100.0,
      );
    });
  });
}
