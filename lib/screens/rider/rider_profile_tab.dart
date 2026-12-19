import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../app_routes.dart';
import '../../models/order.dart';
import '../../models/role_models.dart';
import '../../models/rider_stats.dart';
import '../../services/order_service.dart';
import '../../services/role_service.dart';
import '../../theme/app_colors.dart';
import '../../utils/formatters.dart';
import '../../widgets/app_card.dart';
import '../../widgets/skeletons.dart';
import '../../widgets/state_views.dart';
import 'rider_availability_card.dart';

/// Rider profile tab: identity, availability, live delivery statistics,
/// approved rider details and account actions.
class RiderProfileTab extends StatefulWidget {
  const RiderProfileTab({super.key, required this.uid, required this.onLogout});

  final String? uid;
  final Future<void> Function() onLogout;

  @override
  State<RiderProfileTab> createState() => _RiderProfileTabState();
}

class _RiderProfileTabState extends State<RiderProfileTab> {
  bool _availabilityBusy = false;
  String? _streamUid;
  Stream<RiderApplication?>? _applicationStream;
  Stream<List<Order>>? _ordersStream;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final uid = widget.uid;
    if (uid == _streamUid && _applicationStream != null) {
      return;
    }
    _streamUid = uid;
    if (uid == null || uid.isEmpty) {
      _applicationStream = null;
      _ordersStream = null;
      return;
    }
    _applicationStream = context.read<RoleService>().watchApplication(uid);
    _ordersStream = context.read<OrderService>().watchRiderOrders(uid);
  }

  /// Updates the rider's online/offline availability in Firestore.
  Future<void> _toggleAvailability(bool online, {int activeCount = 0}) async {
    final uid = widget.uid;
    if (uid == null || _availabilityBusy) {
      return;
    }
    final messenger = ScaffoldMessenger.of(context);
    if (!online && activeCount > 0) {
      messenger.showSnackBar(
        const SnackBar(
          content: Text(
            'Finish or return your active deliveries before going offline.',
          ),
        ),
      );
      return;
    }
    setState(() {
      _availabilityBusy = true;
    });
    try {
      await context.read<RoleService>().setRiderOnline(
        uid: uid,
        online: online,
      );
    } on RoleFailure catch (failure) {
      if (!mounted) {
        return;
      }
      messenger.showSnackBar(SnackBar(content: Text(failure.message)));
    } catch (_) {
      if (!mounted) {
        return;
      }
      messenger.showSnackBar(
        const SnackBar(content: Text('Could not update your availability.')),
      );
    } finally {
      if (mounted) {
        setState(() {
          _availabilityBusy = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final uid = widget.uid;
    if (uid == null) {
      return const AppEmptyState(
        icon: Icons.person_off_outlined,
        title: 'Not signed in',
        message: 'Sign in again to view your rider profile.',
      );
    }

    return StreamBuilder<RiderApplication?>(
      stream: _applicationStream,
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting &&
            !snapshot.hasData) {
          return const ListSkeleton(itemCount: 3, itemHeight: 170);
        }
        if (snapshot.hasError && !snapshot.hasData) {
          return const AppErrorState(
            message: 'Could not load your rider profile.',
          );
        }
        final application = snapshot.data;
        if (application == null) {
          return const AppEmptyState(
            icon: Icons.badge_outlined,
            title: 'Profile unavailable',
            message: 'Your rider application details could not be found.',
          );
        }
        // Subscribe to _ordersStream once so both the availability guard and
        // delivery stats stay in sync without opening a second listener.
        return StreamBuilder<List<Order>>(
          stream: _ordersStream,
          builder: (context, ordersSnapshot) {
            final ordersLoading =
                ordersSnapshot.connectionState == ConnectionState.waiting &&
                !ordersSnapshot.hasData;
            final ordersError =
                ordersSnapshot.hasError && !ordersSnapshot.hasData;
            final orders = ordersSnapshot.data ?? const <Order>[];
            final activeCount = orders
                .where((order) => order.status == OrderStatuses.assigned)
                .length;
            final blockedOffline = application.isOnline && activeCount > 0;
            final availabilitySubtitle = blockedOffline
                ? activeCount == 1
                      ? 'Finish or return your active delivery before going offline.'
                      : 'Finish or return your $activeCount active deliveries before going offline.'
                : null;
            return ListView(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 28),
              children: [
                _RiderIdentityCard(application: application),
                const SizedBox(height: 14),
                RiderAvailabilityCard(
                  online: application.isOnline,
                  busy: _availabilityBusy,
                  subtitle: availabilitySubtitle,
                  onChanged: _availabilityBusy || blockedOffline
                      ? null
                      : (value) =>
                            _toggleAvailability(value, activeCount: activeCount),
                ),
                const SizedBox(height: 20),
                const SectionHeader(title: 'Delivery performance'),
                const SizedBox(height: 8),
                _RiderStatsSection(
                  loading: ordersLoading,
                  error: ordersError,
                  orders: orders,
                ),
                const SizedBox(height: 20),
                const SectionHeader(title: 'Rider details'),
                const SizedBox(height: 8),
                _RiderDetailsCard(application: application),
                const SizedBox(height: 20),
                const SectionHeader(title: 'Account'),
                const SizedBox(height: 8),
                _RiderAccountCard(onLogout: widget.onLogout),
              ],
            );
          },
        );
      },
    );
  }
}

