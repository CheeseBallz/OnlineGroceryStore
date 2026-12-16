import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../providers/auth_provider.dart';
import 'account_menu.dart';
import 'login.dart';

/// Chooses the first screen based on the authentication session.
class AuthGate extends StatelessWidget {
  const AuthGate({super.key});

  @override
  Widget build(BuildContext context) {
    return switch (context.watch<AuthProvider>().status) {
      AuthStatus.loading => const Scaffold(
        body: Center(child: CircularProgressIndicator()),
      ),
      AuthStatus.authenticated => const AccountMenuScreen(),
      AuthStatus.unauthenticated => const LoginScreen(),
    };
  }
}
