import 'package:flutter/material.dart';

import 'customer/customer_shell.dart';

/// Legacy route wrapper: menu add now lives inside the Shop tab.
class MenuAddScreen extends StatelessWidget {
  const MenuAddScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return const CustomerShell(initialIndex: CustomerShell.shopPage);
  }
}
