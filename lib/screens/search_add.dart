import 'package:flutter/material.dart';

import 'customer/customer_shell.dart';

/// Legacy route wrapper: search now lives inside the Shop tab.
class SearchAddScreen extends StatelessWidget {
  const SearchAddScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return const CustomerShell(initialIndex: CustomerShell.shopPage);
  }
}
