import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:latlong2/latlong.dart';
import 'package:onlinegrocerystore/app_routes.dart';
import 'package:onlinegrocerystore/models/order.dart';
import 'package:onlinegrocerystore/models/user_profile.dart';
import 'package:onlinegrocerystore/providers/auth_provider.dart';
import 'package:onlinegrocerystore/providers/cart_provider.dart';
import 'package:onlinegrocerystore/providers/checkout_provider.dart';
import 'package:onlinegrocerystore/screens/checkout.dart';
import 'package:onlinegrocerystore/services/auth_service.dart';
import 'package:onlinegrocerystore/services/order_service.dart';
import 'package:onlinegrocerystore/services/pricing_service.dart';
import 'package:onlinegrocerystore/services/route_service.dart';
import 'package:provider/provider.dart';

import 'fixtures/products.dart';

void main() {
  testWidgets('three-step checkout saves a pending order and clears the cart', (
    tester,
  ) async {
    final pricing = PricingService();
    final cart = CartProvider(pricing);
    final orderService = _FakeOrderService();
    final authService = _FakeAuthService();
    final auth = AuthProvider(authService);
    authService.emit(const AuthUser(uid: 'user-1', email: 'test@example.com'));
    final checkout = CheckoutProvider(
      orderService: orderService,
      pricingService: pricing,
    );

    cart.setCurrentUser('user-1');
    checkout.setCurrentUser('user-1');
    final apple = testApple;
    cart.addItem(apple, 1);

    addTearDown(() {
      checkout.dispose();
      cart.dispose();
      auth.dispose();
      authService.dispose();
    });

    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider<AuthProvider>.value(value: auth),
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

    // Simulate a successful map pin + ORS route result.
    checkout.setDeliveryLocation(
      lat: 33.71,
      lng: 73.02,
      address: 'House 1, Street 2',
      distanceKm: 4.5,
    );
    await tester.pump();

    final scrollable = find.byType(Scrollable).first;
    await tester.enterText(
      find.byKey(const ValueKey('checkout-name')),
      'Test Customer',
    );
    await tester.enterText(
      find.byKey(const ValueKey('checkout-phone')),
      '03001234567',
    );
    await tester.scrollUntilVisible(
      find.byKey(const ValueKey('checkout-delivery')),
      150,
      scrollable: scrollable,
    );
    final deliveryField = tester.widget<EditableText>(
      find.descendant(
        of: find.byKey(const ValueKey('checkout-delivery')),
        matching: find.byType(EditableText),
      ),
    );
    expect(deliveryField.readOnly, isTrue);
    expect(deliveryField.controller.text, 'House 1, Street 2');
    await tester.scrollUntilVisible(
      find.byKey(const ValueKey('checkout-billing')),
      150,
      scrollable: scrollable,
    );
    await tester.enterText(
      find.byKey(const ValueKey('checkout-billing')),
      'Office 3, Street 4',
    );

    await tester.scrollUntilVisible(
      find.text('Review bill'),
      150,
      scrollable: scrollable,
    );
    await tester.tap(find.text('Review bill'));
    await tester.pumpAndSettle();

    expect(find.text('Bill summary'), findsOneWidget);
    expect(find.text('Rs. 300.00'), findsOneWidget);

    await tester.ensureVisible(find.text('Continue to payment'));
    await tester.tap(find.text('Continue to payment'));
    await tester.pumpAndSettle();

    expect(find.text('Payment'), findsOneWidget);
    final codTile = find.byKey(const ValueKey('checkout-payment-cod'));
    final cardTile = find.byKey(const ValueKey('checkout-payment-card'));
    expect(
      find.descendant(of: codTile, matching: find.byIcon(Icons.check_rounded)),
      findsOneWidget,
    );
    expect(
      find.descendant(of: cardTile, matching: find.byIcon(Icons.check_rounded)),
      findsNothing,
    );
    expect(checkout.paymentMethod, 'cod');
    expect(find.text('Card number'), findsNothing);
    expect(find.text('PIN'), findsNothing);
    expect(find.text('CVV'), findsNothing);
    expect(find.textContaining('simulated'), findsNothing);
    final cardUnsupportedBox = find.byKey(
      const ValueKey('checkout-card-unsupported'),
    );
    expect(cardUnsupportedBox, findsNothing);
    expect(find.text('Card payment is not supported yet.'), findsNothing);

    await tester.tap(cardTile);
    await tester.pumpAndSettle();
    expect(cardUnsupportedBox, findsOneWidget);
    expect(find.text('Card payment is not supported yet.'), findsOneWidget);
    expect(find.byType(SnackBar), findsNothing);
    expect(checkout.paymentMethod, 'cod');
    expect(
      find.descendant(of: codTile, matching: find.byIcon(Icons.check_rounded)),
      findsOneWidget,
    );

    // The inline box stays visible until the customer leaves the payment step.
    await tester.tap(codTile);
    await tester.pump();
    expect(cardUnsupportedBox, findsOneWidget);

    await tester.ensureVisible(find.text('Back to bill'));
    await tester.tap(find.text('Back to bill'));
    await tester.pumpAndSettle();
    expect(find.text('Bill summary'), findsOneWidget);
    expect(cardUnsupportedBox, findsNothing);

    await tester.ensureVisible(find.text('Continue to payment'));
    await tester.tap(find.text('Continue to payment'));
    await tester.pumpAndSettle();
    expect(find.text('Payment'), findsOneWidget);
    expect(cardUnsupportedBox, findsNothing);

    await tester.ensureVisible(find.text('Place order'));
    await tester.tap(find.text('Place order'));
    await tester.pumpAndSettle();

    expect(find.text('Order placed successfully'), findsOneWidget);
    expect(find.textContaining('Tracking ID: TRK'), findsOneWidget);
    expect(find.textContaining('Status: Pending'), findsOneWidget);
    expect(cart.isEmpty, isTrue);
    expect(orderService.lastOrder, isNotNull);
    expect(orderService.lastOrder!.status, OrderStatuses.pending);
    expect(orderService.lastOrder!.paymentMethod, 'cod');
    expect(orderService.lastOrder!.paymentStatus, PaymentStatuses.pending);
    expect(orderService.lastOrder!.subtotal, 200.0);
    expect(orderService.lastOrder!.deliveryFee, 100.0);
    expect(orderService.lastOrder!.total, 300.0);
    expect(orderService.lastOrder!.deliveryAddress, 'House 1, Street 2');
    expect(orderService.lastOrder!.billingAddress, 'Office 3, Street 4');
    expect(orderService.lastOrder!.distanceKm, 4.5);
    expect(authService.address, 'House 1, Street 2');

    await tester.scrollUntilVisible(
      find.text('Payment status'),
      200,
      scrollable: find.byType(Scrollable).last,
    );
    expect(find.text('Payment method'), findsOneWidget);
    expect(find.text('Payment status'), findsOneWidget);
    expect(find.text('Payment due on delivery'), findsOneWidget);
  });

  testWidgets(
    'review bill scrolls to the billing toggle and blinks it when billing is missing',
    (tester) async {
      tester.view.physicalSize = const Size(1080, 2400);
      tester.view.devicePixelRatio = 3.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final pricing = PricingService();
      final cart = CartProvider(pricing);
      final orderService = _FakeOrderService();
      final authService = _FakeAuthService();
      final auth = AuthProvider(authService);
      authService.emit(
        const AuthUser(uid: 'user-1', email: 'test@example.com'),
      );
      final checkout = CheckoutProvider(
        orderService: orderService,
        pricingService: pricing,
      );
      cart.setCurrentUser('user-1');
      checkout.setCurrentUser('user-1');
      cart.addItem(testApple, 1);

      addTearDown(() {
        checkout.dispose();
        cart.dispose();
        auth.dispose();
        authService.dispose();
      });

      await tester.pumpWidget(
        MultiProvider(
          providers: [
            ChangeNotifierProvider<AuthProvider>.value(value: auth),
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

      checkout.setDeliveryLocation(
        lat: 33.71,
        lng: 73.02,
        address: 'House 1, Street 2',
        distanceKm: 4.5,
      );
      await tester.pump();
      await tester.enterText(
        find.byKey(const ValueKey('checkout-name')),
        'Test Customer',
      );
      await tester.enterText(
        find.byKey(const ValueKey('checkout-phone')),
        '03001234567',
      );
      final scrollable = find.byType(Scrollable).first;
      await tester.scrollUntilVisible(
        find.byKey(const ValueKey('checkout-delivery')),
        150,
        scrollable: scrollable,
      );
      final deliveryField = tester.widget<EditableText>(
        find.descendant(
          of: find.byKey(const ValueKey('checkout-delivery')),
          matching: find.byType(EditableText),
        ),
      );
      expect(deliveryField.readOnly, isTrue);
      expect(deliveryField.controller.text, 'House 1, Street 2');

      // Start from the top so the billing toggle is off-screen and the page
      // has to be dragged down to it.
      tester.state<ScrollableState>(scrollable).position.jumpTo(0);
      await tester.pump();

      await tester.tap(find.text('Review bill'));
      await tester.pump();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));

      expect(find.text('Bill summary'), findsNothing);
      expect(find.text('Address is required.'), findsOneWidget);
      expect(
        tester.state<ScrollableState>(scrollable).position.pixels,
        greaterThan(0),
      );
      final toggleRect = tester.getRect(
        find.byKey(const ValueKey('checkout-billing-toggle')),
      );
      expect(toggleRect.top, lessThan(800));
      expect(toggleRect.bottom, greaterThan(0));

      final blinkFinder = find.byKey(
        const ValueKey('checkout-billing-highlight'),
      );
      final blink = tester.widget<AnimatedBuilder>(blinkFinder);
      final controller = blink.animation as AnimationController;
      expect(controller.isAnimating, isTrue);
      expect(controller.duration, const Duration(milliseconds: 900));
      expect(
        find.descendant(
          of: blinkFinder,
          matching: find.byKey(const ValueKey('checkout-billing-toggle')),
        ),
        findsOneWidget,
      );
      final labelFinder = find.byKey(const ValueKey('checkout-billing-label'));
      expect(
        find.descendant(of: blinkFinder, matching: labelFinder),
        findsNothing,
      );
      final labelRect = tester.getRect(labelFinder);
      final highlightRect = tester.getRect(blinkFinder);
      expect(highlightRect.right, lessThanOrEqualTo(labelRect.left));

      await tester.pump(const Duration(milliseconds: 225));
      expect(tester.getRect(labelFinder), labelRect);

      await tester.pumpAndSettle();
    },
  );

  testWidgets('delivery step lists saved address and applies it', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 3.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final pricing = PricingService();
    final cart = CartProvider(pricing);
    final orderService = _FakeOrderService();
    final authService = _FakeAuthService()
      ..savedAddress = 'House 9, Saved Street, Lahore';
    final auth = AuthProvider(authService);
    authService.emit(const AuthUser(uid: 'user-1', email: 'test@example.com'));
    final checkout = CheckoutProvider(
      orderService: orderService,
      pricingService: pricing,
    );
    cart.setCurrentUser('user-1');
    checkout.setCurrentUser('user-1');
    cart.addItem(testApple, 1);

    addTearDown(() {
      checkout.dispose();
      cart.dispose();
      auth.dispose();
      authService.dispose();
    });

    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider<AuthProvider>.value(value: auth),
          ChangeNotifierProvider<CartProvider>.value(value: cart),
          ChangeNotifierProvider<CheckoutProvider>.value(value: checkout),
          Provider<RouteService>.value(value: _FakeRouteService()),
        ],
        child: MaterialApp(
          home: const CheckoutScreen(),
          onGenerateRoute: AppRoutes.onGenerateRoute,
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Previously saved address'), findsOneWidget);
    expect(find.text('House 9, Saved Street, Lahore'), findsOneWidget);

    final scrollable = find.byType(Scrollable).first;
    await tester.scrollUntilVisible(
      find.byKey(const ValueKey('checkout-saved-address-use')),
      150,
      scrollable: scrollable,
    );
    await tester.tap(find.byKey(const ValueKey('checkout-saved-address-use')));
    await tester.pumpAndSettle();

    expect(checkout.deliveryAddress, 'Resolved saved address');
    expect(checkout.deliveryLat, closeTo(33.72, 0.0001));
    expect(checkout.deliveryLng, closeTo(73.05, 0.0001));
    expect(checkout.distanceKm, 3.2);
    final deliveryField = tester.widget<EditableText>(
      find.descendant(
        of: find.byKey(const ValueKey('checkout-delivery')),
        matching: find.byType(EditableText),
      ),
    );
    expect(deliveryField.controller.text, 'Resolved saved address');
  });
}

