import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';

import 'package:onlinegrocerystore/models/user_profile.dart';
import 'package:onlinegrocerystore/providers/auth_provider.dart';
import 'package:onlinegrocerystore/screens/login.dart';
import 'package:onlinegrocerystore/services/auth_service.dart';
import 'package:onlinegrocerystore/theme/app_theme.dart';
import 'package:onlinegrocerystore/widgets/fade_slide_in.dart';

class _FakeAuthService extends AuthService {
  final _controller = StreamController<AuthUser?>.broadcast(sync: true);
  AuthUser? _currentUser;
  bool keepSignedIn = true;

  @override
  Stream<AuthUser?> get authStateChanges => _controller.stream;

  @override
  AuthUser? get currentUser => _currentUser;

  @override
  Future<AuthUser> signIn({
    required String email,
    required String password,
  }) async {
    throw const AuthFailure(
      'invalid-credential',
      'Incorrect email or password.',
    );
  }

  @override
  Future<AuthUser> signUp({
    required String name,
    required String email,
    required String username,
    required String password,
  }) async {
    final user = AuthUser(uid: 'test-user', email: email);
    _currentUser = user;
    _controller.add(user);
    return user;
  }

  @override
  Future<void> signOut() async {
    _currentUser = null;
    _controller.add(null);
  }

  @override
  Future<void> sendPasswordResetEmail(String email) async {}

  @override
  Future<void> changePassword({
    required String currentPassword,
    required String newPassword,
  }) async {}

  @override
  Future<UserProfile?> fetchProfile(String uid) async => null;

  @override
  Future<void> setKeepSignedIn(bool keep) async {
    keepSignedIn = keep;
  }

  void dispose() {
    _controller.close();
  }
}

void main() {
  late _FakeAuthService fakeAuth;
  late AuthProvider auth;

  setUp(() {
    fakeAuth = _FakeAuthService();
    auth = AuthProvider(fakeAuth);
  });

  tearDown(() {
    auth.dispose();
    fakeAuth.dispose();
  });

  Future<void> pumpLogin(WidgetTester tester) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 3.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light(),
        home: ChangeNotifierProvider<AuthProvider>.value(
          value: auth,
          child: const LoginScreen(),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('renders login fields without role selector pills', (
    tester,
  ) async {
    await pumpLogin(tester);

    expect(find.text('Welcome Back'), findsOneWidget);
    expect(find.text('User'), findsNothing);
    expect(find.text('Rider'), findsNothing);
    expect(find.text('Admin'), findsNothing);
    expect(find.text('Keep me signed in'), findsNothing);
    expect(
      find.text('Signed in on this device until you log out'),
      findsNothing,
    );
    expect(find.text('Forgot Password?'), findsOneWidget);
    expect(find.text('Sign Up'), findsOneWidget);
    expect(
      find.text('Want to deliver with us? Apply as a rider'),
      findsOneWidget,
    );
    final logo = tester.widget<Image>(find.byType(Image));
    expect((logo.image as AssetImage).assetName, 'assets/branding/logo.png');
    expect(find.byIcon(Icons.shopping_basket_rounded), findsNothing);
  });

  testWidgets('validates empty fields and shows inline failure feedback', (
    tester,
  ) async {
    await pumpLogin(tester);

    await tester.tap(find.text('Log In'));
    await tester.pumpAndSettle();
    expect(find.text('Email is required.'), findsOneWidget);
    expect(find.text('Password is required.'), findsOneWidget);

    await tester.enterText(
      find.byType(TextFormField).at(0),
      'student@example.com',
    );
    await tester.enterText(find.byType(TextFormField).at(1), 'wrong-password');
    await tester.tap(find.text('Log In'));
    await tester.pumpAndSettle();

    expect(find.text('Incorrect email or password.'), findsOneWidget);
    expect(find.text('2 attempts left.'), findsOneWidget);
    expect(find.byType(SnackBar), findsNothing);
  });

  testWidgets('native login omits persistence note and web checkbox', (
    tester,
  ) async {
    await pumpLogin(tester);

    expect(find.text('Keep me signed in'), findsNothing);
    expect(find.byType(Checkbox), findsNothing);
    expect(
      find.text('Signed in on this device until you log out'),
      findsNothing,
    );
    expect(
      find.text('You will be signed out when you close this browser tab.'),
      findsNothing,
    );
  });

  testWidgets('login renders statically without entrance or checkbox motion', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 3.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light(),
        home: ChangeNotifierProvider<AuthProvider>.value(
          value: auth,
          child: const LoginScreen(),
        ),
      ),
    );

    // Everything is present on the very first frame with no active ticker or
    // FadeSlideIn transitions.
    expect(find.text('Welcome Back'), findsOneWidget);
    expect(find.text('Log In'), findsOneWidget);
    expect(find.byType(FadeSlideIn), findsNothing);
    expect(find.byKey(const ValueKey('login-hero-entrance')), findsNothing);
    expect(find.byKey(const ValueKey('login-panel-entrance')), findsNothing);
    expect(find.byKey(const ValueKey('login-details-entrance')), findsNothing);
    expect(tester.binding.transientCallbackCount, isZero);

    await tester.pumpAndSettle();
    expect(find.text('Welcome Back'), findsOneWidget);
  });
}
