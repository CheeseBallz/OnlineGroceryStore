import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:onlinegrocerystore/models/order.dart';
import 'package:onlinegrocerystore/models/product.dart';
import 'package:onlinegrocerystore/models/user_profile.dart';
import 'package:onlinegrocerystore/providers/auth_provider.dart';
import 'package:onlinegrocerystore/providers/cart_provider.dart';
import 'package:onlinegrocerystore/providers/catalog_provider.dart';
import 'package:onlinegrocerystore/screens/customer/customer_shell.dart';
import 'package:onlinegrocerystore/services/auth_service.dart';
import 'package:onlinegrocerystore/services/catalog_service.dart';
import 'package:onlinegrocerystore/services/complaint_service.dart';
import 'package:onlinegrocerystore/services/order_service.dart';
import 'package:onlinegrocerystore/services/pricing_service.dart';
import 'package:onlinegrocerystore/theme/app_theme.dart';
import 'package:provider/provider.dart';

void main() {
  testWidgets('horizontal swipes and nav taps stay in sync', (tester) async {
    tester.view.physicalSize = const Size(1440, 3200);
    tester.view.devicePixelRatio = 3.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final authService = _FakeAuthService();
    final auth = AuthProvider(authService);
    authService.emit(const AuthUser(uid: 'user-1', email: 'test@example.com'));
    final cart = CartProvider(PricingService());
    cart.setCurrentUser('user-1');
    final catalog = CatalogProvider(_FakeCatalogService());
    catalog.setCurrentUser('user-1');
    final orderService = _FakeOrderService();
    final complaintService = _FakeComplaintService();

    addTearDown(() {
      auth.dispose();
      authService.dispose();
      cart.dispose();
      catalog.dispose();
    });

    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider<AuthProvider>.value(value: auth),
          ChangeNotifierProvider<CartProvider>.value(value: cart),
          ChangeNotifierProvider<CatalogProvider>.value(value: catalog),
          Provider<OrderService>.value(value: orderService),
          Provider<ComplaintService>.value(value: complaintService),
        ],
        child: MaterialApp(
          theme: AppTheme.light(),
          home: const CustomerShell(),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Deliver to'), findsOneWidget);

    await tester.drag(find.byType(PageView), const Offset(-400, 0));
    await tester.pumpAndSettle();
    expect(find.text('My orders'), findsOneWidget);

    await tester.tap(find.text('Cart'));
    await tester.pumpAndSettle();
    expect(find.text('My cart'), findsOneWidget);

    await tester.drag(find.byType(PageView), const Offset(400, 0));
    await tester.pumpAndSettle();
    expect(find.text('My orders'), findsOneWidget);

    await tester.tap(find.text('Home'));
    await tester.pumpAndSettle();
    expect(find.text('Deliver to'), findsOneWidget);
  });
}

class _FakeAuthService extends AuthService {
  final _controller = StreamController<AuthUser?>.broadcast(sync: true);
  AuthUser? _currentUser;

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
    return const UserProfile(
      name: 'Test Customer',
      email: 'test@example.com',
      phone: '03001234567',
    );
  }

  @override
  Future<void> updatePhone({
    required String uid,
    required String phone,
  }) async {}

  void dispose() {
    _controller.close();
  }
}

class _FakeCatalogService extends CatalogService {
  @override
  Stream<List<Product>> watchActiveProducts() => Stream.value(const []);

  @override
  Stream<List<Product>> watchAllProducts() => Stream.value(const []);

  @override
  Future<Product> addProduct(Product product) async => product;

  @override
  Future<void> updateProduct(Product product) async {}

  @override
  Future<void> setActive(String id, bool active) async {}

  @override
  Future<int> seedDefaults(List<Product> products) async => 0;
}

class _FakeOrderService extends OrderService {
  @override
  Future<void> placeOrder({
    required Order order,
    Duration timeout = const Duration(seconds: 15),
  }) async {}
}

class _FakeComplaintService extends ComplaintService {
  @override
  Future<void> submitComplaint({
    required String uid,
    required String text,
    Duration timeout = const Duration(seconds: 15),
  }) async {}
}
