// Public named parameters cannot be initializing formals because the matching
// fields are private; keeping the friendly parameter names is intentional.
// ignore_for_file: prefer_initializing_formals

import 'dart:async';

import 'package:flutter/foundation.dart';

import '../models/role_models.dart';
import '../models/user_profile.dart';
import '../services/auth_service.dart';
import '../services/role_service.dart';
import '../utils/validators.dart';

enum AuthStatus { loading, authenticated, unauthenticated }

/// Authentication state, login-attempt throttling and friendly error messages.
///
/// Subscribes to [AuthService.authStateChanges] exactly once in the
/// constructor; it never listens inside `build`.
class AuthProvider extends ChangeNotifier {
  AuthProvider(
    this._authService, {
    RoleService? roleService,
    Duration cooldownDuration = const Duration(seconds: 30),
    Duration tickDuration = const Duration(seconds: 1),
    Future<void> Function()? onBeforeLogout,
  }) : _roleService = roleService,
       _cooldownDuration = cooldownDuration,
       _tickDuration = tickDuration,
       _onBeforeLogout = onBeforeLogout {
    _subscription = _authService.authStateChanges.listen(
      _handleAuthState,
      onError: _handleAuthStreamError,
    );
  }

  static const int maxLoginAttempts = 3;

  final AuthService _authService;
  final RoleService? _roleService;
  final Duration _cooldownDuration;
  final Duration _tickDuration;
  final Future<void> Function()? _onBeforeLogout;

  StreamSubscription<AuthUser?>? _subscription;
  StreamSubscription<UserAccess>? _accessSubscription;
  Timer? _cooldownTimer;
  bool _disposed = false;

  AuthStatus _status = AuthStatus.loading;
  AuthUser? _user;
  UserAccess? _access;
  bool _isBusy = false;
  String? _errorMessage;
  String? _accessError;

  int _failedAttempts = 0;
  DateTime? _cooldownUntil;
  int _cooldownSeconds = 0;

  AuthStatus get status => _status;
  AuthUser? get user => _user;
  UserAccess? get access => _access;
  bool get isBusy => _isBusy;
  String? get errorMessage => _errorMessage;

  /// Non-null when the signed-in user's role stream failed. AuthGate shows a
  /// retry screen instead of silently falling back to the customer shell.
  String? get accessError => _accessError;

  int get failedAttempts => _failedAttempts;
  int get attemptsLeft {
    final remaining = maxLoginAttempts - _failedAttempts;
    return remaining < 0 ? 0 : remaining;
  }

  bool get isInCooldown => _cooldownSeconds > 0;
  int get cooldownSeconds => _cooldownSeconds;

  void _handleAuthState(AuthUser? user) {
    _accessSubscription?.cancel();
    _accessSubscription = null;
    _user = user;

    _accessError = null;
    if (user == null) {
      _access = null;
      _status = AuthStatus.unauthenticated;
      _notify();
      return;
    }

    final roleService = _roleService;
    if (roleService == null) {
      _access = const UserAccess.user();
      _status = AuthStatus.authenticated;
      _notify();
      return;
    }

    // Keep the splash visible until the role and rider application are known,
    // so an admin or rider never briefly sees the customer shell.
    _access = null;
    _status = AuthStatus.loading;
    _notify();
    _accessSubscription = roleService
        .watchAccess(user.uid)
        .listen(
          (access) {
            _access = access;
            _accessError = null;
            _status = AuthStatus.authenticated;
            _notify();
          },
          onError: (Object error) => _handleAccessError(),
        );
  }

  void _handleAccessError() {
    _access = null;
    _accessError =
        'Could not load your account permissions. Check your connection and retry.';
    _errorMessage = _accessError;
    _status = AuthStatus.authenticated;
    _notify();
  }

  void _handleAuthStreamError(Object error) {
    _status = AuthStatus.unauthenticated;
    _errorMessage = 'Your session could not be loaded. Please sign in again.';
    _notify();
  }

