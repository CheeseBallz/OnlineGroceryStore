import 'package:onlinegrocerystore/models/product.dart';

/// Sample products for unit and widget tests. The production app has no
/// hardcoded catalog; admins add products to Firestore manually.
const testApple = Product(
  id: 'test-apple',
  name: 'apple',
  price: 200,
  unit: 'kg',
  category: 'Fruits',
  weightKg: 1,
);

const testMilk = Product(
  id: 'test-milk',
  name: 'milk',
  price: 220,
  unit: 'liter',
  category: 'Dairy',
  weightKg: 1.03,
);