class _RiderIdentityCard extends StatelessWidget {
  const _RiderIdentityCard({required this.application});

  final RiderApplication application;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final name = application.name.trim().isEmpty
        ? 'Rider'
        : application.name.trim();
    final email = application.email.trim();
    final initial = name.substring(0, 1).toUpperCase();
    final approved =
        application.status == RiderApplicationStatus.approved &&
        application.active;
    final statusLabel = approved
        ? 'Approved rider'
        : application.status == RiderApplicationStatus.pending
        ? 'Pending approval'
        : application.status == RiderApplicationStatus.rejected
        ? 'Application rejected'
        : 'Rider account';
    final statusColor = approved ? AppColors.success : AppColors.warningText;
    final statusBackground = approved
        ? AppColors.successSoft
        : AppColors.warningSoft;

    return AppCard(
      padding: const EdgeInsets.all(18),
      gradient: AppColors.softMintGradient,
      borderColor: AppColors.leaf.withValues(alpha: 0.2),
      child: Row(
        children: [
          Container(
            width: 64,
            height: 64,
            alignment: Alignment.center,
            decoration: const BoxDecoration(
              gradient: AppColors.ctaGradient,
              shape: BoxShape.circle,
              boxShadow: [
                BoxShadow(
                  color: Color(0x33206A2A),
                  blurRadius: 14,
                  offset: Offset(0, 6),
                ),
              ],
            ),
            child: Text(
              initial,
              style: textTheme.headlineMedium?.copyWith(
                fontSize: 26,
                fontWeight: FontWeight.w700,
                color: Colors.white,
              ),
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: textTheme.titleLarge?.copyWith(
                    fontSize: 18.5,
                    fontWeight: FontWeight.w700,
                    color: AppColors.charcoal,
                  ),
                ),
                if (email.isNotEmpty) ...[
                  const SizedBox(height: 2),
                  Text(
                    email,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: textTheme.bodySmall?.copyWith(
                      fontSize: 12.5,
                      color: AppColors.textSecondary,
                    ),
                  ),
                ],
                const SizedBox(height: 8),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: statusBackground,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(
                      color: statusColor.withValues(alpha: 0.18),
                    ),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        approved
                            ? Icons.verified_rounded
                            : Icons.hourglass_empty_rounded,
                        size: 13,
                        color: statusColor,
                      ),
                      const SizedBox(width: 4),
                      Text(
                        statusLabel,
                        style: textTheme.bodySmall?.copyWith(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w600,
                          color: statusColor,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _RiderStatsSection extends StatelessWidget {
  const _RiderStatsSection({
    required this.loading,
    required this.error,
    required this.orders,
  });

  final bool loading;
  final bool error;
  final List<Order> orders;

  @override
  Widget build(BuildContext context) {
    if (loading) {
      return const InlineLoadingCard(
        message: 'Loading your delivery statistics...',
      );
    }
    if (error) {
      return AppCard(
        padding: const EdgeInsets.all(14),
        color: AppColors.warningSoft,
        borderColor: AppColors.warning.withValues(alpha: 0.25),
        shadow: false,
        child: Row(
          children: [
            const Icon(
              Icons.cloud_off_rounded,
              size: 19,
              color: AppColors.warningText,
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                'Could not load your delivery statistics.',
                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                  fontSize: 12.5,
                  color: AppColors.warningText,
                ),
              ),
            ),
          ],
        ),
      );
    }
    final stats = RiderStats.fromOrders(orders);
    return _RiderStatsCard(stats: stats);
  }
}

class _RiderStatsCard extends StatelessWidget {
  const _RiderStatsCard({required this.stats});

  final RiderStats stats;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return AppCard(
      padding: const EdgeInsets.fromLTRB(14, 16, 14, 14),
      child: Column(
        children: [
          Row(
            children: [
              Expanded(
                child: _StatTile(
                  icon: Icons.check_circle_outline_rounded,
                  color: AppColors.success,
                  value: '${stats.delivered}',
                  label: 'Delivered',
                ),
              ),
              Expanded(
                child: _StatTile(
                  icon: Icons.delivery_dining_rounded,
                  color: AppColors.info,
                  value: '${stats.active}',
                  label: 'Active now',
                ),
              ),
            ],
          ),
          const Divider(height: 26),
          Row(
            children: [
              Expanded(
                child: _StatTile(
                  icon: Icons.today_rounded,
                  color: AppColors.warning,
                  value: '${stats.deliveredToday}',
                  label: 'Today',
                ),
              ),
              Expanded(
                child: _StatTile(
                  icon: Icons.timer_outlined,
                  color: AppColors.forest,
                  value: formatDurationShort(stats.averageDeliveryTime),
                  label: 'Avg delivery',
                ),
              ),
            ],
          ),
          const Divider(height: 26),
          Row(
            children: [
              Expanded(
                child: _StatTile(
                  icon: Icons.route_rounded,
                  color: AppColors.leaf,
                  value: formatDistance(stats.distanceKm),
                  label: 'Distance covered',
                ),
              ),
              Expanded(
                child: _StatTile(
                  icon: Icons.payments_outlined,
                  color: AppColors.forest,
                  value: formatMoney(stats.grossDeliveryFees),
                  label: 'Gross fees',
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Text(
            stats.isEmpty
                ? 'Complete your first delivery to start building your stats.'
                : 'Gross fees are customer delivery fees on completed orders, '
                      'not a payout or earnings amount.',
            style: textTheme.bodySmall?.copyWith(
              fontSize: 11,
              height: 1.35,
              color: AppColors.textSecondary,
            ),
          ),
        ],
      ),
    );
  }
}

class _StatTile extends StatelessWidget {
  const _StatTile({
    required this.icon,
    required this.color,
    required this.value,
    required this.label,
  });

  final IconData icon;
  final Color color;
  final String value;
  final String label;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          width: 34,
          height: 34,
          decoration: BoxDecoration(
            color: color.withValues(alpha: 0.12),
            shape: BoxShape.circle,
          ),
          child: Icon(icon, size: 17, color: color),
        ),
        const SizedBox(width: 9),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: Text(
                  value,
                  maxLines: 1,
                  style: textTheme.titleMedium?.copyWith(
                    fontSize: 17,
                    fontWeight: FontWeight.w700,
                    color: AppColors.charcoal,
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
                  height: 1.25,
                  color: AppColors.textSecondary,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _RiderDetailsCard extends StatelessWidget {
  const _RiderDetailsCard({required this.application});

  final RiderApplication application;

  @override
  Widget build(BuildContext context) {
    final rows = <_ProfileDetailRow>[
      _ProfileDetailRow(
        icon: Icons.phone_iphone_rounded,
        label: 'Phone',
        value: application.phone.trim().isEmpty
            ? 'Not added'
            : application.phone.trim(),
      ),
      _ProfileDetailRow(
        icon: Icons.two_wheeler_rounded,
        label: 'Vehicle',
        value: application.vehicleNumber.trim().isEmpty
            ? 'Not added'
            : application.vehicleNumber.trim(),
      ),
      _ProfileDetailRow(
        icon: Icons.badge_outlined,
        label: 'License',
        value: application.licenseNumber.trim().isEmpty
            ? 'Not added'
            : application.licenseNumber.trim(),
      ),
      _ProfileDetailRow(
        icon: Icons.credit_card_rounded,
        label: 'CNIC',
        value: _maskCnic(application.cnic),
      ),
      _ProfileDetailRow(
        icon: Icons.event_available_rounded,
        label: 'Rider since',
        value: application.createdAt == null
            ? 'Not available'
            : formatDateTime(application.createdAt!),
      ),
      _ProfileDetailRow(
        icon: Icons.verified_outlined,
        label: 'Approved',
        value: application.reviewedAt == null
            ? 'Not available'
            : formatDateTime(application.reviewedAt!),
      ),
    ];

    return AppCard(
      padding: EdgeInsets.zero,
      child: Column(
        children: [
          for (var i = 0; i < rows.length; i++) ...[
            rows[i],
            if (i != rows.length - 1)
              const Divider(height: 1, indent: 14, endIndent: 14),
          ],
        ],
      ),
    );
  }

  static String _maskCnic(String value) {
    final digits = value.replaceAll(RegExp(r'\D'), '');
    if (digits.isEmpty) {
      return 'Not available';
    }
    if (digits.length <= 4) {
      return digits;
    }
    return '••••••••••••${digits.substring(digits.length - 4)}';
  }
}

class _ProfileDetailRow extends StatelessWidget {
  const _ProfileDetailRow({
    required this.icon,
    required this.label,
    required this.value,
  });

  final IconData icon;
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.only(top: 1),
            child: Icon(icon, size: 18, color: AppColors.leaf),
          ),
          const SizedBox(width: 10),
          Expanded(
            flex: 2,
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
            flex: 3,
            child: Text(
              value,
              textAlign: TextAlign.right,
              style: textTheme.bodySmall?.copyWith(
                fontSize: 12.5,
                fontWeight: FontWeight.w600,
                color: AppColors.charcoal,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _RiderAccountCard extends StatelessWidget {
  const _RiderAccountCard({required this.onLogout});

  final Future<void> Function() onLogout;

  @override
  Widget build(BuildContext context) {
    return AppCard(
      padding: EdgeInsets.zero,
      child: Column(
        children: [
          _AccountActionRow(
            icon: Icons.lock_reset_rounded,
            label: 'Change password',
            subtitle: 'Update the password for your rider account',
            onTap: () {
              Navigator.of(context).pushNamed(AppRoutes.changePassword);
            },
          ),
          const Divider(height: 1, indent: 14, endIndent: 14),
          _AccountActionRow(
            icon: Icons.logout_rounded,
            label: 'Log out',
            subtitle: 'Sign out on this device',
            danger: true,
            onTap: () {
              onLogout();
            },
          ),
        ],
      ),
    );
  }
}

class _AccountActionRow extends StatelessWidget {
  const _AccountActionRow({
    required this.icon,
    required this.label,
    required this.subtitle,
    required this.onTap,
    this.danger = false,
  });

  final IconData icon;
  final String label;
  final String subtitle;
  final VoidCallback onTap;
  final bool danger;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final accent = danger ? AppColors.error : AppColors.forest;
    final background = danger ? AppColors.errorSoft : AppColors.mint;
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
        child: Row(
          children: [
            Container(
              width: 38,
              height: 38,
              decoration: BoxDecoration(
                color: background,
                shape: BoxShape.circle,
              ),
              child: Icon(icon, size: 19, color: accent),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    label,
                    style: textTheme.titleSmall?.copyWith(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w600,
                      color: danger ? AppColors.error : AppColors.charcoal,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    subtitle,
                    style: textTheme.bodySmall?.copyWith(
                      fontSize: 12,
                      height: 1.3,
                      color: AppColors.textSecondary,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 6),
            const Icon(
              Icons.chevron_right_rounded,
              size: 20,
              color: AppColors.textHint,
            ),
          ],
        ),
      ),
    );
  }
}
