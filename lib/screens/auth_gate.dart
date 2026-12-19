import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../providers/auth_provider.dart';
import 'admin/admin_home.dart';
import 'customer/customer_shell.dart';
import 'login.dart';
import 'rider/rider_home.dart';
import 'rider_status.dart';

/// Chooses the first screen based on authentication and Firestore role.
class AuthGate extends StatelessWidget {
  const AuthGate({super.key});

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthProvider>();

    if (auth.status == AuthStatus.loading) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }

    if (auth.status == AuthStatus.unauthenticated) {
      return const LoginScreen();
    }

    if (auth.accessError != null) {
      return Scaffold(
        body: SafeArea(
          child: Center(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(Icons.cloud_off_outlined, size: 48),
                  const SizedBox(height: 16),
                  Text(
                    auth.accessError!,
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 20),
                  ElevatedButton(
                    onPressed: auth.refreshAccess,
                    child: const Text('Retry'),
                  ),
                  TextButton(
                    onPressed: () {
                      auth.logout();
                    },
                    child: const Text('Sign out'),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
    }

    final access = auth.access;
    if (access == null) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }

    if (access.isDisabled) {
      return const RiderStatusScreen(status: RiderGateStatus.disabled);
    }
    if (access.isAdmin) {
      return const AdminHomeScreen();
    }
    if (access.isRider) {
      return const RiderHomeScreen();
    }
    if (access.isPendingRider) {
      return const RiderStatusScreen(status: RiderGateStatus.pending);
    }
    if (access.isRejectedRider) {
      return const RiderStatusScreen(status: RiderGateStatus.rejected);
    }
    return const CustomerShell();
  }
}
