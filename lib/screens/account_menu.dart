import 'package:flutter/material.dart';

import 'customer/customer_shell.dart';

/// Legacy route wrapper: the customer account menu was replaced by the
/// five-tab [CustomerShell].
class AccountMenuScreen extends StatelessWidget {
  const AccountMenuScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return const CustomerShell();
  }
}
