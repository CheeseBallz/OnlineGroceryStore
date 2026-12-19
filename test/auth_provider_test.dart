import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:onlinegrocerystore/models/user_profile.dart';
import 'package:onlinegrocerystore/providers/auth_provider.dart';
import 'package:onlinegrocerystore/services/auth_service.dart';

void main() {
  late FakeAuthService fakeAuth;
  late AuthProvider auth;

  setUp(() {
    fakeAuth = FakeAuthService();
    auth = AuthProvider(
      fakeAuth,
      cooldownDuration: const Duration(milliseconds: 300),
      tickDuration: const Duration(milliseconds: 20),
    );
  });

  tearDown(() {
    auth.dispose();
    fakeAuth.dispose();
  });

  test('counts failed attempts and shows attempts left', () async {
    final ok = await auth.login('student@example.com', 'wrong-password');

    expect(ok, isFalse);
    expect(fakeAuth.signInCalls, 1);
    expect(auth.failedAttempts, 1);
    expect(auth.attemptsLeft, 2);
    expect(auth.errorMessage, contains('Incorrect email or password'));
  });

  test('third failure starts a cooldown and blocks further attempts', () async {
    for (var attempt = 0; attempt < 3; attempt++) {
      await auth.login('student@example.com', 'wrong-password');
    }

    expect(auth.failedAttempts, 3);
    expect(auth.attemptsLeft, 0);
    expect(auth.isInCooldown, isTrue);
    expect(auth.cooldownSeconds, greaterThan(0));
    expect(fakeAuth.signInCalls, 3);

    final blocked = await auth.login('student@example.com', 'wrong-password');

    expect(blocked, isFalse);
    expect(fakeAuth.signInCalls, 3);
  });

  test('cooldown expires and restores all attempts', () async {
    for (var attempt = 0; attempt < 3; attempt++) {
      await auth.login('student@example.com', 'wrong-password');
    }

    expect(auth.isInCooldown, isTrue);

    await Future<void>.delayed(const Duration(milliseconds: 500));

    expect(auth.isInCooldown, isFalse);
    expect(auth.failedAttempts, 0);
    expect(auth.attemptsLeft, 3);
  });

  test(
    'successful login resets failures and authenticates via the stream',
    () async {
      await auth.login('student@example.com', 'wrong-password');
      await auth.login('student@example.com', 'wrong-password');
      expect(auth.failedAttempts, 2);

      fakeAuth.failSignIn = false;
      final ok = await auth.login('student@example.com', 'correct-password');

      expect(ok, isTrue);
      expect(auth.failedAttempts, 0);
      expect(auth.attemptsLeft, 3);
      expect(auth.status, AuthStatus.authenticated);
      expect(auth.user?.uid, FakeAuthService.testUid);
      expect(auth.errorMessage, isNull);
    },
  );

  test(
    'unknown email during password recovery still looks successful',
    () async {
      fakeAuth.failPasswordReset = true;

      final ok = await auth.sendPasswordResetEmail('nobody@example.com');

      expect(ok, isTrue);
      expect(auth.errorMessage, isNull);
    },
  );

  test('logout cleans up device notifications before signing out', () async {
    final events = <String>[];
    final provider = AuthProvider(
      fakeAuth,
      onBeforeLogout: () async {
        events.add(fakeAuth.signOutCalls == 0 ? 'cleanup-before' : 'cleanup');
      },
    );
    addTearDown(provider.dispose);

    expect(await provider.logout(), isTrue);
    expect(events, ['cleanup-before']);
    expect(fakeAuth.signOutCalls, 1);
  });

  test('logout still signs out when device cleanup fails', () async {
    final provider = AuthProvider(
      fakeAuth,
      onBeforeLogout: () async => throw StateError('network lost'),
    );
    addTearDown(provider.dispose);

    expect(await provider.logout(), isTrue);
    expect(fakeAuth.signOutCalls, 1);
    expect(provider.errorMessage, isNull);
  });

  test('profile updates validate and normalize phone and address', () async {
    fakeAuth.failSignIn = false;
    expect(await auth.login('student@example.com', 'correct-password'), isTrue);

    expect(await auth.updatePhone('0300-1234567'), isTrue);
    expect(fakeAuth.updatedPhone, '03001234567');
    expect(auth.errorMessage, isNull);

    expect(await auth.updatePhone('12345'), isFalse);
    expect(auth.errorMessage, contains('11 digits'));
    expect(fakeAuth.updatedPhone, '03001234567');

    expect(await auth.updateAddress('  House 12, Street 3  '), isTrue);
    expect(fakeAuth.updatedAddress, 'House 12, Street 3');
    expect(auth.errorMessage, isNull);

    expect(await auth.updateAddress('abc'), isFalse);
    expect(auth.errorMessage, contains('at least 5'));
    expect(fakeAuth.updatedAddress, 'House 12, Street 3');
  });
}

class FakeAuthService extends AuthService {
  static const String testUid = 'test-user';

  final _controller = StreamController<AuthUser?>.broadcast(sync: true);
  AuthUser? _currentUser;

  bool failSignIn = true;
  bool failPasswordReset = false;
  int signInCalls = 0;
  int signOutCalls = 0;
  String? updatedPhone;
  String? updatedAddress;

  @override
  Stream<AuthUser?> get authStateChanges => _controller.stream;

  @override
  AuthUser? get currentUser => _currentUser;

  void _setUser(AuthUser? user) {
    _currentUser = user;
    _controller.add(user);
  }

  @override
  Future<AuthUser> signIn({
    required String email,
    required String password,
  }) async {
    signInCalls++;
    if (failSignIn) {
      throw const AuthFailure(
        'invalid-credential',
        'Incorrect email or password.',
      );
    }

    final user = AuthUser(uid: testUid, email: email);
    _setUser(user);
    return user;
  }

  @override
  Future<AuthUser> signUp({
    required String name,
    required String email,
    required String username,
    required String password,
  }) async {
    final user = AuthUser(uid: testUid, email: email);
    _setUser(user);
    return user;
  }

  @override
  Future<void> signOut() async {
    signOutCalls++;
    _setUser(null);
  }

  @override
  Future<void> sendPasswordResetEmail(String email) async {
    if (failPasswordReset) {
      throw const AuthFailure('user-not-found', 'Unknown email.');
    }
  }

  @override
  Future<void> changePassword({
    required String currentPassword,
    required String newPassword,
  }) async {}

  @override
  Future<UserProfile?> fetchProfile(String uid) async => null;

  @override
  Future<void> updatePhone({required String uid, required String phone}) async {
    updatedPhone = phone;
  }

  @override
  Future<void> updateAddress({
    required String uid,
    required String address,
  }) async {
    updatedAddress = address;
  }

  void dispose() {
    _controller.close();
  }
}
