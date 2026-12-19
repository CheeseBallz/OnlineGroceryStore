import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:onlinegrocerystore/models/order.dart';
import 'package:onlinegrocerystore/screens/order_success.dart';
import 'package:onlinegrocerystore/theme/app_theme.dart';

void main() {
  testWidgets('order success pulses the badge and ring once after pop-in', (
    tester,
  ) async {
    await tester.pumpWidget(_successApp());

    // The 460ms pop-in is still running: the one-shot pulse has not started.
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.byKey(const ValueKey('success-pulse-ring')), findsNothing);
    expect(find.byKey(const ValueKey('success-badge-pulse')), findsNothing);

    // Past the 460ms pop-in end, the pulse starts; move into its window.
    await tester.pump(const Duration(milliseconds: 240));
    await tester.pump(const Duration(milliseconds: 150));

    expect(find.byKey(const ValueKey('success-pulse-ring')), findsOneWidget);
    final badgePulse = tester.widget<Transform>(
      find.byKey(const ValueKey('success-badge-pulse')),
    );
    expect(badgePulse.transform.storage[0], greaterThan(1.0));

    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('success-pulse-ring')), findsNothing);
    expect(find.byKey(const ValueKey('success-badge-pulse')), findsNothing);

    // The one-shot pulse does not restart or loop.
    await tester.pump(const Duration(seconds: 2));
    expect(find.byKey(const ValueKey('success-pulse-ring')), findsNothing);
    expect(find.byKey(const ValueKey('success-badge-pulse')), findsNothing);
  });

  testWidgets('reduced motion skips the order success pop and pulse', (
    tester,
  ) async {
    tester.platformDispatcher.accessibilityFeaturesTestValue =
        const FakeAccessibilityFeatures(disableAnimations: true);
    addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);

    await tester.pumpWidget(_successApp());
    await tester.pump();

    final pop = tester.widget<Transform>(
      find.byKey(const ValueKey('success-badge-pop')),
    );
    expect(pop.transform.storage[0], closeTo(1.0, 0.001));
    expect(find.byKey(const ValueKey('success-pulse-ring')), findsNothing);
    expect(find.byKey(const ValueKey('success-badge-pulse')), findsNothing);

    await tester.pump(const Duration(milliseconds: 700));
    expect(find.byKey(const ValueKey('success-pulse-ring')), findsNothing);
    expect(find.byKey(const ValueKey('success-badge-pulse')), findsNothing);
  });
}

Widget _successApp() {
  return MaterialApp(
    theme: AppTheme.light(),
    home: const OrderSuccessScreen(order: _order),
  );
}

const _order = Order(
  uid: 'user-1',
  items: [
    OrderItem(
      name: 'Apple',
      qty: 1,
      unit: 'kg',
      unitPrice: 200,
      lineTotal: 200,
    ),
  ],
  subtotal: 200,
  deliveryFee: 50,
  total: 250,
  paymentMethod: 'cod',
  deliveryAddress: 'House 1, Street 2',
  billingAddress: 'Office 3, Street 4',
  distanceKm: 4.5,
  trackingId: 'TRK123456789012',
  customerName: 'Test Customer',
  customerPhone: '03001234567',
);
