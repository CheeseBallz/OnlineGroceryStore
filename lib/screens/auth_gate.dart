import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../providers/auth_provider.dart';
import 'account_menu.dart';
import 'admin/admin_home.dart';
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
      return const Scaffold(
        body: Center(child: CircularProgressIndicator()),
      );
    }

    if (auth.status == AuthStatus.unauthenticated) {
      return const LoginScreen();
    }

    final access = auth.access;
    if (access == null) {
      return const Scaffold(
        body: Center(child: CircularProgressIndicator()),
      );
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
    return const AccountMenuScreen();
  }
}
