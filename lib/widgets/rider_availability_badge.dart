import 'package:flutter/material.dart';

import '../theme/app_colors.dart';

/// Small availability chip that keeps admin-controlled account status separate
/// from the rider-managed online/offline state.
class RiderAvailabilityBadge extends StatelessWidget {
  const RiderAvailabilityBadge({
    super.key,
    required this.active,
    required this.isOnline,
    this.compact = false,
  });

  final bool active;
  final bool isOnline;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final label = !active ? 'Disabled' : (isOnline ? 'Online' : 'Offline');
    final color = !active
        ? AppColors.textSecondary
        : (isOnline ? AppColors.success : AppColors.textSecondary);
    final background = !active
        ? AppColors.fieldFill
        : (isOnline ? AppColors.successSoft : AppColors.fieldFill);
    final icon = !active
        ? Icons.block_rounded
        : (isOnline ? Icons.wifi_rounded : Icons.wifi_off_rounded);

    return Container(
      padding: EdgeInsets.symmetric(
        horizontal: compact ? 7 : 9,
        vertical: compact ? 3 : 4,
      ),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: color.withValues(alpha: 0.18)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: compact ? 11 : 12, color: color),
          const SizedBox(width: 4),
          Text(
            label,
            style: textTheme.labelSmall?.copyWith(
              fontSize: compact ? 10.5 : 11.5,
              fontWeight: FontWeight.w600,
              color: color,
            ),
          ),
        ],
      ),
    );
  }
}
