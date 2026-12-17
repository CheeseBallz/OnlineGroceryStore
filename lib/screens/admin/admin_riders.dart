import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../models/role_models.dart';
import '../../providers/auth_provider.dart';
import '../../services/auth_service.dart';
import '../../services/role_service.dart';
import '../../theme/app_colors.dart';
import '../../widgets/app_card.dart';
import '../../widgets/gradient_app_bar.dart';
import '../../widgets/gradient_button.dart';
import '../../widgets/skeletons.dart';
import '../../widgets/state_views.dart';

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
            style: FilledButton.styleFrom(backgroundColor: AppColors.error),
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
      await context.read<AuthService>().sendPasswordResetEmail(
        application.email,
      );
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
    final textTheme = Theme.of(context).textTheme;
    return DefaultTabController(
      length: 2,
      child: Scaffold(
        backgroundColor: AppColors.background,
        appBar: GradientAppBar(
          title: 'Riders',
          bottom: TabBar(
            labelColor: Colors.white,
            unselectedLabelColor: Colors.white.withValues(alpha: 0.76),
            indicatorColor: AppColors.limeBright,
            indicatorWeight: 3,
            dividerColor: Colors.transparent,
            labelStyle: textTheme.labelLarge?.copyWith(
              fontWeight: FontWeight.w600,
              letterSpacing: 0.1,
            ),
            unselectedLabelStyle: textTheme.labelLarge?.copyWith(
              fontWeight: FontWeight.w500,
            ),
            tabs: const [
              Tab(text: 'Applications'),
              Tab(text: 'Approved riders'),
            ],
          ),
        ),
        body: SafeArea(
          top: false,
          child: TabBarView(
            children: [
              StreamBuilder<List<RiderApplication>>(
                stream: roleService.watchApplications(),
                builder: (context, snapshot) {
                  if (snapshot.connectionState == ConnectionState.waiting) {
                    return const ListSkeleton(itemCount: 4, itemHeight: 112);
                  }
                  if (snapshot.hasError) {
                    return const AppErrorState(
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
                    return const AppEmptyState(
                      icon: Icons.hourglass_empty_rounded,
                      title: 'No pending applications',
                      message: 'New rider applications will appear here.',
                    );
                  }
                  return ListView.builder(
                    padding: const EdgeInsets.fromLTRB(16, 14, 16, 28),
                    itemCount: pending.length,
                    itemBuilder: (context, index) {
                      final application = pending[index];
                      return AppCard(
                        margin: const EdgeInsets.only(bottom: 12),
                        padding: EdgeInsets.zero,
                        child: Theme(
                          data: Theme.of(context)
                              .copyWith(dividerColor: Colors.transparent),
                          child: ExpansionTile(
                            tilePadding: const EdgeInsets.symmetric(
                              horizontal: 14,
                              vertical: 4,
                            ),
                            childrenPadding: const EdgeInsets.fromLTRB(
                              14,
                              0,
                              14,
                              14,
                            ),
                            iconColor: AppColors.forest,
                            collapsedIconColor: AppColors.textSecondary,
                            leading: Container(
                              width: 42,
                              height: 42,
                              decoration: const BoxDecoration(
                                color: AppColors.mint,
                                shape: BoxShape.circle,
                              ),
                              child: const Icon(
                                Icons.delivery_dining_rounded,
                                color: AppColors.forest,
                                size: 21,
                              ),
                            ),
                            title: Text(
                              application.name,
                              style: textTheme.titleSmall?.copyWith(
                                fontSize: 14.5,
                                fontWeight: FontWeight.w600,
                                color: AppColors.charcoal,
                              ),
                            ),
                            subtitle: Text(
                              application.email,
                              style: textTheme.bodySmall?.copyWith(
                                fontSize: 12,
                                color: AppColors.textSecondary,
                              ),
                            ),
                            children: [
                              const Divider(height: 18),
                              _DetailRow(
                                label: 'Phone',
                                value: application.phone,
                              ),
                              _DetailRow(
                                label: 'CNIC',
                                value: application.cnic,
                              ),
                              _DetailRow(
                                label: 'License',
                                value: application.licenseNumber,
                              ),
                              _DetailRow(
                                label: 'Vehicle',
                                value: application.vehicleNumber,
                              ),
                              const SizedBox(height: 14),
                              Row(
                                children: [
                                  Expanded(
                                    child: SizedBox(
                                      height: 48,
                                      child: OutlinedButton(
                                        onPressed: () =>
                                            _reject(context, application),
                                        style: OutlinedButton.styleFrom(
                                          foregroundColor: AppColors.error,
                                          side: const BorderSide(
                                            color: AppColors.errorSoft,
                                          ),
                                        ),
                                        child: const Text('Reject'),
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 10),
                                  Expanded(
                                    child: GradientButton(
                                      label: 'Approve',
                                      icon: Icons.check_rounded,
                                      height: 48,
                                      onPressed: () =>
                                          _approve(context, application),
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ),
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
                    return const ListSkeleton(itemCount: 4, itemHeight: 112);
                  }
                  if (snapshot.hasError) {
                    return const AppErrorState(
                      message: 'Could not load approved riders.',
                    );
                  }
                  final riders = snapshot.data ?? const [];
                  if (riders.isEmpty) {
                    return const AppEmptyState(
                      icon: Icons.delivery_dining_rounded,
                      title: 'No approved riders',
                      message: 'Approve an application to add a rider.',
                    );
                  }
                  return ListView.builder(
                    padding: const EdgeInsets.fromLTRB(16, 14, 16, 28),
                    itemCount: riders.length,
                    itemBuilder: (context, index) {
                      final rider = riders[index];
                      return AppCard(
                        margin: const EdgeInsets.only(bottom: 12),
                        padding: EdgeInsets.zero,
                        child: Theme(
                          data: Theme.of(context)
                              .copyWith(dividerColor: Colors.transparent),
                          child: ExpansionTile(
                            tilePadding: const EdgeInsets.symmetric(
                              horizontal: 14,
                              vertical: 4,
                            ),
                            childrenPadding: const EdgeInsets.fromLTRB(
                              14,
                              0,
                              14,
                              14,
                            ),
                            iconColor: AppColors.forest,
                            collapsedIconColor: AppColors.textSecondary,
                            leading: Container(
                              width: 42,
                              height: 42,
                              decoration: BoxDecoration(
                                color: rider.active
                                    ? AppColors.mint
                                    : AppColors.fieldFill,
                                shape: BoxShape.circle,
                              ),
                              child: Icon(
                                rider.active
                                    ? Icons.delivery_dining_rounded
                                    : Icons.block_rounded,
                                color: rider.active
                                    ? AppColors.forest
                                    : AppColors.textSecondary,
                                size: 21,
                              ),
                            ),
                            title: Text(
                              rider.name,
                              style: textTheme.titleSmall?.copyWith(
                                fontSize: 14.5,
                                fontWeight: FontWeight.w600,
                                color: AppColors.charcoal,
                              ),
                            ),
                            subtitle: Text(
                              rider.email,
                              style: textTheme.bodySmall?.copyWith(
                                fontSize: 12,
                                color: AppColors.textSecondary,
                              ),
                            ),
                            trailing: Switch(
                              value: rider.active,
                              activeThumbColor: AppColors.leaf,
                              activeTrackColor: AppColors.mint,
                              onChanged: (value) =>
                                  _toggleActive(context, rider, value),
                            ),
                            children: [
                              const Divider(height: 18),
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
                              const SizedBox(height: 14),
                              SizedBox(
                                width: double.infinity,
                                height: 48,
                                child: OutlinedButton.icon(
                                  onPressed: () =>
                                      _resetPassword(context, rider),
                                  icon: const Icon(Icons.lock_reset_rounded),
                                  label: const Text(
                                    'Send password reset email',
                                  ),
                                ),
                              ),
                            ],
                          ),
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
    final textTheme = Theme.of(context).textTheme;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Text(
              label,
              style: textTheme.bodySmall?.copyWith(
                fontSize: 12.5,
                color: AppColors.textSecondary,
              ),
            ),
          ),
          const SizedBox(width: 12),
          Flexible(
            child: Text(
              value,
              textAlign: TextAlign.right,
              style: textTheme.bodySmall?.copyWith(
                fontSize: 12.5,
                fontWeight: FontWeight.w500,
                color: AppColors.charcoal,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
