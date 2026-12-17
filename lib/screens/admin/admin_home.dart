import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../providers/auth_provider.dart';
import 'admin_complaints.dart';
import 'admin_orders.dart';
import 'admin_products.dart';
import 'admin_riders.dart';

class AdminHomeScreen extends StatelessWidget {
  const AdminHomeScreen({super.key});

  Future<void> _logout(BuildContext context) async {
    final auth = context.read<AuthProvider>();
    final success = await auth.logout();
    if (!context.mounted || success) {
      return;
    }
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(auth.errorMessage ?? 'Could not sign out.')),
    );
  }

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthProvider>();
    return Scaffold(
      appBar: AppBar(
        title: const Text('Admin panel'),
        actions: [
          IconButton(
            tooltip: 'Logout',
            onPressed: auth.isBusy ? null : () => _logout(context),
            icon: const Icon(Icons.logout),
          ),
        ],
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Card(
              child: ListTile(
                leading: const Icon(Icons.admin_panel_settings),
                title: const Text('Store administration'),
                subtitle: Text(auth.user?.email ?? 'Admin'),
              ),
            ),
            const SizedBox(height: 12),
            _AdminTile(
              icon: Icons.inventory_2_outlined,
              title: 'Products',
              subtitle: 'Add, edit, hide and seed the catalog',
              onTap: () => Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) => const AdminProductsScreen(),
                ),
              ),
            ),
            _AdminTile(
              icon: Icons.delivery_dining,
              title: 'Rider applications',
              subtitle: 'Approve, reject and manage riders',
              onTap: () => Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) => const AdminRidersScreen(),
                ),
              ),
            ),
            _AdminTile(
              icon: Icons.receipt_long_outlined,
              title: 'Orders',
              subtitle: 'View, assign, unassign and cancel orders',
              onTap: () => Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) => const AdminOrdersScreen(),
                ),
              ),
            ),
            _AdminTile(
              icon: Icons.support_agent,
              title: 'Complaints',
              subtitle: 'Review and resolve customer complaints',
              onTap: () => Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) => const AdminComplaintsScreen(),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _AdminTile extends StatelessWidget {
  const _AdminTile({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: ListTile(
        leading: Icon(icon),
        title: Text(title),
        subtitle: Text(subtitle),
        trailing: const Icon(Icons.chevron_right),
        onTap: onTap,
      ),
    );
  }
}
