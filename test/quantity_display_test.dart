import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:onlinegrocerystore/models/product.dart';
import 'package:onlinegrocerystore/providers/cart_provider.dart';
import 'package:onlinegrocerystore/services/pricing_service.dart';
import 'package:onlinegrocerystore/utils/formatters.dart';
import 'package:onlinegrocerystore/widgets/cart_line_tile.dart';
import 'package:onlinegrocerystore/widgets/quantity_input.dart';
import 'package:provider/provider.dart';

void main() {
  test('formatQuantityWithUnit disambiguates numeric package sizes', () {
    expect(formatQuantity(2), '2');
    expect(formatQuantityWithUnit(2, '1 L pack'), '2 × 1 L pack');
    expect(formatQuantityWithUnit(0.5, '500 g'), '0.5 × 500 g');
    expect(formatQuantityWithUnit(2, 'kg'), '2 kg');
    expect(formatQuantityWithUnit(1, '   '), '1');
  });

  testWidgets('cart line stepper shows only the selected number', (
    tester,
  ) async {
    const product = Product(
      id: 'p-juice',
      name: 'Apple Juice',
      price: 380,
      unit: '1 L pack',
      category: 'Beverages',
    );
    final cart = CartProvider(PricingService());
    addTearDown(cart.dispose);
    expect(cart.addItem(product, 2), isTrue);

    await tester.pumpWidget(
      ChangeNotifierProvider<CartProvider>.value(
        value: cart,
        child: MaterialApp(
          home: Scaffold(body: CartLineTile(item: cart.items.single)),
        ),
      ),
    );

    expect(find.text('2'), findsOneWidget);
    expect(find.text('2 1 L pack'), findsNothing);
    expect(find.text('21 L pack'), findsNothing);
    expect(find.text('Rs. 380.00 / 1 L pack'), findsOneWidget);
    expect(find.text('Rs. 760.00'), findsOneWidget);
  });

  testWidgets('quantity input keeps the number separate from its unit label', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: QuantityInput(
            unit: '1 L pack',
            initialQuantity: 2,
            onChanged: (_) {},
          ),
        ),
      ),
    );
    await tester.pump();

    final field = tester.widget<TextField>(find.byType(TextField));
    expect(field.controller?.text, '2');
    expect(field.decoration?.suffixText, isNull);
    expect(find.text('Unit: 1 L pack'), findsOneWidget);
  });
}
