import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';

import '../models/user_profile.dart';
import '../utils/validators.dart';
import 'auth_service.dart';

/// Firebase implementation of [AuthService].
class FirebaseAuthService implements AuthService {
  FirebaseAuthService({FirebaseAuth? auth, FirebaseFirestore? firestore})
    : _auth = auth ?? FirebaseAuth.instance,
      _firestore = firestore ?? FirebaseFirestore.instance;

  final FirebaseAuth _auth;
  final FirebaseFirestore _firestore;

  @override
  Stream<AuthUser?> get authStateChanges {
    return _auth.authStateChanges().map(_toAuthUser);
  }

  @override
  AuthUser? get currentUser => _toAuthUser(_auth.currentUser);

  AuthUser? _toAuthUser(User? user) {
    if (user == null) {
      return null;
    }
    return AuthUser(uid: user.uid, email: user.email);
  }

  @override
  Future<AuthUser> signUp({
    required String name,
    required String email,
    required String username,
    required String password,
  }) async {
    User? createdUser;
    try {
      final credential = await _auth.createUserWithEmailAndPassword(
        email: email.trim(),
        password: password,
      );
      createdUser = credential.user;
      if (createdUser == null) {
        throw const AuthFailure(
          'signup-failed',
          'Could not create your account. Please try again.',
        );
      }

      // Profile write happens immediately after the Auth user is created.
      await _firestore.collection('users').doc(createdUser.uid).set({
        'name': name.trim(),
        'email': email.trim(),
        'username': username.trim(),
        'phone': '',
        'createdAt': FieldValue.serverTimestamp(),
      });

      // Best-effort account verification email. Rules do not block sign-in on
      // an unverified address so existing accounts stay usable.
      try {
        await createdUser.sendEmailVerification();
      } catch (_) {
        // Verification email delivery is best effort.
      }

      return AuthUser(uid: createdUser.uid, email: createdUser.email);
    } on FirebaseAuthException catch (error) {
      throw _mapAuthException(error);
    } catch (error) {
      // If the profile write failed, remove the half-created Auth user so the
      // email can be used again. This is the rollback required on sign-up.
      if (createdUser != null) {
        try {
          await createdUser.delete();
        } catch (_) {
          // If deletion fails, at least do not leave a half-created account
          // signed in on this device.
          try {
            await _auth.signOut();
          } catch (_) {
            // Nothing else we can do here; the original error is more useful.
          }
        }
      }
      if (error is AuthFailure) {
        rethrow;
      }
      throw const AuthFailure(
        'profile-write-failed',
        'Your account could not be created because the profile could not be saved. Please try again.',
      );
    }
  }

  @override
  Future<AuthUser> signUpRider({
    required String name,
    required String email,
    required String phone,
    required String password,
    required String cnic,
    required String licenseNumber,
    required String vehicleNumber,
  }) async {
    User? createdUser;
    try {
      final credential = await _auth.createUserWithEmailAndPassword(
        email: email.trim(),
        password: password,
      );
      createdUser = credential.user;
      if (createdUser == null) {
        throw const AuthFailure(
          'signup-failed',
          'Could not create your rider account. Please try again.',
        );
      }

      final cleanPhone = Validators.normalizeDigits(phone);
      final cleanCnic = Validators.normalizeDigits(cnic);
      final batch = _firestore.batch();
      batch.set(_firestore.collection('users').doc(createdUser.uid), {
        'name': name.trim(),
        'email': email.trim(),
        'username': '',
        'phone': cleanPhone,
        'createdAt': FieldValue.serverTimestamp(),
      });
      batch.set(_firestore.collection('riderRequests').doc(createdUser.uid), {
        'name': name.trim(),
        'email': email.trim(),
        'phone': cleanPhone,
        'cnic': cleanCnic,
        'licenseNumber': licenseNumber.trim(),
        'vehicleNumber': vehicleNumber.trim(),
        'status': 'pending',
        'active': true,
        'isOnline': false,
        'createdAt': FieldValue.serverTimestamp(),
        'updatedAt': FieldValue.serverTimestamp(),
      });
      await batch.commit();

      try {
        await createdUser.sendEmailVerification();
      } catch (_) {
        // Verification email delivery is best effort.
      }

      return AuthUser(uid: createdUser.uid, email: createdUser.email);
    } on FirebaseAuthException catch (error) {
      throw _mapAuthException(error);
    } catch (error) {
      if (createdUser != null) {
        try {
          await createdUser.delete();
        } catch (_) {
          try {
            await _auth.signOut();
          } catch (_) {
            // The original error is more useful than the rollback error.
          }
        }
      }
      if (error is AuthFailure) {
        rethrow;
      }
      throw const AuthFailure(
        'profile-write-failed',
        'Your rider account could not be created because the application '
            'could not be saved. Please try again.',
      );
    }
  }

  @override
  Future<AuthUser> signIn({
    required String email,
    required String password,
  }) async {
    try {
      final credential = await _auth.signInWithEmailAndPassword(
        email: email.trim(),
        password: password,
      );
      final user = credential.user;
      if (user == null) {
        throw const AuthFailure(
          'signin-failed',
          'Could not sign you in. Please try again.',
        );
      }
      return AuthUser(uid: user.uid, email: user.email);
    } on FirebaseAuthException catch (error) {
      throw _mapAuthException(error);
    }
  }

