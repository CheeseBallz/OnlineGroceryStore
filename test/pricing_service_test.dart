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
    });

    test('delivery fee is always the flat Rs. 500', () {
      expect(pricing.deliveryFee(), 500.0);
      expect(PricingService.flatDeliveryFee, 500.0);
    });

    test('total is subtotal plus the flat delivery fee', () {
      final items = [CartItem(product: productNamed('apple'), quantity: 0.5)];

      expect(pricing.subtotal(items), 100.0);
      expect(pricing.total(items), 600.0);
    });

    test('line total and total round to 2 decimal places', () {
      const product = Product(name: 'test', price: 10.006, unit: 'kg');
      final items = [CartItem(product: product, quantity: 1)];

      expect(pricing.lineTotal(items.first), 10.01);
      expect(pricing.subtotal(items), 10.01);
      expect(pricing.total(items), 510.01);
    });

    test('round2 rounds to two decimal places', () {
      expect(PricingService.round2(1.239), 1.24);
      expect(PricingService.round2(10.0), 10.0);
    });

    test('empty cart subtotal is zero, total is only the delivery fee', () {
      expect(pricing.subtotal(const []), 0.0);
      expect(pricing.total(const []), 500.0);
    });
  });
}
