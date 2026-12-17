import 'package:flutter_test/flutter_test.dart';
import 'package:onlinegrocerystore/data/catalog.dart';
import 'package:onlinegrocerystore/providers/cart_provider.dart';
import 'package:onlinegrocerystore/services/pricing_service.dart';

void main() {
  late CartProvider cart;

  final apple = catalog.firstWhere((product) => product.name == 'apple');
  final milk = catalog.firstWhere((product) => product.name == 'milk');

  setUp(() {
    cart = CartProvider(PricingService());
  });

  tearDown(() {
    cart.dispose();
  });

  test('adds a new item and calculates subtotal and weight', () {
    expect(cart.addItem(apple, 1), isTrue);

    expect(cart.itemCount, 1);
    expect(cart.items.single.product.name, 'apple');
    expect(cart.items.single.quantity, 1);
    expect(cart.subtotal, 200.0);
    expect(cart.totalWeightKg, 1.0);
  });

  test('merges a duplicate product into the existing line', () {
    expect(cart.addItem(apple, 1), isTrue);
    expect(cart.addItem(apple, 0.5), isTrue);

    expect(cart.itemCount, 1);
    expect(cart.items.single.quantity, 1.5);
    expect(cart.subtotal, 300.0);
  });

  test('keeps different products on separate lines', () {
    cart.addItem(apple, 1);
    cart.addItem(milk, 2);

    expect(cart.itemCount, 2);
    expect(cart.subtotal, 640.0);
    expect(cart.totalWeightKg, 3.06);
  });

  test('refuses invalid quantities and keeps the original line', () {
    expect(cart.addItem(apple, 0.001), isFalse);
    expect(cart.addItem(apple, 1.234), isFalse);
    expect(cart.addItem(apple, double.nan), isFalse);
    expect(cart.addItem(apple, double.infinity), isFalse);
    expect(cart.isEmpty, isTrue);

    expect(cart.addItem(apple, 60), isTrue);
    expect(cart.addItem(apple, 50), isFalse);

    expect(cart.itemCount, 1);
    expect(cart.items.single.quantity, 60);
  });

  test('removeItem deletes the matching line', () {
    cart.addItem(apple, 1);
    cart.addItem(milk, 1);

    cart.removeItem(apple);

    expect(cart.itemCount, 1);
    expect(cart.items.single.product.name, 'milk');
  });

  test('clear empties the cart', () {
    cart.addItem(apple, 2);
    cart.addItem(milk, 1);

    cart.clear();

    expect(cart.isEmpty, isTrue);
    expect(cart.subtotal, 0.0);
    expect(cart.totalWeightKg, 0.0);
  });

  test('logout clears the cart so another account cannot see it', () {
    cart.setCurrentUser('user-1');
    cart.addItem(apple, 2);

    cart.setCurrentUser(null);

    expect(cart.isEmpty, isTrue);
  });

  test('switching accounts clears the cart', () {
    cart.setCurrentUser('user-1');
    cart.addItem(apple, 2);

    cart.setCurrentUser('user-2');

    expect(cart.isEmpty, isTrue);
  });
}
