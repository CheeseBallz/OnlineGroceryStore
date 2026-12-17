import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:onlinegrocerystore/app_routes.dart';
import 'package:onlinegrocerystore/data/catalog.dart';
import 'package:onlinegrocerystore/models/order.dart';
import 'package:onlinegrocerystore/models/user_profile.dart';
import 'package:onlinegrocerystore/providers/auth_provider.dart';
import 'package:onlinegrocerystore/providers/cart_provider.dart';
import 'package:onlinegrocerystore/providers/checkout_provider.dart';
import 'package:onlinegrocerystore/screens/checkout.dart';
import 'package:onlinegrocerystore/services/auth_service.dart';
import 'package:onlinegrocerystore/services/order_service.dart';
import 'package:onlinegrocerystore/services/pricing_service.dart';
import 'package:provider/provider.dart';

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
    final apple = catalog.firstWhere((product) => product.name == 'apple');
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
    await tester.enterText(
      find.byKey(const ValueKey('checkout-delivery')),
      'House 1, Street 2',
    );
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
    await tester.tap(find.text('Cash on Delivery'));
    await tester.pump();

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
    expect(orderService.lastOrder!.subtotal, 200.0);
    expect(orderService.lastOrder!.deliveryFee, 100.0);
    expect(orderService.lastOrder!.total, 300.0);
    expect(orderService.lastOrder!.deliveryAddress, 'House 1, Street 2');
    expect(orderService.lastOrder!.billingAddress, 'Office 3, Street 4');
    expect(orderService.lastOrder!.distanceKm, 4.5);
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
    );
  }

  @override
  Future<void> updatePhone({
    required String uid,
    required String phone,
  }) async {
    this.phone = phone;
  }

  void dispose() {
    _controller.close();
  }
}
