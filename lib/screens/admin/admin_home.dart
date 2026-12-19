import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../models/complaint.dart';
import '../../models/order.dart';
import '../../models/role_models.dart';
import '../../providers/auth_provider.dart';
import '../../services/complaint_service.dart';
import '../../services/order_service.dart';
import '../../services/role_service.dart';
import '../../theme/app_colors.dart';
import '../../widgets/app_card.dart';
import '../../widgets/brand_wordmark.dart';
import '../../widgets/gradient_app_bar.dart';
import 'admin_analytics.dart';
import 'admin_complaints.dart';
import 'admin_orders.dart';
import 'admin_products.dart';
import 'admin_riders.dart';

/// Admin landing dashboard with live counts and links to store management tools.
class AdminHomeScreen extends StatefulWidget {
  const AdminHomeScreen({super.key});

  @override
  State<AdminHomeScreen> createState() => _AdminHomeScreenState();
}

class _AdminHomeScreenState extends State<AdminHomeScreen> {
  // Cached streams so dashboard rebuilds don't re-subscribe to Firestore.
  late final Stream<List<Order>> _ordersStream;
  late final Stream<List<Complaint>> _complaintsStream;
  late final Stream<List<RiderApplication>> _applicationsStream;
  late final Stream<List<RiderApplication>> _approvedRidersStream;

  @override
  void initState() {
    super.initState();
    _ordersStream = context.read<OrderService>().watchAllOrders();
    _complaintsStream = context.read<ComplaintService>().watchAllComplaints();
    final roleService = context.read<RoleService>();
    _applicationsStream = roleService.watchApplications();
    _approvedRidersStream = roleService.watchApprovedRiders();
  }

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

  void _open(Widget screen) {
    Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => screen));
  }

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthProvider>();
    final textTheme = Theme.of(context).textTheme;
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: GradientAppBar(
        title: 'Admin panel',
        actions: [
          IconButton(
            tooltip: 'Logout',
            onPressed: auth.isBusy ? null : () => _logout(context),
            icon: const Icon(Icons.logout_rounded, color: Colors.white),
          ),
        ],
      ),
      body: SafeArea(
        top: false,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 18, 16, 28),
          children: [
            AppCard(
              padding: const EdgeInsets.all(18),
              gradient: AppColors.softMintGradient,
              borderColor: AppColors.border,
              child: Row(
                children: [
                  Container(
                    width: 54,
                    height: 54,
                    decoration: const BoxDecoration(
                      gradient: AppColors.headerGradient,
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(
                      Icons.admin_panel_settings_rounded,
                      color: Colors.white,
                      size: 27,
                    ),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Store administration',
                          style: textTheme.titleMedium?.copyWith(
                            fontSize: 17,
                            fontWeight: FontWeight.w700,
                            color: AppColors.charcoal,
                          ),
                        ),
                        const SizedBox(height: 3),
                        Text(
                          auth.user?.email ?? 'Admin',
                          style: textTheme.bodySmall?.copyWith(
                            fontSize: 12.5,
                            color: AppColors.textSecondary,
                          ),
                        ),
                        const SizedBox(height: 8),
                        const BrandWordmark(
                          fontSize: 13,
                          color: AppColors.forestDark,
                          dotColor: AppColors.leaf,
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 20),
            const SectionHeader(title: 'Live overview'),
            const SizedBox(height: 4),
            Text(
              'Live counts from orders, riders and complaints.',
              style: textTheme.bodySmall?.copyWith(
                fontSize: 12,
                color: AppColors.textSecondary,
              ),
            ),
            const SizedBox(height: 10),
            GridView.builder(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              padding: EdgeInsets.zero,
              itemCount: 4,
              gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: 2,
                mainAxisSpacing: 10,
                crossAxisSpacing: 10,
                mainAxisExtent: 118,
              ),
              itemBuilder: (context, index) {
                switch (index) {
                  case 0:
                    return _OverviewMetricTile<RiderApplication>(
                      key: const ValueKey('overview-pending-applications'),
                      stream: _applicationsStream,
                      valueBuilder: (items) =>
                          '${items.where((application) => application.status == RiderApplicationStatus.pending).length}',
                      icon: Icons.assignment_ind_outlined,
                      label: 'Pending applications',
                      accent: AppColors.info,
                      onTap: () =>
                          _open(const AdminRidersScreen(initialTab: 0)),
                    );
                  case 1:
                    return _OverviewMetricTile<RiderApplication>(
                      key: const ValueKey('overview-online-riders'),
                      stream: _approvedRidersStream,
                      valueBuilder: (items) {
                        final active = items
                            .where((rider) => rider.active)
                            .toList(growable: false);
                        final online = active
                            .where((rider) => rider.isOnline)
                            .length;
                        return '$online / ${active.length}';
                      },
                      icon: Icons.delivery_dining_rounded,
                      label: 'Online / active riders',
                      accent: AppColors.success,
                      onTap: () =>
                          _open(const AdminRidersScreen(initialTab: 1)),
                    );
                  case 2:
                    return _OverviewMetricTile<Order>(
                      key: const ValueKey('overview-unassigned-orders'),
                      stream: _ordersStream,
                      valueBuilder: (items) =>
                          '${items.where((order) => order.canBeClaimed).length}',
                      icon: Icons.pending_actions_rounded,
                      label: 'Unassigned orders',
                      accent: AppColors.warningText,
                      onTap: () => _open(
                        const AdminOrdersScreen(
                          initialFilter: AdminOrderFilter.unassigned,
                        ),
                      ),
                    );
                  default:
                    return _OverviewMetricTile<Complaint>(
                      key: const ValueKey('overview-unresolved-complaints'),
                      stream: _complaintsStream,
                      valueBuilder: (items) =>
                          '${items.where((complaint) => !complaint.resolved).length}',
                      icon: Icons.support_agent_rounded,
                      label: 'Unresolved complaints',
                      accent: AppColors.error,
                      onTap: () => _open(const AdminComplaintsScreen()),
                    );
                }
              },
            ),
            const SizedBox(height: 20),
            const SectionHeader(title: 'Insights'),
            const SizedBox(height: 10),
            _AdminTile(
              icon: Icons.insights_rounded,
              title: 'Analytics',
              subtitle: 'Sales, deliveries, riders and customer insights',
              highlighted: true,
              onTap: () => _open(const AdminAnalyticsScreen()),
            ),
            const SizedBox(height: 10),
            const SectionHeader(title: 'Manage'),
            const SizedBox(height: 10),
            _AdminTile(
              icon: Icons.inventory_2_outlined,
              title: 'Products',
              subtitle: 'Add, edit and hide products in the catalog',
              onTap: () => _open(const AdminProductsScreen()),
            ),
            _AdminTile(
              icon: Icons.delivery_dining_rounded,
              title: 'Riders',
              subtitle: 'Approve applications and manage approved riders',
              onTap: () => _open(const AdminRidersScreen()),
            ),
            _AdminTile(
              icon: Icons.receipt_long_outlined,
              title: 'Orders',
              subtitle: 'View, assign, unassign and cancel orders',
              onTap: () => _open(const AdminOrdersScreen()),
            ),
            _AdminTile(
              icon: Icons.support_agent_rounded,
              title: 'Complaints',
              subtitle: 'Review and resolve customer complaints',
              onTap: () => _open(const AdminComplaintsScreen()),
            ),
          ],
        ),
      ),
    );
  }
}

