import 'package:flutter/material.dart';

import '../../theme/app_colors.dart';
import '../../widgets/app_card.dart';

/// Prominent online/offline control for the rider panel.
class RiderAvailabilityCard extends StatelessWidget {
  const RiderAvailabilityCard({
    super.key,
    required this.online,
    required this.busy,
    required this.onChanged,
    this.subtitle,
  });

  final bool online;
  final bool busy;
  final ValueChanged<bool>? onChanged;

  /// Optional helper copy replacing the default online/offline status line.
  final String? subtitle;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return AppCard(
      padding: const EdgeInsets.fromLTRB(14, 12, 10, 12),
      gradient: online ? AppColors.softMintGradient : null,
      color: online ? null : AppColors.surface,
      borderColor: online
          ? AppColors.leaf.withValues(alpha: 0.22)
          : AppColors.border,
      shadow: false,
      child: Row(
        children: [
          Container(
            width: 42,
            height: 42,
            decoration: BoxDecoration(
              color: online ? AppColors.mint : AppColors.fieldFill,
              shape: BoxShape.circle,
            ),
            child: Icon(
              online ? Icons.wifi_tethering_rounded : Icons.wifi_off_rounded,
              size: 20,
              color: online ? AppColors.forest : AppColors.textSecondary,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  online ? "You're online" : "You're offline",
                  style: textTheme.titleSmall?.copyWith(
                    fontSize: 14.5,
                    fontWeight: FontWeight.w600,
                    color: AppColors.charcoal,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  subtitle ??
                      (online
                          ? 'New delivery orders are visible in Available.'
                          : 'Go online to see and accept new deliveries.'),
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
          if (busy)
            const Padding(
              padding: EdgeInsets.symmetric(horizontal: 12),
              child: SizedBox(
                width: 22,
                height: 22,
                child: CircularProgressIndicator(strokeWidth: 2.4),
              ),
            )
          else
            Switch(
              value: online,
              activeThumbColor: AppColors.leaf,
              activeTrackColor: AppColors.mint,
              onChanged: onChanged,
            ),
        ],
      ),
    );
  }
}
