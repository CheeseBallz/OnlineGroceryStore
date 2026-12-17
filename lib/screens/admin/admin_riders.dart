import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../models/role_models.dart';
import '../../providers/auth_provider.dart';
import '../../services/auth_service.dart';
import '../../services/role_service.dart';

class AdminRidersScreen extends StatelessWidget {
  const AdminRidersScreen({super.key});

  Future<void> _approve(
    BuildContext context,
    RiderApplication application,
  ) async {
    final adminUid = context.read<AuthProvider>().user?.uid;
    if (adminUid == null) {
      return;
    }
    final messenger = ScaffoldMessenger.of(context);
    try {
      await context.read<RoleService>().approveRider(
        application: application,
        adminUid: adminUid,
      );
      messenger.showSnackBar(
        SnackBar(content: Text('${application.name} approved as a rider.')),
      );
    } on RoleFailure catch (failure) {
      messenger.showSnackBar(SnackBar(content: Text(failure.message)));
    }
  }

  Future<void> _reject(
    BuildContext context,
    RiderApplication application,
  ) async {
    final adminUid = context.read<AuthProvider>().user?.uid;
    if (adminUid == null) {
      return;
    }
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Reject application?'),
        content: Text(
          '${application.name} will not be able to deliver. They can edit '
          'and reapply later.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('Reject'),
          ),
        ],
      ),
    );
    if (confirmed != true || !context.mounted) {
      return;
    }
    final messenger = ScaffoldMessenger.of(context);
    try {
      await context.read<RoleService>().rejectRider(
        application: application,
        adminUid: adminUid,
      );
      messenger.showSnackBar(
        SnackBar(content: Text('${application.name} rejected.')),
      );
    } on RoleFailure catch (failure) {
      messenger.showSnackBar(SnackBar(content: Text(failure.message)));
    }
  }

  Future<void> _toggleActive(
    BuildContext context,
    RiderApplication application,
    bool active,
  ) async {
    final messenger = ScaffoldMessenger.of(context);
    try {
      await context.read<RoleService>().setRiderActive(
        uid: application.uid,
        active: active,
      );
      messenger.showSnackBar(
        SnackBar(
          content: Text(
            active
                ? '${application.name} enabled.'
                : '${application.name} disabled.',
          ),
        ),
      );
    } on RoleFailure catch (failure) {
      messenger.showSnackBar(SnackBar(content: Text(failure.message)));
    }
  }

  Future<void> _resetPassword(
    BuildContext context,
    RiderApplication application,
  ) async {
    final messenger = ScaffoldMessenger.of(context);
    try {
      await context
          .read<AuthService>()
          .sendPasswordResetEmail(application.email);
      messenger.showSnackBar(
        SnackBar(
          content: Text('Password reset email sent to ${application.email}.'),
        ),
      );
    } on AuthFailure catch (failure) {
      messenger.showSnackBar(SnackBar(content: Text(failure.message)));
    } catch (_) {
      messenger.showSnackBar(
        const SnackBar(content: Text('Could not send the reset email.')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final roleService = context.read<RoleService>();
    return DefaultTabController(
      length: 2,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('Riders'),
          bottom: const TabBar(
            tabs: [
              Tab(text: 'Applications'),
              Tab(text: 'Approved riders'),
            ],
          ),
        ),
        body: SafeArea(
          child: TabBarView(
            children: [
              StreamBuilder<List<RiderApplication>>(
                stream: roleService.watchApplications(),
                builder: (context, snapshot) {
                  if (snapshot.connectionState == ConnectionState.waiting) {
                    return const Center(child: CircularProgressIndicator());
                  }
                  if (snapshot.hasError) {
                    return const _ErrorView(
                      message: 'Could not load rider applications.',
                    );
                  }
                  final pending = (snapshot.data ?? const [])
                      .where(
                        (application) =>
                            application.status ==
                            RiderApplicationStatus.pending,
                      )
                      .toList();
                  if (pending.isEmpty) {
                    return const _EmptyView(
                      icon: Icons.hourglass_empty,
                      title: 'No pending applications',
                      message: 'New rider applications will appear here.',
                    );
                  }
                  return ListView.builder(
                    padding: const EdgeInsets.all(12),
                    itemCount: pending.length,
                    itemBuilder: (context, index) {
                      final application = pending[index];
                      return Card(
                        child: ExpansionTile(
                          leading: const Icon(Icons.delivery_dining),
                          title: Text(application.name),
                          subtitle: Text(application.email),
                          childrenPadding: const EdgeInsets.fromLTRB(
                            16,
                            0,
                            16,
                            12,
                          ),
                          children: [
                            _DetailRow(label: 'Phone', value: application.phone),
                            _DetailRow(label: 'CNIC', value: application.cnic),
                            _DetailRow(
                              label: 'License',
                              value: application.licenseNumber,
                            ),
                            _DetailRow(
                              label: 'Vehicle',
                              value: application.vehicleNumber,
                            ),
                            const SizedBox(height: 12),
                            Row(
                              children: [
                                Expanded(
                                  child: OutlinedButton(
                                    onPressed: () =>
                                        _reject(context, application),
                                    child: const Text('Reject'),
                                  ),
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: FilledButton(
                                    onPressed: () =>
                                        _approve(context, application),
                                    child: const Text('Approve'),
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      );
                    },
                  );
                },
              ),
              StreamBuilder<List<RiderApplication>>(
                stream: roleService.watchApprovedRiders(),
                builder: (context, snapshot) {
                  if (snapshot.connectionState == ConnectionState.waiting) {
                    return const Center(child: CircularProgressIndicator());
                  }
                  if (snapshot.hasError) {
                    return const _ErrorView(
                      message: 'Could not load approved riders.',
                    );
                  }
                  final riders = snapshot.data ?? const [];
                  if (riders.isEmpty) {
                    return const _EmptyView(
                      icon: Icons.delivery_dining,
                      title: 'No approved riders',
                      message: 'Approve an application to add a rider.',
                    );
                  }
                  return ListView.builder(
                    padding: const EdgeInsets.all(12),
                    itemCount: riders.length,
                    itemBuilder: (context, index) {
                      final rider = riders[index];
                      return Card(
                        child: ExpansionTile(
                          leading: CircleAvatar(
                            child: Icon(
                              rider.active
                                  ? Icons.delivery_dining
                                  : Icons.block,
                            ),
                          ),
                          title: Text(rider.name),
                          subtitle: Text(rider.email),
                          trailing: Switch(
                            value: rider.active,
                            onChanged: (value) =>
                                _toggleActive(context, rider, value),
                          ),
                          childrenPadding: const EdgeInsets.fromLTRB(
                            16,
                            0,
                            16,
                            12,
                          ),
                          children: [
                            _DetailRow(label: 'Phone', value: rider.phone),
                            _DetailRow(label: 'CNIC', value: rider.cnic),
                            _DetailRow(
                              label: 'License',
                              value: rider.licenseNumber,
                            ),
                            _DetailRow(
                              label: 'Vehicle',
                              value: rider.vehicleNumber,
                            ),
                            const SizedBox(height: 12),
                            SizedBox(
                              width: double.infinity,
                              child: OutlinedButton.icon(
                                onPressed: () =>
                                    _resetPassword(context, rider),
                                icon: const Icon(Icons.lock_reset),
                                label: const Text('Send password reset email'),
                              ),
                            ),
                          ],
                        ),
                      );
                    },
                  );
                },
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _DetailRow extends StatelessWidget {
  const _DetailRow({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(child: Text(label)),
          const SizedBox(width: 12),
          Flexible(
            child: Text(
              value,
              textAlign: TextAlign.right,
              style: const TextStyle(fontWeight: FontWeight.w500),
            ),
          ),
        ],
      ),
    );
  }
}

class _EmptyView extends StatelessWidget {
  const _EmptyView({
    required this.icon,
    required this.title,
    required this.message,
  });

  final IconData icon;
  final String title;
  final String message;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 56),
            const SizedBox(height: 12),
            Text(title, style: const TextStyle(fontSize: 18)),
            const SizedBox(height: 4),
            Text(message, textAlign: TextAlign.center),
          ],
        ),
      ),
    );
  }
}

class _ErrorView extends StatelessWidget {
  const _ErrorView({required this.message});

  final String message;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Text(message, textAlign: TextAlign.center),
      ),
    );
  }
}
