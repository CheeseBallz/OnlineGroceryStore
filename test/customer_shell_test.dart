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
import 'package:onlinegrocerystore/screens/customer/profile_tab.dart';
import 'package:onlinegrocerystore/services/auth_service.dart';
import 'package:onlinegrocerystore/services/catalog_service.dart';
import 'package:onlinegrocerystore/services/complaint_service.dart';
import 'package:onlinegrocerystore/services/order_service.dart';
import 'package:onlinegrocerystore/services/pricing_service.dart';
import 'package:onlinegrocerystore/theme/app_theme.dart';
import 'package:onlinegrocerystore/widgets/gradient_button.dart';
import 'package:onlinegrocerystore/widgets/motion.dart';
import 'package:provider/provider.dart';

import 'fixtures/products.dart';

void main() {
  testWidgets(
    'Home pins a compact delivery bar after the header scrolls away',
    (tester) async {
      await _pumpShell(tester, physicalSize: const Size(1440, 1600));
      await tester.pumpAndSettle();

      expect(find.byKey(const ValueKey('home-sticky-header')), findsNothing);
      final intro = revealWidget(tester, 'home-motion-header').animation;
      final scroll = find.byKey(const ValueKey('home-scroll'));

      await tester.drag(scroll, const Offset(0, -300));
      await tester.pump();
      expect(find.byKey(const ValueKey('home-sticky-header')), findsOneWidget);
      final switcher = tester.widget<AnimatedSwitcher>(
        find.ancestor(
          of: find.byKey(const ValueKey('home-sticky-header')),
          matching: find.byType(AnimatedSwitcher),
        ),
      );
      expect(switcher.duration, const Duration(milliseconds: 300));
      final slide = tester.widget<SlideTransition>(
        find
            .ancestor(
              of: find.byKey(const ValueKey('home-sticky-header')),
              matching: find.byType(SlideTransition),
            )
            .first,
      );
      expect(slide.position.value.dy, lessThan(0));
      await tester.pumpAndSettle();

      expect(find.byKey(const ValueKey('home-sticky-header')), findsOneWidget);
      final stickyRect = tester.getRect(
        find.byKey(const ValueKey('home-sticky-header')),
      );
      expect(stickyRect.top, 0);
      expect(stickyRect.bottom, lessThan(100));
      expect(intro.value, 1);

      await tester.drag(scroll, const Offset(0, 400));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('home-sticky-header')), findsNothing);
    },
  );

  testWidgets('horizontal swipes and nav taps stay in sync', (tester) async {
    await _pumpShell(tester);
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

  testWidgets(
    'overscrolling the first and last tabs bounces and springs back',
    (tester) async {
      await _pumpShell(tester);
      await tester.pumpAndSettle();

      final pageScrollable = find.descendant(
        of: find.byType(PageView),
        matching: find.byWidgetPredicate(
          (widget) =>
              widget is Scrollable &&
              widget.axisDirection == AxisDirection.right,
        ),
      );
      expect(pageScrollable, findsOneWidget);
      final position = tester.state<ScrollableState>(pageScrollable).position;
      final pageView = find.byType(PageView);

      // Overscroll before Home: drag right past the first page edge.
      var gesture = await tester.startGesture(tester.getCenter(pageView));
      await gesture.moveBy(const Offset(170, 0));
      await tester.pump();
      expect(position.pixels, lessThan(position.minScrollExtent));
      expect(find.byIcon(Icons.home_rounded), findsOneWidget);
      expect(find.byIcon(Icons.home_outlined), findsNothing);
      await gesture.up();
      await tester.pumpAndSettle();
      expect(position.pixels, closeTo(position.minScrollExtent, 0.01));
      expect(find.byIcon(Icons.home_rounded), findsOneWidget);

      await tester.tap(find.text('Profile'));
      await tester.pumpAndSettle();
      expect(find.text('Your account and contact details'), findsOneWidget);
      expect(position.pixels, closeTo(position.maxScrollExtent, 0.01));

      // Overscroll past Profile: drag left past the last page edge.
      gesture = await tester.startGesture(tester.getCenter(pageView));
      await gesture.moveBy(const Offset(-30, 0));
      await tester.pump();
      await gesture.moveBy(const Offset(-140, 0));
      await tester.pump();
      expect(position.pixels, greaterThan(position.maxScrollExtent));
      expect(find.byIcon(Icons.person_outline_rounded), findsNothing);
      await gesture.up();
      await tester.pumpAndSettle();
      expect(position.pixels, closeTo(position.maxScrollExtent, 0.01));
      expect(find.text('Your account and contact details'), findsOneWidget);
    },
  );

  testWidgets('Home slides contents in once on first open', (tester) async {
    final fixture = await _pumpShell(tester);

    expect(find.byKey(const ValueKey('home-reveal-mask')), findsNothing);
    expect(find.byType(ShaderMask), findsNothing);

    final header = revealWidget(tester, 'home-motion-header');
    final promo = revealWidget(tester, 'home-motion-promo');
    final freshHeader = revealWidget(tester, 'home-motion-fresh-header');
    final productsState = revealWidget(tester, 'home-motion-products-state');

    expect(header.animation.value, lessThan(1));
    expect(promo.animation, same(header.animation));
    expect(freshHeader.animation, same(header.animation));
    expect(productsState.animation, same(header.animation));
    expect(header.offset.dy, greaterThan(0));
    expect(promo.offset.dy, greaterThan(0));
    expect(freshHeader.offset.dy, greaterThan(0));
    expect(productsState.offset.dy, greaterThan(0));
    expect(
      find.descendant(
        of: find.byKey(const ValueKey('home-motion-header')),
        matching: find.byType(Opacity),
      ),
      findsOneWidget,
    );

    await tester.pump(const Duration(milliseconds: 180));
    final progress = revealWidget(tester, 'home-motion-header').animation.value;
    expect(progress, greaterThan(0));
    expect(progress, lessThan(1));
    expect(
      find.descendant(
        of: find.byKey(const ValueKey('home-motion-header')),
        matching: find.byType(Opacity),
      ),
      findsOneWidget,
    );

    await tester.pumpAndSettle();
    expect(revealWidget(tester, 'home-motion-header').animation.value, 1);
    expect(
      find.descendant(
        of: find.byKey(const ValueKey('home-motion-header')),
        matching: find.byType(Opacity),
      ),
      findsNothing,
    );

    // Catalog refreshes while Home is active must not replay the entrance.
    fixture.catalog.refresh();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    expect(revealWidget(tester, 'home-motion-header').animation.value, 1);

    await tester.tap(find.text('Orders'));
    await tester.pumpAndSettle();
    expect(find.text('My orders'), findsOneWidget);

    // Previewing Home during a swipe must not restart the one-time entrance.
    final pageView = find.byType(PageView);
    final gesture = await tester.startGesture(tester.getCenter(pageView));
    await gesture.moveBy(const Offset(120, 0));
    await tester.pump();
    final previewHeader = tester.widget<MotionReveal>(
      find.byKey(const ValueKey('home-motion-header'), skipOffstage: false),
    );
    expect(previewHeader.animation.value, 1);
    expect(
      find.descendant(
        of: find.byKey(
          const ValueKey('home-motion-header'),
          skipOffstage: false,
        ),
        matching: find.byType(Opacity, skipOffstage: false),
      ),
      findsNothing,
    );
    await gesture.moveBy(const Offset(-120, 0));
    await tester.pump();
    await gesture.up();
    await tester.pumpAndSettle();
    expect(find.text('My orders'), findsOneWidget);

    // Returning Home must not replay the entrance either.
    await tester.tap(find.text('Home'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 140));
    expect(revealWidget(tester, 'home-motion-header').animation.value, 1);
    expect(
      find.descendant(
        of: find.byKey(const ValueKey('home-motion-header')),
        matching: find.byType(Opacity),
      ),
      findsNothing,
    );
    await tester.pumpAndSettle();
    expect(find.text('Deliver to'), findsOneWidget);
  });

  testWidgets(
    'Profile containers arrive before contents and replay on every visit',
    (tester) async {
      await _pumpShell(tester);
      await tester.pumpAndSettle();

      MotionReveal reveal(String key) {
        return tester.widget<MotionReveal>(find.byKey(ValueKey(key)));
      }

      await tester.tap(find.text('Profile'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 280));

      expect(
        find.byKey(const ValueKey('profile-motion-identity')),
        findsOneWidget,
      );
      final identityContainer = reveal('profile-motion-identity');
      final identityContent = reveal('profile-motion-identity-content');
      final contactCard = reveal('profile-motion-contact-card');
      final contactPhone = reveal('profile-motion-contact-phone');
      final accountCard = reveal('profile-motion-account-card');
      final accountPassword = reveal('profile-motion-account-password');

      expect(identityContainer.animation.value, lessThan(1));
      expect(identityContainer.animation, same(identityContent.animation));
      await tester.pump(const Duration(milliseconds: 140));
      expect(reveal('profile-motion-identity').animation.value, greaterThan(0));
      expect(reveal('profile-motion-identity').animation.value, lessThan(1));
      expect(
        identityContent.start,
        greaterThanOrEqualTo(identityContainer.end),
      );
      expect(identityContent.end, greaterThan(identityContainer.end));
      expect(identityContent.curve, Curves.easeOutBack);
      expect(contactPhone.start, greaterThanOrEqualTo(contactCard.end));
      expect(contactPhone.end, greaterThan(contactCard.end));
      expect(contactPhone.curve, Curves.easeOutBack);
      expect(accountPassword.start, greaterThanOrEqualTo(accountCard.end));
      expect(accountPassword.end, greaterThan(accountCard.end));

      await tester.pumpAndSettle();
      expect(reveal('profile-motion-identity').animation.value, 1);
      expect(find.text('Test Customer'), findsOneWidget);

      // Data refresh while Profile is active must not replay the stagger.
      tester.widget<ProfileTab>(find.byType(ProfileTab)).onProfileUpdated();
      await tester.pump();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));
      expect(reveal('profile-motion-identity').animation.value, 1);

      // Leaving and revisiting Profile replays the follow-through.
      await tester.tap(find.text('Orders'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Profile'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 280));
      expect(reveal('profile-motion-identity').animation.value, lessThan(1));
      await tester.pumpAndSettle();
      expect(reveal('profile-motion-identity').animation.value, 1);
    },
  );

  testWidgets(
    'Shop pins its header, hides the nav pill and keeps the cart bar above safe area',
    (tester) async {
      final fixture = await _pumpShell(tester);
      await tester.pumpAndSettle();
      fixture.cart.addItem(testApple, 1);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Search fruits, milk, bread...'));
      await tester.pumpAndSettle();

      expect(find.byKey(const ValueKey('customer-nav-pill')), findsNothing);
      expect(find.byKey(const ValueKey('shop-header')), findsOneWidget);
      final screenHeight =
          tester.view.physicalSize.height / tester.view.devicePixelRatio;
      final bottomInset = MediaQuery.viewPaddingOf(
        tester.element(find.byKey(const ValueKey('shop-header'))),
      ).bottom;
      var cartBarRect = tester.getRect(find.byKey(const ValueKey('cart-bar')));
      expect(
        cartBarRect.bottom,
        closeTo(screenHeight - bottomInset - 12, 0.01),
      );

      await tester.drag(
        find.byKey(const ValueKey('shop-scroll')),
        const Offset(0, -420),
      );
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('shop-header')), findsOneWidget);
      expect(tester.getRect(find.byKey(const ValueKey('shop-header'))).top, 0);
      expect(find.byKey(const ValueKey('customer-nav-pill')), findsNothing);
      cartBarRect = tester.getRect(find.byKey(const ValueKey('cart-bar')));
      expect(
        cartBarRect.bottom,
        closeTo(screenHeight - bottomInset - 12, 0.01),
      );

      await tester.tap(find.byTooltip('Back to home'));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('customer-nav-pill')), findsOneWidget);

      await tester.tap(find.text('Cart'));
      await tester.pumpAndSettle();
      final totalsRect = tester.getRect(
        find.byKey(const ValueKey('cart-totals-bar')),
      );
      final updatedNavRect = tester.getRect(
        find.byKey(const ValueKey('customer-nav-pill')),
      );
      expect(updatedNavRect.top - totalsRect.bottom, closeTo(4, 0.01));
      final checkoutButton = tester.getRect(
        find.ancestor(
          of: find.text('Proceed to checkout'),
          matching: find.byType(GradientButton),
        ),
      );
      expect(updatedNavRect.top - checkoutButton.bottom, closeTo(18, 0.5));
    },
  );

  testWidgets('reduced motion jumps Home and Profile motion to final state', (
    tester,
  ) async {
    await _pumpShell(tester, disableAnimations: true);

    expect(find.byKey(const ValueKey('home-reveal-mask')), findsNothing);
    expect(find.byType(ShaderMask), findsNothing);
    expect(revealWidget(tester, 'home-motion-header').animation.value, 1);
    expect(
      find.descendant(
        of: find.byKey(const ValueKey('home-motion-header')),
        matching: find.byType(Opacity),
      ),
      findsNothing,
    );
    expect(find.text('Deliver to'), findsOneWidget);

    await tester.tap(find.text('Profile'));
    await tester.pumpAndSettle();

    final identity = revealWidget(tester, 'profile-motion-identity');
    expect(identity.animation.value, 1);
    expect(
      find.descendant(
        of: find.byKey(const ValueKey('profile-motion-identity')),
        matching: find.byType(Opacity),
      ),
      findsNothing,
    );
    expect(find.text('Test Customer'), findsOneWidget);
  });
}

