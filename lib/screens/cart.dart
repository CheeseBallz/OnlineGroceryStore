import 'package:flutter/material.dart';

import 'customer/customer_shell.dart';

/// Legacy route wrapper: opens the customer shell on the Cart tab.
class CartScreen extends StatelessWidget {
  const CartScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return const CustomerShell(initialIndex: 2);
  }
}
