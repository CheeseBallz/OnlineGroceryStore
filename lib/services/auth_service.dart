import '../models/user_profile.dart';

/// Provider-neutral user, so providers and screens never import Firebase.
class AuthUser {
  const AuthUser({required this.uid, this.email});

  final String uid;
  final String? email;
}

/// A human-readable failure produced by an [AuthService] implementation.
class AuthFailure implements Exception {
  const AuthFailure(this.code, this.message);

  final String code;
  final String message;

  @override
  String toString() => message;
}

/// Dependency inversion boundary for authentication.
abstract class AuthService {
  /// Emits the current user once, then again whenever the session changes.
  Stream<AuthUser?> get authStateChanges;

  AuthUser? get currentUser;

  Future<AuthUser> signUp({
    required String name,
    required String email,
    required String username,
    required String password,
  });

  Future<AuthUser> signIn({required String email, required String password});

  Future<void> signOut();

  Future<void> sendPasswordResetEmail(String email);

  Future<void> changePassword({
    required String currentPassword,
    required String newPassword,
  });

  Future<UserProfile?> fetchProfile(String uid);

  /// Creates an Auth user, a customer profile and a pending rider application.
  ///
  /// Concrete test doubles may leave this unimplemented; only the rider signup
  /// screen calls it.
  Future<AuthUser> signUpRider({
    required String name,
    required String email,
    required String phone,
    required String password,
    required String cnic,
    required String licenseNumber,
    required String vehicleNumber,
  }) {
    throw UnimplementedError('Rider signup is not supported by this service.');
  }

  /// Saves the customer phone number required before checkout.
  Future<void> updatePhone({required String uid, required String phone}) {
    throw UnimplementedError(
      'Phone updates are not supported by this service.',
    );
  }

  /// Saves the customer delivery address shown on the home header.
  Future<void> updateAddress({required String uid, required String address}) {
    throw UnimplementedError(
      'Address updates are not supported by this service.',
    );
  }

  /// Best-effort session persistence hint. Web honours it (local vs session);
  /// native platforms keep Firebase sessions until sign-out.
  Future<void> setKeepSignedIn(bool keep) async {}
}
