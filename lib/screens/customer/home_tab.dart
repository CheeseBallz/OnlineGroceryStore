import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';

import '../../models/order.dart';
import '../../models/product.dart';
import '../../models/user_profile.dart';
import '../../providers/auth_provider.dart';
import '../../providers/catalog_provider.dart';
import '../../services/order_service.dart';
import '../../theme/app_colors.dart';
import '../../theme/category_style.dart';
import '../../theme/layout_metrics.dart';
import '../../widgets/app_card.dart';
import '../../widgets/bump_badge.dart';
import '../../widgets/motion.dart';
import '../../widgets/order_details.dart';
import '../../widgets/product_card.dart';
import '../../widgets/skeletons.dart';
import '../../widgets/state_views.dart';
import '../../widgets/tracking_sheet.dart';

/// Height of the pinned compact delivery bar below the status bar.
const double _kHomeStickyBarHeight = 64;

/// Customer home: gradient delivery header, search, live order, promo banner,
/// category shortcuts and a product grid.
class HomeTab extends StatefulWidget {
  const HomeTab({
    super.key,
    required this.profile,
    required this.profileLoading,
    required this.onSearchTap,
    required this.onOpenShop,
    required this.onOpenCategory,
    required this.onOpenOrders,
    required this.onOpenProfile,
  });

  final UserProfile? profile;
  final bool profileLoading;
  final VoidCallback onSearchTap;
  final VoidCallback onOpenShop;
  final ValueChanged<String> onOpenCategory;
  final VoidCallback onOpenOrders;
  final VoidCallback onOpenProfile;

  @override
  State<HomeTab> createState() => _HomeTabState();
}

class _HomeTabState extends State<HomeTab> with SingleTickerProviderStateMixin {
  late final AnimationController _introController;
  final GlobalKey _headerMeasureKey = GlobalKey();
  bool _introStarted = false;
  bool _showStickyHeader = false;
  double _headerHeight = 0;
  String? _uid;
  Stream<List<Order>>? _ordersStream;

