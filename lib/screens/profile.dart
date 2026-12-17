import 'package:flutter/material.dart';

import 'customer/customer_shell.dart';

/// Legacy route wrapper: opens the customer shell on the Profile tab.
class ProfileScreen extends StatelessWidget {
  const ProfileScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return const CustomerShell(initialIndex: 4);
  }
}