class _FakeOrderService extends OrderService {
  Order? lastOrder;

  @override
  Future<void> placeOrder({
    required Order order,
    Duration timeout = const Duration(seconds: 15),
  }) async {
    lastOrder = order;
  }
}

class _FakeAuthService extends AuthService {
  final _controller = StreamController<AuthUser?>.broadcast(sync: true);
  AuthUser? _currentUser;
  String phone = '03001234567';
  String? address;
  String savedAddress = '';

  void emit(AuthUser? user) {
    _currentUser = user;
    _controller.add(user);
  }

  @override
  Stream<AuthUser?> get authStateChanges => _controller.stream;

  @override
  AuthUser? get currentUser => _currentUser;

  @override
  Future<AuthUser> signIn({
    required String email,
    required String password,
  }) async => _currentUser!;

  @override
  Future<AuthUser> signUp({
    required String name,
    required String email,
    required String username,
    required String password,
  }) async => _currentUser!;

  @override
  Future<void> signOut() async => emit(null);

  @override
  Future<void> sendPasswordResetEmail(String email) async {}

  @override
  Future<void> changePassword({
    required String currentPassword,
    required String newPassword,
  }) async {}

  @override
  Future<UserProfile?> fetchProfile(String uid) async {
    return UserProfile(
      name: 'Test Customer',
      email: 'test@example.com',
      phone: phone,
      address: savedAddress,
    );
  }

  @override
  Future<void> updatePhone({required String uid, required String phone}) async {
    this.phone = phone;
  }

  @override
  Future<void> updateAddress({
    required String uid,
    required String address,
  }) async {
    this.address = address;
  }

  void dispose() {
    _controller.close();
  }
}

class _FakeRouteService implements RouteService {
  @override
  Future<DeliveryLocation> resolveDestination(LatLng destination) async {
    return DeliveryLocation(
      point: destination,
      address: 'Resolved saved address',
      distanceKm: 3.2,
    );
  }

  @override
  Future<String> reverseGeocode(LatLng point) async => 'Resolved saved address';

  @override
  Future<List<PlaceSuggestion>> searchPlaces(String query) async => [
    PlaceSuggestion(label: 'Saved address match', point: LatLng(33.72, 73.05)),
  ];
}