  @override
  void initState() {
    super.initState();
    _introController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 860),
      value: 1,
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final active = TickerMode.valuesOf(context).enabled;
    final reduceMotion = prefersReducedMotion(context);
    if (!active) {
      if (reduceMotion && _introController.value < 1) {
        _introController.value = 1;
      }
      return;
    }
    if (!_introStarted) {
      _introStarted = true;
      if (reduceMotion) {
        _introController.value = 1;
      } else {
        _introController.forward(from: 0);
      }
      return;
    }
    if (reduceMotion && _introController.value < 1) {
      _introController.value = 1;
    }
  }

  @override
  void dispose() {
    _introController.dispose();
    super.dispose();
  }

  Order? _firstActive(List<Order>? orders) {
    if (orders == null) {
      return null;
    }
    for (final order in orders) {
      if (order.status == OrderStatuses.pending ||
          order.status == OrderStatuses.assigned) {
        return order;
      }
    }
    return null;
  }

  void _measureHeaderHeight() {
    if (!mounted) {
      return;
    }
    final box =
        _headerMeasureKey.currentContext?.findRenderObject() as RenderBox?;
    final height = box?.size.height ?? 0;
    if (height <= 0 || (height - _headerHeight).abs() < 0.5) {
      return;
    }
    setState(() => _headerHeight = height);
  }

  bool _handleHomeScroll(ScrollNotification notification) {
    if (notification.depth != 0 ||
        notification.metrics.axis != Axis.vertical ||
        _headerHeight <= 0) {
      return false;
    }
    final compactHeight =
        MediaQuery.paddingOf(context).top + _kHomeStickyBarHeight;
    final threshold = _headerHeight > compactHeight
        ? _headerHeight - compactHeight
        : 0.0;
    final shouldShow = notification.metrics.pixels > threshold;
    if (shouldShow != _showStickyHeader) {
      setState(() => _showStickyHeader = shouldShow);
    }
    return false;
  }

  @override
  Widget build(BuildContext context) {
    final uid = context.watch<AuthProvider>().user?.uid;
    if (uid != _uid) {
      _uid = uid;
      _ordersStream = uid == null
          ? null
          : context.read<OrderService>().watchCustomerOrders(uid);
    }
    final catalog = context.watch<CatalogProvider>();
    final stream = _ordersStream;

    if (stream == null) {
      return _buildContent(context, catalog, null);
    }

    return StreamBuilder<List<Order>>(
      stream: stream,
      builder: (context, snapshot) {
        return _buildContent(context, catalog, _firstActive(snapshot.data));
      },
    );
  }

  Widget _buildContent(
    BuildContext context,
    CatalogProvider catalog,
    Order? activeOrder,
  ) {
    final products = catalog.products;
    final categories = <String>[];
    for (final product in products) {
      final category = product.category.trim();
      if (category.isNotEmpty && !categories.contains(category)) {
        categories.add(category);
      }
    }
    final previewProducts = products.take(6).toList();
    WidgetsBinding.instance.addPostFrameCallback((_) => _measureHeaderHeight());

    return ColoredBox(
      color: AppColors.background,
      child: NotificationListener<ScrollNotification>(
        onNotification: _handleHomeScroll,
        child: Stack(
          children: [
            CustomScrollView(
              key: const ValueKey('home-scroll'),
              physics: const BouncingScrollPhysics(),
              slivers: [
                SliverToBoxAdapter(
                  child: MotionReveal(
                    key: const ValueKey('home-motion-header'),
                    animation: _introController,
                    end: 0.26,
                    offset: const Offset(0, 16),
                    child: _HomeHeader(
                      key: _headerMeasureKey,
                      profile: widget.profile,
                      profileLoading: widget.profileLoading,
                      hasActiveOrder: activeOrder != null,
                      onSearchTap: widget.onSearchTap,
                      onOpenOrders: widget.onOpenOrders,
                      onOpenProfile: widget.onOpenProfile,
                    ),
                  ),
                ),
                if (activeOrder != null)
                  SliverToBoxAdapter(
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
                      child: MotionReveal(
                        key: const ValueKey('home-motion-live-order'),
                        animation: _introController,
                        start: 0.08,
                        end: 0.38,
                        offset: const Offset(0, 22),
                        scaleFrom: 0.98,
                        child: _LiveOrderCard(
                          order: activeOrder,
                          onTap: () =>
                              showOrderTrackingSheet(context, activeOrder),
                        ),
                      ),
                    ),
                  ),
                SliverToBoxAdapter(
                  child: Padding(
                    padding: EdgeInsets.fromLTRB(
                      16,
                      activeOrder != null ? 12 : 16,
                      16,
                      0,
                    ),
                    child: MotionReveal(
                      key: const ValueKey('home-motion-promo'),
                      animation: _introController,
                      start: 0.14,
                      end: 0.44,
                      offset: const Offset(0, 22),
                      scaleFrom: 0.98,
                      child: _PromoBanner(onTap: widget.onOpenShop),
                    ),
                  ),
                ),
                if (categories.isNotEmpty) ...[
                  SliverPadding(
                    padding: const EdgeInsets.fromLTRB(16, 22, 16, 10),
                    sliver: SliverToBoxAdapter(
                      child: MotionReveal(
                        key: const ValueKey('home-motion-categories-header'),
                        animation: _introController,
                        start: 0.24,
                        end: 0.50,
                        offset: const Offset(0, 16),
                        child: SectionHeader(
                          title: 'Shop by category',
                          actionLabel: 'See all',
                          onAction: widget.onOpenShop,
                        ),
                      ),
                    ),
                  ),
                  SliverToBoxAdapter(
                    child: SizedBox(
                      height: 62,
                      child: ListView.separated(
                        scrollDirection: Axis.horizontal,
                        padding: const EdgeInsets.symmetric(horizontal: 16),
                        itemCount: categories.length,
                        separatorBuilder: (_, _) => const SizedBox(width: 8),
                        itemBuilder: (context, index) {
                          final category = categories[index];
                          final step = index > 4 ? 4 : index;
                          final start = 0.30 + step * 0.02;
                          return MotionReveal(
                            key: ValueKey('home-motion-category-$index'),
                            animation: _introController,
                            start: start,
                            end: start + 0.28,
                            offset: const Offset(0, 10),
                            scaleFrom: 0.98,
                            curve: Curves.easeOutBack,
                            child: _CategoryTile(
                              category: category,
                              onTap: () => widget.onOpenCategory(category),
                            ),
                          );
                        },
                      ),
                    ),
                  ),
                ],
                SliverPadding(
                  padding: const EdgeInsets.fromLTRB(16, 22, 16, 12),
                  sliver: SliverToBoxAdapter(
                    child: MotionReveal(
                      key: const ValueKey('home-motion-fresh-header'),
                      animation: _introController,
                      start: 0.40,
                      end: 0.66,
                      offset: const Offset(0, 16),
                      child: SectionHeader(
                        title: 'Fresh picks',
                        actionLabel: 'See all',
                        onAction: widget.onOpenShop,
                      ),
                    ),
                  ),
                ),
                ..._buildProductSlivers(context, catalog, previewProducts),
                SliverToBoxAdapter(
                  child: SizedBox(height: customerNavInset(context) + 24),
                ),
              ],
            ),
            Positioned(
              top: 0,
              left: 0,
              right: 0,
              child: IgnorePointer(
                ignoring: !_showStickyHeader,
                child: AnimatedSwitcher(
                  duration: const Duration(milliseconds: 300),
                  switchInCurve: Curves.easeOutCubic,
                  switchOutCurve: Curves.easeInCubic,
                  transitionBuilder: (child, animation) {
                    return FadeTransition(
                      opacity: animation,
                      child: SlideTransition(
                        position: Tween<Offset>(
                          begin: const Offset(0, -1.05),
                          end: Offset.zero,
                        ).animate(animation),
                        child: child,
                      ),
                    );
                  },
                  child: _showStickyHeader
                      ? _HomeStickyHeader(
                          key: const ValueKey('home-sticky-header'),
                          profile: widget.profile,
                          profileLoading: widget.profileLoading,
                          hasActiveOrder: activeOrder != null,
                          onOpenOrders: widget.onOpenOrders,
                          onOpenProfile: widget.onOpenProfile,
                        )
                      : const SizedBox.shrink(
                          key: ValueKey('home-sticky-header-empty'),
                        ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  List<Widget> _buildProductSlivers(
    BuildContext context,
    CatalogProvider catalog,
    List<Product> previewProducts,
  ) {
    if (catalog.isLoading && catalog.products.isEmpty) {
      return [
        SliverToBoxAdapter(
          child: _HomeProductStateReveal(
            animation: _introController,
            child: const ProductGridSkeleton(
              itemCount: 4,
              padding: EdgeInsets.symmetric(horizontal: 16),
            ),
          ),
        ),
      ];
    }
    if (catalog.errorMessage != null && catalog.products.isEmpty) {
      return [
        SliverToBoxAdapter(
          child: _HomeProductStateReveal(
            animation: _introController,
            child: SizedBox(
              height: 300,
              child: AppErrorState(
                message: catalog.errorMessage!,
                onRetry: () => context.read<CatalogProvider>().refresh(),
              ),
            ),
          ),
        ),
      ];
    }
    if (previewProducts.isEmpty) {
      return [
        SliverToBoxAdapter(
          child: _HomeProductStateReveal(
            animation: _introController,
            child: const SizedBox(
              height: 280,
              child: AppEmptyState(
                emoji: '🥕',
                title: 'No products yet',
                message: 'The shelves are being stocked. Check back soon.',
              ),
            ),
          ),
        ),
      ];
    }
    return [
      SliverPadding(
        padding: const EdgeInsets.symmetric(horizontal: 16),
        sliver: SliverGrid(
          gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: 2,
            mainAxisSpacing: 14,
            crossAxisSpacing: 14,
            childAspectRatio: 0.72,
          ),
          delegate: SliverChildBuilderDelegate((context, index) {
            final step = index > 5 ? 5 : index;
            final start = 0.46 + step * 0.035;
            return MotionReveal(
              key: ValueKey('home-motion-product-$index'),
              animation: _introController,
              start: start,
              end: start + 0.30,
              offset: const Offset(0, 20),
              scaleFrom: 0.98,
              curve: Curves.easeOutBack,
              child: ProductCard(product: previewProducts[index]),
            );
          }, childCount: previewProducts.length),
        ),
      ),
    ];
  }
}

class _HomeProductStateReveal extends StatelessWidget {
  const _HomeProductStateReveal({required this.animation, required this.child});

  final Animation<double> animation;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return MotionReveal(
      key: const ValueKey('home-motion-products-state'),
      animation: animation,
      start: 0.46,
      end: 0.76,
      offset: const Offset(0, 20),
      scaleFrom: 0.985,
      child: child,
    );
  }
}

class _HomeHeader extends StatelessWidget {
  const _HomeHeader({
    super.key,
    required this.profile,
    required this.profileLoading,
    required this.hasActiveOrder,
    required this.onSearchTap,
    required this.onOpenOrders,
    required this.onOpenProfile,
  });

  final UserProfile? profile;
  final bool profileLoading;
  final bool hasActiveOrder;
  final VoidCallback onSearchTap;
  final VoidCallback onOpenOrders;
  final VoidCallback onOpenProfile;

  String? get _firstName {
    final name = profile?.name.trim() ?? '';
    if (name.isEmpty) {
      return null;
    }
    return name.split(RegExp(r'\s+')).first;
  }

  @override
  Widget build(BuildContext context) {
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light.copyWith(
        statusBarColor: Colors.transparent,
      ),
      child: Container(
        decoration: const BoxDecoration(
          gradient: AppColors.headerGradient,
          borderRadius: BorderRadius.vertical(bottom: Radius.circular(32)),
          boxShadow: [
            BoxShadow(
              color: Color(0x33206A2A),
              blurRadius: 22,
              offset: Offset(0, 10),
            ),
          ],
        ),
        child: SafeArea(
          bottom: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(18, 10, 18, 20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _HomeDeliveryRow(
                  profile: profile,
                  profileLoading: profileLoading,
                  hasActiveOrder: hasActiveOrder,
                  onOpenProfile: onOpenProfile,
                  onOpenOrders: onOpenOrders,
                ),
                const SizedBox(height: 16),
                Text(
                  _firstName == null ? 'Hello!' : 'Hello, $_firstName',
                  style: GoogleFonts.poppins(
                    fontSize: 24,
                    fontWeight: FontWeight.w700,
                    color: Colors.white,
                    height: 1.15,
                    letterSpacing: -0.3,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  'What can we get for you today?',
                  style: GoogleFonts.inter(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w400,
                    color: Colors.white.withValues(alpha: 0.82),
                  ),
                ),
                const SizedBox(height: 16),
                Material(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(26),
                  child: InkWell(
                    onTap: onSearchTap,
                    borderRadius: BorderRadius.circular(26),
                    child: Container(
                      height: 50,
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      child: Row(
                        children: [
                          const Icon(
                            Icons.search_rounded,
                            color: AppColors.leaf,
                            size: 22,
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              'Search fruits, milk, bread...',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: GoogleFonts.inter(
                                fontSize: 13.5,
                                fontWeight: FontWeight.w400,
                                color: AppColors.textHint,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _HomeDeliveryRow extends StatelessWidget {
  const _HomeDeliveryRow({
    required this.profile,
    required this.profileLoading,
    required this.hasActiveOrder,
    required this.onOpenProfile,
    required this.onOpenOrders,
  });

  final UserProfile? profile;
  final bool profileLoading;
  final bool hasActiveOrder;
  final VoidCallback onOpenProfile;
  final VoidCallback onOpenOrders;

  String get _addressText {
    final address = profile?.address.trim() ?? '';
    if (address.isNotEmpty) {
      return address;
    }
    if (profileLoading && profile == null) {
      return 'Loading your address...';
    }
    return 'Set your delivery address';
  }

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: InkWell(
            onTap: onOpenProfile,
            borderRadius: BorderRadius.circular(16),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 4),
              child: Row(
                children: [
                  Container(
                    width: 38,
                    height: 38,
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.14),
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(
                      Icons.location_on_rounded,
                      color: AppColors.limeBright,
                      size: 20,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Deliver to',
                          style: GoogleFonts.inter(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w500,
                            color: Colors.white.withValues(alpha: 0.78),
                          ),
                        ),
                        const SizedBox(height: 1),
                        Text(
                          _addressText,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: GoogleFonts.poppins(
                            fontSize: 14,
                            fontWeight: FontWeight.w600,
                            color: Colors.white,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const Icon(
                    Icons.keyboard_arrow_down_rounded,
                    color: Colors.white70,
                    size: 20,
                  ),
                ],
              ),
            ),
          ),
        ),
        const SizedBox(width: 8),
        _BellButton(hasActiveOrder: hasActiveOrder, onTap: onOpenOrders),
      ],
    );
  }
}

class _HomeStickyHeader extends StatelessWidget {
  const _HomeStickyHeader({
    super.key,
    required this.profile,
    required this.profileLoading,
    required this.hasActiveOrder,
    required this.onOpenOrders,
    required this.onOpenProfile,
  });

  final UserProfile? profile;
  final bool profileLoading;
  final bool hasActiveOrder;
  final VoidCallback onOpenOrders;
  final VoidCallback onOpenProfile;

  @override
  Widget build(BuildContext context) {
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light.copyWith(
        statusBarColor: Colors.transparent,
      ),
      child: Container(
        width: double.infinity,
        decoration: const BoxDecoration(
          gradient: AppColors.headerGradient,
          borderRadius: BorderRadius.vertical(bottom: Radius.circular(24)),
          boxShadow: [
            BoxShadow(
              color: Color(0x33206A2A),
              blurRadius: 18,
              offset: Offset(0, 8),
            ),
          ],
        ),
        child: SafeArea(
          bottom: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(18, 8, 18, 10),
            child: _HomeDeliveryRow(
              profile: profile,
              profileLoading: profileLoading,
              hasActiveOrder: hasActiveOrder,
              onOpenProfile: onOpenProfile,
              onOpenOrders: onOpenOrders,
            ),
          ),
        ),
      ),
    );
  }
}

class _BellButton extends StatelessWidget {
  const _BellButton({required this.hasActiveOrder, required this.onTap});

  final bool hasActiveOrder;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: 'Orders',
      child: Material(
        color: Colors.white.withValues(alpha: 0.14),
        shape: const CircleBorder(),
        child: InkWell(
          onTap: onTap,
          customBorder: const CircleBorder(),
          child: SizedBox(
            width: 44,
            height: 44,
            child: Stack(
              alignment: Alignment.center,
              clipBehavior: Clip.none,
              children: [
                const Icon(
                  Icons.notifications_none_rounded,
                  color: Colors.white,
                  size: 23,
                ),
                if (hasActiveOrder)
                  const Positioned(top: 10, right: 11, child: RedDot(size: 10)),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _LiveOrderCard extends StatelessWidget {
  const _LiveOrderCard({required this.order, required this.onTap});

  final Order order;
  final VoidCallback onTap;

  String get _subtitle {
    if (order.status == OrderStatuses.assigned) {
      final rider = order.riderName?.trim() ?? '';
      return rider.isNotEmpty
          ? '$rider is on the way with your order.'
          : 'Your rider is on the way.';
    }
    return 'We are finding a rider for your order.';
  }

  @override
  Widget build(BuildContext context) {
    return AppCard(
      onTap: onTap,
      padding: const EdgeInsets.all(14),
      gradient: AppColors.softMintGradient,
      borderColor: AppColors.leaf.withValues(alpha: 0.28),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 46,
            height: 46,
            decoration: const BoxDecoration(
              gradient: AppColors.ctaGradient,
              shape: BoxShape.circle,
            ),
            child: const Icon(
              Icons.delivery_dining_rounded,
              color: Colors.white,
              size: 25,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        order.trackingId,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: GoogleFonts.poppins(
                          fontSize: 14,
                          fontWeight: FontWeight.w600,
                          color: AppColors.charcoal,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    OrderStatusChip(status: order.status),
                  ],
                ),
                const SizedBox(height: 3),
                Text(
                  _subtitle,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: GoogleFonts.inter(
                    fontSize: 12,
                    height: 1.35,
                    color: AppColors.textSecondary,
                  ),
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    const Icon(
                      Icons.radar_rounded,
                      size: 14,
                      color: AppColors.leaf,
                    ),
                    const SizedBox(width: 4),
                    Text(
                      'Tap to track your order',
                      style: GoogleFonts.inter(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w600,
                        color: AppColors.leaf,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _PromoBanner extends StatelessWidget {
  const _PromoBanner({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(26),
        boxShadow: [
          BoxShadow(
            color: AppColors.leaf.withValues(alpha: 0.22),
            blurRadius: 18,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(26),
        clipBehavior: Clip.antiAlias,
        child: Ink(
          decoration: const BoxDecoration(gradient: AppColors.limeGradient),
          child: InkWell(
            onTap: onTap,
            child: SizedBox(
              height: 126,
              child: Stack(
                children: [
                  Positioned(
                    right: -30,
                    top: -46,
                    child: Container(
                      width: 150,
                      height: 150,
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.18),
                        shape: BoxShape.circle,
                      ),
                    ),
                  ),
                  Positioned(
                    right: 24,
                    bottom: -30,
                    child: Container(
                      width: 92,
                      height: 92,
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.16),
                        shape: BoxShape.circle,
                      ),
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(18, 14, 14, 14),
                    child: Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Text(
                                'Fresh picks for every basket',
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: GoogleFonts.poppins(
                                  fontSize: 16.5,
                                  fontWeight: FontWeight.w700,
                                  color: AppColors.forestDark,
                                  height: 1.2,
                                ),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                'Fruits, dairy, pantry and more in one shop.',
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: GoogleFonts.inter(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w500,
                                  color: AppColors.forestDark.withValues(
                                    alpha: 0.82,
                                  ),
                                  height: 1.35,
                                ),
                              ),
                              const SizedBox(height: 8),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 11,
                                  vertical: 6,
                                ),
                                decoration: BoxDecoration(
                                  color: Colors.white,
                                  borderRadius: BorderRadius.circular(18),
                                ),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Text(
                                      'Shop now',
                                      style: GoogleFonts.poppins(
                                        fontSize: 11.5,
                                        fontWeight: FontWeight.w600,
                                        color: AppColors.forestDark,
                                      ),
                                    ),
                                    const SizedBox(width: 2),
                                    const Icon(
                                      Icons.arrow_forward_rounded,
                                      size: 14,
                                      color: AppColors.forestDark,
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 8),
                        Container(
                          width: 72,
                          height: 72,
                          decoration: BoxDecoration(
                            color: Colors.white.withValues(alpha: 0.55),
                            shape: BoxShape.circle,
                          ),
                          alignment: Alignment.center,
                          child: const Text(
                            '🧺',
                            style: TextStyle(fontSize: 36),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _CategoryTile extends StatelessWidget {
  const _CategoryTile({required this.category, required this.onTap});

  final String category;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final style = categoryStyleFor(category);
    return Center(
      child: Container(
        height: 48,
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: AppColors.border),
          boxShadow: const [
            BoxShadow(
              color: Color(0x0F0B1F10),
              blurRadius: 8,
              offset: Offset(0, 3),
            ),
          ],
        ),
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            onTap: onTap,
            borderRadius: BorderRadius.circular(16),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(7, 7, 12, 7),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 32,
                    height: 32,
                    decoration: BoxDecoration(
                      color: style.background,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    alignment: Alignment.center,
                    child: Icon(
                      categoryIconFor(category),
                      size: 18,
                      color: style.foreground,
                    ),
                  ),
                  const SizedBox(width: 8),
                  ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 112),
                    child: Text(
                      category,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: GoogleFonts.inter(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w600,
                        color: AppColors.charcoal,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