  @override
  Future<void> signOut() async {
    try {
      await _auth.signOut();
    } on FirebaseAuthException catch (error) {
      throw _mapAuthException(error);
    }
  }

  @override
  Future<void> sendPasswordResetEmail(String email) async {
    try {
      await _auth.sendPasswordResetEmail(email: email.trim());
    } on FirebaseAuthException catch (error) {
      throw _mapAuthException(error);
    }
  }

  @override
  Future<void> changePassword({
    required String currentPassword,
    required String newPassword,
  }) async {
    final user = _auth.currentUser;
    if (user == null) {
      throw const AuthFailure(
        'not-signed-in',
        'You are not signed in. Please log in again.',
      );
    }
    final email = user.email;
    if (email == null) {
      throw const AuthFailure(
        'missing-email',
        'This account has no email address.',
      );
    }

    try {
      final credential = EmailAuthProvider.credential(
        email: email,
        password: currentPassword,
      );
      await user.reauthenticateWithCredential(credential);
      await user.updatePassword(newPassword);
    } on FirebaseAuthException catch (error) {
      if (error.code == 'wrong-password' ||
          error.code == 'invalid-credential') {
        throw const AuthFailure('wrong-password', 'Old password is incorrect.');
      }
      if (error.code == 'requires-recent-login') {
        throw const AuthFailure(
          'requires-recent-login',
          'Please log in again before changing your password.',
        );
      }
      throw _mapAuthException(error);
    }
  }

  @override
  Future<void> updatePhone({required String uid, required String phone}) async {
    final digits = Validators.normalizeDigits(phone);
    final validationError = Validators.phone(digits);
    if (validationError != null) {
      throw AuthFailure('invalid-phone', validationError);
    }
    try {
      await _firestore.collection('users').doc(uid).set({
        'phone': digits,
        'updatedAt': FieldValue.serverTimestamp(),
      }, SetOptions(merge: true));
    } on FirebaseException {
      throw const AuthFailure(
        'profile-update-failed',
        'Could not save your phone number. Check your connection and retry.',
      );
    }
  }

  @override
  Future<void> updateAddress({
    required String uid,
    required String address,
  }) async {
    final cleanAddress = address.trim();
    final validationError = Validators.address(cleanAddress);
    if (validationError != null) {
      throw AuthFailure('invalid-address', validationError);
    }
    try {
      await _firestore.collection('users').doc(uid).set({
        'address': cleanAddress,
        'updatedAt': FieldValue.serverTimestamp(),
      }, SetOptions(merge: true));
    } on FirebaseException {
      throw const AuthFailure(
        'profile-update-failed',
        'Could not save your address. Check your connection and retry.',
      );
    }
  }

  @override
  Future<void> setKeepSignedIn(bool keep) async {
    if (!kIsWeb) {
      return;
    }
    try {
      await _auth.setPersistence(
        keep ? Persistence.LOCAL : Persistence.SESSION,
      );
    } on FirebaseAuthException {
      // Persistence is best-effort and must never block sign-in.
    } catch (_) {
      // Some platforms do not support changing persistence.
    }
  }

  @override
  Future<UserProfile?> fetchProfile(String uid) async {
    try {
      final snapshot = await _firestore.collection('users').doc(uid).get();
      if (!snapshot.exists) {
        return null;
      }
      final data = snapshot.data();
      if (data == null) {
        return null;
      }
      return UserProfile.fromMap(data);
    } on FirebaseException {
      throw const AuthFailure(
        'profile-load-failed',
        'Could not load your profile. Check your connection and try again.',
      );
    }
  }

  AuthFailure _mapAuthException(FirebaseAuthException error) {
    switch (error.code) {
      case 'invalid-credential':
      case 'wrong-password':
      case 'invalid-login-credentials':
        return const AuthFailure(
          'invalid-credential',
          'Incorrect email or password.',
        );
      case 'user-not-found':
        // Keep the code so password recovery can still show the generic
        // "if an account exists" message.
        return const AuthFailure(
          'user-not-found',
          'Incorrect email or password.',
        );
      case 'invalid-email':
        return const AuthFailure(
          'invalid-email',
          'Enter a valid email address.',
        );
      case 'user-disabled':
        return const AuthFailure(
          'user-disabled',
          'This account has been disabled.',
        );
      case 'too-many-requests':
        return const AuthFailure(
          'too-many-requests',
          'Too many attempts. Please wait a moment and try again.',
        );
      case 'network-request-failed':
        return const AuthFailure(
          'network-request-failed',
          'Network error. Check your internet connection and try again.',
        );
      case 'email-already-in-use':
        return const AuthFailure(
          'email-already-in-use',
          'An account already exists for this email.',
        );
      case 'weak-password':
        return const AuthFailure('weak-password', 'The password is too weak.');
      case 'requires-recent-login':
        return const AuthFailure(
          'requires-recent-login',
          'Please log in again before making this change.',
        );
      case 'operation-not-allowed':
        return const AuthFailure(
          'operation-not-allowed',
          'Email/password sign-in is not enabled. Please contact support.',
        );
      default:
        return const AuthFailure(
          'auth-error',
          'Something went wrong. Please try again.',
        );
    }
  }
}