  /// Best-effort persistence preference applied before sign-in (web only).
  Future<void> setKeepSignedIn(bool keep) async {
    try {
      await _authService.setKeepSignedIn(keep);
    } catch (_) {
      // Never block login because persistence could not be changed.
    }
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
      _errorMessage = failure.message;
      // Don't lock users out because of transient network/service issues.
      if (_countsTowardCooldown(failure.code)) {
        _failedAttempts++;
        if (_failedAttempts >= maxLoginAttempts) {
          _startCooldown();
        }
      }
      _isBusy = false;
      _notify();
      return false;
    } catch (_) {
      _errorMessage = 'Could not sign in. Please try again.';
      _isBusy = false;
      _notify();
      return false;
    }
  }

  bool _countsTowardCooldown(String code) {
    return code != 'network-request-failed' &&
        code != 'unavailable' &&
        code != 'operation-not-allowed' &&
        code != 'auth-error';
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
      try {
        await _onBeforeLogout?.call();
      } catch (_) {
        // Token cleanup must never block signing out.
      }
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

  Future<bool> signUpRider({
    required String name,
    required String email,
    required String phone,
    required String password,
    required String cnic,
    required String licenseNumber,
    required String vehicleNumber,
  }) async {
    if (_isBusy) {
      return false;
    }

    _isBusy = true;
    _errorMessage = null;
    _notify();

    try {
      await _authService.signUpRider(
        name: name,
        email: email,
        phone: phone,
        password: password,
        cnic: cnic,
        licenseNumber: licenseNumber,
        vehicleNumber: vehicleNumber,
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
      _errorMessage = 'Could not create your rider account. Please try again.';
      return false;
    } finally {
      _isBusy = false;
      _notify();
    }
  }

  Future<bool> updatePhone(String phone) async {
    final uid = _user?.uid;
    if (uid == null) {
      _errorMessage = 'You must be signed in to update your phone number.';
      _notify();
      return false;
    }
    final validationError = Validators.phone(phone);
    if (validationError != null) {
      _errorMessage = validationError;
      _notify();
      return false;
    }
    if (_isBusy) {
      return false;
    }

    final digits = Validators.normalizeDigits(phone);
    _isBusy = true;
    _errorMessage = null;
    _notify();
    try {
      await _authService.updatePhone(uid: uid, phone: digits);
      return true;
    } on AuthFailure catch (failure) {
      _errorMessage = failure.message;
      return false;
    } catch (_) {
      _errorMessage = 'Could not save your phone number. Please retry.';
      return false;
    } finally {
      _isBusy = false;
      _notify();
    }
  }

  Future<bool> updateAddress(String address) async {
    final uid = _user?.uid;
    if (uid == null) {
      _errorMessage = 'You must be signed in to update your address.';
      _notify();
      return false;
    }
    final validationError = Validators.address(address);
    if (validationError != null) {
      _errorMessage = validationError;
      _notify();
      return false;
    }
    if (_isBusy) {
      return false;
    }

    _isBusy = true;
    _errorMessage = null;
    _notify();
    try {
      await _authService.updateAddress(uid: uid, address: address.trim());
      return true;
    } on AuthFailure catch (failure) {
      _errorMessage = failure.message;
      return false;
    } catch (_) {
      _errorMessage = 'Could not save your address. Please retry.';
      return false;
    } finally {
      _isBusy = false;
      _notify();
    }
  }

  /// Re-subscribes to role documents after a manual refresh.
  void refreshAccess() {
    final user = _user;
    final roleService = _roleService;
    if (user == null || roleService == null) {
      return;
    }
    _accessSubscription?.cancel();
    _access = null;
    _accessError = null;
    _status = AuthStatus.loading;
    _notify();
    _accessSubscription = roleService
        .watchAccess(user.uid)
        .listen(
          (access) {
            _access = access;
            _accessError = null;
            _status = AuthStatus.authenticated;
            _notify();
          },
          onError: (Object error) => _handleAccessError(),
        );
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
    _accessSubscription?.cancel();
    _stopCooldownTimer();
    super.dispose();
  }
}
