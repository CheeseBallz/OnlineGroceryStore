import 'package:flutter/material.dart';

import 'customer/customer_shell.dart';

/// Legacy route wrapper: opens the customer shell on the Support tab.
class SupportScreen extends StatelessWidget {
  const SupportScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return const CustomerShell(initialIndex: 3);
  }
}
