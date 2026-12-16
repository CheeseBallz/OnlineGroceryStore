import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:onlinegrocerystore/app_routes.dart';
import 'package:onlinegrocerystore/data/catalog.dart';
import 'package:onlinegrocerystore/models/order.dart';
import 'package:onlinegrocerystore/providers/cart_provider.dart';
import 'package:onlinegrocerystore/providers/checkout_provider.dart';
import 'package:onlinegrocerystore/screens/checkout.dart';
import 'package:onlinegrocerystore/services/order_service.dart';
import 'package:onlinegrocerystore/services/pricing_service.dart';
import 'package:provider/provider.dart';

void main() {
  testWidgets('three-step checkout saves a locked order and clears the cart', (
    tester,
  ) async {
    final pricing = PricingService();
    final cart = CartProvider(pricing);
    final orderService = _FakeOrderService();
    final checkout = CheckoutProvider(
      orderService: orderService,
      pricingService: pricing,
    );

    cart.setCurrentUser('user-1');
    checkout.setCurrentUser('user-1');
    final apple = catalog.firstWhere((product) => product.name == 'apple');
    cart.addItem(apple, 1);

    addTearDown(() {
      checkout.dispose();
      cart.dispose();
    });

    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider<CartProvider>.value(value: cart),
          ChangeNotifierProvider<CheckoutProvider>.value(value: checkout),
        ],
        child: MaterialApp(
          home: const CheckoutScreen(),
          onGenerateRoute: AppRoutes.onGenerateRoute,
        ),
      ),
    );
    await tester.pumpAndSettle();

    final addressFields = find.byType(TextFormField);
    expect(addressFields, findsNWidgets(3));
    await tester.enterText(addressFields.at(0), 'House 1, Street 2');
    await tester.enterText(addressFields.at(1), 'Office 3, Street 4');
    await tester.enterText(addressFields.at(2), '4.5');

    await tester.ensureVisible(find.text('Review bill'));
    await tester.tap(find.text('Review bill'));
    await tester.pumpAndSettle();

    expect(find.text('Bill summary'), findsOneWidget);
    expect(find.text('Rs. 700.00'), findsOneWidget);

    await tester.ensureVisible(find.text('Continue to payment'));
    await tester.tap(find.text('Continue to payment'));
    await tester.pumpAndSettle();

    expect(find.text('Payment'), findsOneWidget);
    await tester.tap(find.text('Cash on Delivery'));
    await tester.pump();

    await tester.ensureVisible(find.text('Place order'));
    await tester.tap(find.text('Place order'));
    await tester.pumpAndSettle();

    expect(find.text('Order placed successfully'), findsOneWidget);
    expect(find.textContaining('Tracking ID: TRK'), findsOneWidget);
    expect(find.text('Order is now LOCKED'), findsOneWidget);
    expect(cart.isEmpty, isTrue);
    expect(orderService.lastOrder, isNotNull);
    expect(orderService.lastOrder!.status, 'locked');
    expect(orderService.lastOrder!.paymentMethod, 'cod');
    expect(orderService.lastOrder!.total, 700.0);
    expect(orderService.lastOrder!.deliveryAddress, 'House 1, Street 2');
    expect(orderService.lastOrder!.billingAddress, 'Office 3, Street 4');
    expect(orderService.lastOrder!.distanceKm, 4.5);
  });
}

class _FakeOrderService implements OrderService {
  Order? lastOrder;

  @override
  Future<void> placeOrder({
    required Order order,
    Duration timeout = const Duration(seconds: 15),
  }) async {
    lastOrder = order;
  }
}
