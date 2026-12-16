import 'package:flutter_test/flutter_test.dart';
import 'package:onlinegrocerystore/data/catalog.dart';

void main() {
  test('catalog contains exactly 20 products', () {
    expect(catalog, hasLength(20));
  });

  test('catalog names are unique and every product has valid data', () {
    final names = catalog.map((product) => product.name).toSet();

    expect(names, hasLength(catalog.length));
    for (final product in catalog) {
      expect(product.name.trim(), isNotEmpty);
      expect(product.unit.trim(), isNotEmpty);
      expect(product.price, greaterThan(0));
    }
  });
}