class _OverviewMetricTile<T> extends StatelessWidget {
  const _OverviewMetricTile({
    super.key,
    required this.stream,
    required this.valueBuilder,
    required this.icon,
    required this.label,
    required this.accent,
    required this.onTap,
  });

  final Stream<List<T>> stream;
  final String Function(List<T> items) valueBuilder;
  final IconData icon;
  final String label;
  final Color accent;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return StreamBuilder<List<T>>(
      stream: stream,
      builder: (context, snapshot) {
        final hasData = snapshot.hasData;
        final failed = snapshot.hasError && !hasData;
        final value = hasData ? valueBuilder(snapshot.data!) : '—';
        return AppCard(
          padding: const EdgeInsets.all(13),
          onTap: onTap,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    width: 32,
                    height: 32,
                    decoration: BoxDecoration(
                      color: accent.withValues(alpha: 0.12),
                      shape: BoxShape.circle,
                    ),
                    child: Icon(icon, size: 16, color: accent),
                  ),
                  const Spacer(),
                  Icon(
                    failed
                        ? Icons.error_outline_rounded
                        : Icons.chevron_right_rounded,
                    size: 18,
                    color: failed ? AppColors.error : AppColors.textHint,
                  ),
                ],
              ),
              const Spacer(),
              SizedBox(
                width: double.infinity,
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: Text(
                    value,
                    maxLines: 1,
                    style: textTheme.titleLarge?.copyWith(
                      fontSize: 20,
                      fontWeight: FontWeight.w700,
                      color: failed ? AppColors.error : AppColors.charcoal,
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 2),
              Text(
                label,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: textTheme.bodySmall?.copyWith(
                  fontSize: 11.5,
                  height: 1.2,
                  color: AppColors.textSecondary,
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

class _AdminTile extends StatelessWidget {
  const _AdminTile({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
    this.highlighted = false,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;
  final bool highlighted;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return AppCard(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(14),
      color: highlighted ? AppColors.mintLight : null,
      borderColor: highlighted ? AppColors.leaf.withValues(alpha: 0.22) : null,
      onTap: onTap,
      child: Row(
        children: [
          Container(
            width: 46,
            height: 46,
            decoration: BoxDecoration(
              color: AppColors.mint,
              borderRadius: BorderRadius.circular(15),
            ),
            child: Icon(icon, color: AppColors.forest, size: 23),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: textTheme.titleSmall?.copyWith(
                    fontSize: 15,
                    fontWeight: FontWeight.w600,
                    color: AppColors.charcoal,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  subtitle,
                  style: textTheme.bodySmall?.copyWith(
                    fontSize: 12,
                    height: 1.35,
                    color: AppColors.textSecondary,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Container(
            width: 30,
            height: 30,
            decoration: const BoxDecoration(
              color: AppColors.fieldFill,
              shape: BoxShape.circle,
            ),
            child: const Icon(
              Icons.chevron_right_rounded,
              size: 19,
              color: AppColors.textSecondary,
            ),
          ),
        ],
      ),
    );
  }
}
