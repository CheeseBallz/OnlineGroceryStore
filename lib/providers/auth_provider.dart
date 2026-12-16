// Public named parameters cannot be initializing formals because the matching
// fields are private; keeping the friendly parameter names is intentional.
// ignore_for_file: prefer_initializing_formals

import 'dart:async';

import 'package:flutter/foundation.dart';

import '../models/user_profile.dart';
import '../services/auth_service.dart';

enum AuthStatus { loading, authenticated, unauthenticated }

/// Authentication state, login-attempt throttling and friendly error messages.
///
/// Subscribes to [AuthService.authStateChanges] exactly once in the
/// constructor; it never listens inside `build`.
class AuthProvider extends ChangeNotifier {
  AuthProvider(
    this._authService, {
    Duration cooldownDuration = const Duration(seconds: 30),
    Duration tickDuration = const Duration(seconds: 1),
  }) : _cooldownDuration = cooldownDuration,
       _tickDuration = tickDuration {
    _subscription = _authService.authStateChanges.listen(
      _handleAuthState,
      onError: _handleAuthStreamError,
    );
  }

  static const int maxLoginAttempts = 3;

  final AuthService _authService;
  final Duration _cooldownDuration;
  final Duration _tickDuration;

  StreamSubscription<AuthUser?>? _subscription;
  Timer? _cooldownTimer;
  bool _disposed = false;

  AuthStatus _status = AuthStatus.loading;
  AuthUser? _user;
  bool _isBusy = false;
  String? _errorMessage;

  int _failedAttempts = 0;
  DateTime? _cooldownUntil;
  int _cooldownSeconds = 0;

  AuthStatus get status => _status;
  AuthUser? get user => _user;
  bool get isBusy => _isBusy;
  String? get errorMessage => _errorMessage;

  int get failedAttempts => _failedAttempts;
  int get attemptsLeft {
    final remaining = maxLoginAttempts - _failedAttempts;
    return remaining < 0 ? 0 : remaining;
  }

  bool get isInCooldown => _cooldownSeconds > 0;
  int get cooldownSeconds => _cooldownSeconds;

  void _handleAuthState(AuthUser? user) {
    _user = user;
    _status = user == null
        ? AuthStatus.unauthenticated
        : AuthStatus.authenticated;
    _notify();
  }

  void _handleAuthStreamError(Object error) {
    _status = AuthStatus.unauthenticated;
    _errorMessage = 'Your session could not be loaded. Please sign in again.';
    _notify();
  }

  Future<bool> login(String email, String password) async {
    if (_isBusy || isInCooldown) {
      return false;
    }

    _isBusy = true;
    _errorMessage = null;
    _notify();

    try {
      await _authService.signIn(email: email, password: password);
      _failedAttempts = 0;
      _stopCooldownTimer();
      _cooldownSeconds = 0;
      _cooldownUntil = null;
      _isBusy = false;
      _notify();
      return true;
    } on AuthFailure catch (failure) {
      _failedAttempts++;
      _errorMessage = failure.message;
      if (_failedAttempts >= maxLoginAttempts) {
        _startCooldown();
      }
      _isBusy = false;
      _notify();
      return false;
    } catch (_) {
      _failedAttempts++;
      _errorMessage = 'Could not sign in. Please try again.';
      if (_failedAttempts >= maxLoginAttempts) {
        _startCooldown();
      }
      _isBusy = false;
      _notify();
      return false;
    }
  }

  Future<bool> signUp({
    required String name,
    required String email,
    required String username,
    required String password,
  }) async {
    if (_isBusy) {
      return false;
    }

    _isBusy = true;
    _errorMessage = null;
    _notify();

    try {
      await _authService.signUp(
        name: name,
        email: email,
        username: username,
        password: password,
      );
      _failedAttempts = 0;
      _errorMessage = null;
      _stopCooldownTimer();
      _cooldownSeconds = 0;
      _cooldownUntil = null;
      return true;
    } on AuthFailure catch (failure) {
      _errorMessage = failure.message;
      return false;
    } catch (_) {
      _errorMessage = 'Could not create your account. Please try again.';
      return false;
    } finally {
      _isBusy = false;
      _notify();
    }
  }

  Future<bool> logout() async {
    if (_isBusy) {
      return false;
    }

    _isBusy = true;
    _errorMessage = null;
    _notify();

    try {
      await _authService.signOut();
      _failedAttempts = 0;
      _stopCooldownTimer();
      _cooldownSeconds = 0;
      _cooldownUntil = null;
      return true;
    } on AuthFailure catch (failure) {
      _errorMessage = failure.message;
      return false;
    } catch (_) {
      _errorMessage = 'Could not sign out. Please try again.';
      return false;
    } finally {
      _isBusy = false;
      _notify();
    }
  }

  Future<bool> sendPasswordResetEmail(String email) async {
    if (_isBusy) {
      return false;
    }

    _isBusy = true;
    _errorMessage = null;
    _notify();

    try {
      await _authService.sendPasswordResetEmail(email);
      return true;
    } on AuthFailure catch (failure) {
      // Enumeration protection: an unknown email can look like a failure.
      // Always treat it as a normal request so the UI can show the generic
      // "if an account exists..." message.
      if (failure.code == 'user-not-found') {
        return true;
      }
      _errorMessage = failure.message;
      return false;
    } catch (_) {
      _errorMessage = 'Could not send the reset email. Please try again.';
      return false;
    } finally {
      _isBusy = false;
      _notify();
    }
  }

  Future<bool> changePassword({
    required String currentPassword,
    required String newPassword,
  }) async {
    if (_isBusy) {
      return false;
    }

    _isBusy = true;
    _errorMessage = null;
    _notify();

    try {
      await _authService.changePassword(
        currentPassword: currentPassword,
        newPassword: newPassword,
      );
      return true;
    } on AuthFailure catch (failure) {
      _errorMessage = failure.message;
      return false;
    } catch (_) {
      _errorMessage = 'Could not change your password. Please try again.';
      return false;
    } finally {
      _isBusy = false;
      _notify();
    }
  }

  Future<UserProfile?> fetchProfile() {
    final currentUser = _user;
    if (currentUser == null) {
      return Future.value(null);
    }
    return _authService.fetchProfile(currentUser.uid);
  }

  void _startCooldown() {
    _stopCooldownTimer();
    _cooldownUntil = DateTime.now().add(_cooldownDuration);
    _cooldownSeconds = (_cooldownDuration.inMilliseconds / 1000).ceil();
    _cooldownTimer = Timer.periodic(_tickDuration, (_) => _tickCooldown());
  }

  void _tickCooldown() {
    final until = _cooldownUntil;
    if (until == null) {
      _stopCooldownTimer();
      return;
    }

    final remainingMilliseconds = until
        .difference(DateTime.now())
        .inMilliseconds;
    if (remainingMilliseconds <= 0) {
      _cooldownTimer?.cancel();
      _cooldownTimer = null;
      _cooldownUntil = null;
      _cooldownSeconds = 0;
      _failedAttempts = 0;
      _errorMessage = null;
    } else {
      _cooldownSeconds = (remainingMilliseconds / 1000).ceil();
    }
    _notify();
  }

  void _stopCooldownTimer() {
    _cooldownTimer?.cancel();
    _cooldownTimer = null;
  }

  void _notify() {
    if (!_disposed) {
      notifyListeners();
    }
  }

  @override
  void dispose() {
    _disposed = true;
    _subscription?.cancel();
    _stopCooldownTimer();
    super.dispose();
  }
}
