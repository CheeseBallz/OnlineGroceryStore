import 'package:flutter/material.dart';

import 'customer/customer_shell.dart';

/// Legacy route wrapper: opens the customer shell on the Shop tab.
class StoreMenuScreen extends StatelessWidget {
  const StoreMenuScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return const CustomerShell(initialIndex: CustomerShell.shopPage);
  }
}