MotionReveal revealWidget(WidgetTester tester, String key) {
  return tester.widget<MotionReveal>(find.byKey(ValueKey(key)));
}

Future<_ShellFixture> _pumpShell(
  WidgetTester tester, {
  bool disableAnimations = false,
  Size physicalSize = const Size(1440, 3200),
}) async {
  if (disableAnimations) {
    tester.platformDispatcher.accessibilityFeaturesTestValue =
        const FakeAccessibilityFeatures(disableAnimations: true);
    addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);
  }
  tester.view.physicalSize = physicalSize;
  tester.view.devicePixelRatio = 3.0;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);

  final fixture = _ShellFixture();
  addTearDown(fixture.dispose);

  await tester.pumpWidget(
    MultiProvider(
      providers: [
        ChangeNotifierProvider<AuthProvider>.value(value: fixture.auth),
        ChangeNotifierProvider<CartProvider>.value(value: fixture.cart),
        ChangeNotifierProvider<CatalogProvider>.value(value: fixture.catalog),
        Provider<OrderService>.value(value: fixture.orderService),
        Provider<ComplaintService>.value(value: fixture.complaintService),
      ],
      child: MaterialApp(theme: AppTheme.light(), home: const CustomerShell()),
    ),
  );
  return fixture;
}

class _ShellFixture {
  _ShellFixture()
    : authService = _FakeAuthService(),
      cart = CartProvider(PricingService()),
      catalog = CatalogProvider(_FakeCatalogService()),
      orderService = _FakeOrderService(),
      complaintService = _FakeComplaintService() {
    auth = AuthProvider(authService);
    authService.emit(const AuthUser(uid: 'user-1', email: 'test@example.com'));
    cart.setCurrentUser('user-1');
    catalog.setCurrentUser('user-1');
  }

  final _FakeAuthService authService;
  final CartProvider cart;
  final CatalogProvider catalog;
  final _FakeOrderService orderService;
  final _FakeComplaintService complaintService;
  late final AuthProvider auth;

  void dispose() {
    auth.dispose();
    authService.dispose();
    cart.dispose();
    catalog.dispose();
  }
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
