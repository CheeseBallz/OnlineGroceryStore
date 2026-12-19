import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:onlinegrocerystore/models/product.dart';
import 'package:onlinegrocerystore/theme/category_style.dart';
import 'package:onlinegrocerystore/widgets/product_image.dart';

void main() {
  test('category styling is deterministic and generated from the name', () {
    final fruits = categoryStyleFor('  Fruits ');
    final lower = categoryStyleFor('fruits');
    final vegetables = categoryStyleFor('Vegetables');

    expect(fruits.initial, 'F');
    expect(fruits.background, lower.background);
    expect(fruits.foreground, lower.foreground);
    expect(vegetables.initial, 'V');
    expect(vegetables.background, isNot(fruits.background));
    expect(categoryStyleFor('   ').initial, '?');

    final background = HSLColor.fromColor(fruits.background);
    final foreground = HSLColor.fromColor(fruits.foreground);
    expect(background.lightness, greaterThan(foreground.lightness));
  });

  testWidgets('product image fallback uses a generic basket placeholder', (
    tester,
  ) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: ProductImage(
            product: Product(
              name: 'apple',
              price: 200,
              unit: 'kg',
              category: 'Fruits',
            ),
            size: 72,
          ),
        ),
      ),
    );

    expect(find.byIcon(Icons.shopping_basket_rounded), findsOneWidget);
    expect(find.text('🍎'), findsNothing);
    expect(find.text('F'), findsNothing);
  });
}
