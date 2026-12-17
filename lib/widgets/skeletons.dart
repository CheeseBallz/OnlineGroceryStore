import 'package:flutter/material.dart';

import '../theme/app_colors.dart';
import 'app_card.dart';
import 'state_views.dart';

/// Grid of pulsing placeholder product cards.
class ProductGridSkeleton extends StatelessWidget {
  const ProductGridSkeleton({
    super.key,
    this.itemCount = 6,
    this.padding = const EdgeInsets.symmetric(horizontal: 16),
  });

  final int itemCount;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) {
    return GridView.builder(
      padding: padding,
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      itemCount: itemCount,
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 2,
        mainAxisSpacing: 14,
        crossAxisSpacing: 14,
        childAspectRatio: 0.74,
      ),
      itemBuilder: (context, index) => const _ProductSkeletonCard(),
    );
  }
}

class _ProductSkeletonCard extends StatelessWidget {
  const _ProductSkeletonCard();

  @override
  Widget build(BuildContext context) {
    return AppCard(
      padding: const EdgeInsets.all(12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: const [
          Expanded(child: SkeletonBox(height: double.infinity, radius: 18)),
          SizedBox(height: 10),
          SkeletonBox(width: 96, height: 13, radius: 7),
          SizedBox(height: 7),
          SkeletonBox(width: 60, height: 11, radius: 6),
          Spacer(),
          Row(
            children: [
              SkeletonBox(width: 72, height: 15, radius: 7),
              Spacer(),
              SkeletonBox(width: 34, height: 34, radius: 17),
            ],
          ),
        ],
      ),
    );
  }
}

/// Column of pulsing placeholder rows (orders, products, riders...).
class ListSkeleton extends StatelessWidget {
  const ListSkeleton({
    super.key,
    this.itemCount = 4,
    this.itemHeight = 104,
    this.padding = const EdgeInsets.fromLTRB(16, 16, 16, 24),
  });

  final int itemCount;
  final double itemHeight;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) {
    return ListView.separated(
      padding: padding,
      physics: const NeverScrollableScrollPhysics(),
      itemCount: itemCount,
      separatorBuilder: (_, _) => const SizedBox(height: 12),
      itemBuilder: (context, index) => AppCard(
        padding: const EdgeInsets.all(14),
        child: SizedBox(
          height: itemHeight - 28,
          child: Row(
            children: [
              const SkeletonBox(width: 64, height: 64, radius: 18),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: const [
                    SkeletonBox(width: 140, height: 14, radius: 7),
                    SizedBox(height: 9),
                    SkeletonBox(width: 100, height: 11, radius: 6),
                    SizedBox(height: 9),
                    SkeletonBox(width: 70, height: 11, radius: 6),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Skeleton tile row used inside headers while profile loads.
class ProfileHeaderSkeleton extends StatelessWidget {
  const ProfileHeaderSkeleton({super.key});

  @override
  Widget build(BuildContext context) {
    return Row(
      children: const [
        SkeletonBox(width: 44, height: 44, radius: 22),
        SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SkeletonBox(width: 120, height: 12, radius: 6),
              SizedBox(height: 8),
              SkeletonBox(width: 180, height: 10, radius: 5),
            ],
          ),
        ),
      ],
    );
  }
}

/// Simple mint loading card with a centered spinner.
class InlineLoadingCard extends StatelessWidget {
  const InlineLoadingCard({super.key, this.message = 'Loading...'});

  final String message;

  @override
  Widget build(BuildContext context) {
    return AppCard(
      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 22),
      color: AppColors.mintLight,
      shadow: false,
      child: Row(
        children: [
          const SizedBox(
            width: 20,
            height: 20,
            child: CircularProgressIndicator(strokeWidth: 2.4),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              message,
              style: Theme.of(context).textTheme.bodyMedium
                  ?.copyWith(color: AppColors.textSecondary),
            ),
          ),
        ],
      ),
    );
  }
}
