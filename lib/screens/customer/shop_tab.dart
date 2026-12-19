import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';

import '../../models/product.dart';
import '../../providers/cart_provider.dart';
import '../../providers/catalog_provider.dart';
import '../../theme/app_colors.dart';
import '../../widgets/floating_cart_bar.dart';
import '../../widgets/product_card.dart';
import '../../widgets/quick_cart_sheet.dart';
import '../../widgets/skeletons.dart';
import '../../widgets/state_views.dart';

/// Fixed content height of the pinned Shop header below the status bar.
const double _kShopHeaderBodyHeight = 150;

/// Gap between the Shop floating cart bar and the bottom safe area.
const double _kShopFloatingBarBottomGap = 12;

/// Dedicated Shop page: search, category chips, full product grid and the
/// floating cart bar that opens the quick cart sheet.
class ShopTab extends StatefulWidget {
  const ShopTab({
    super.key,
    required this.searchController,
    required this.searchFocusNode,
    required this.selectedCategory,
    required this.onCategoryChanged,
    required this.onOpenCart,
    required this.onCheckout,
    this.onBack,
  });

  final TextEditingController searchController;
  final FocusNode searchFocusNode;
  final String selectedCategory;
  final ValueChanged<String> onCategoryChanged;
  final VoidCallback onOpenCart;
  final VoidCallback onCheckout;
  final VoidCallback? onBack;

  @override
  State<ShopTab> createState() => _ShopTabState();
}

class _ShopTabState extends State<ShopTab> {
  void _onSearchChanged() {
    if (mounted) {
      setState(() {});
    }
  }

  @override
  void initState() {
    super.initState();
    widget.searchController.addListener(_onSearchChanged);
  }

  @override
  void didUpdateWidget(covariant ShopTab oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.searchController != widget.searchController) {
      oldWidget.searchController.removeListener(_onSearchChanged);
      widget.searchController.addListener(_onSearchChanged);
    }
  }

  @override
  void dispose() {
    widget.searchController.removeListener(_onSearchChanged);
    super.dispose();
  }

  void _clearFilters() {
    widget.searchController.clear();
    widget.onCategoryChanged('All');
    if (mounted) {
      setState(() {});
    }
  }

  @override
  Widget build(BuildContext context) {
    final catalog = context.watch<CatalogProvider>();
    final cart = context.watch<CartProvider>();
    final products = catalog.products;

    final categories = <String>[];
    for (final product in products) {
      final category = product.category.trim();
      if (category.isNotEmpty && !categories.contains(category)) {
        categories.add(category);
      }
    }
    final selected = widget.selectedCategory;
    final bottomInset = MediaQuery.viewPaddingOf(context).bottom;
    final headerExtent =
        MediaQuery.paddingOf(context).top + _kShopHeaderBodyHeight;
    final chips = <String>[
      'All',
      if (selected != 'All' && !categories.contains(selected)) selected,
      ...categories,
    ];

    final query = widget.searchController.text.trim().toLowerCase();
    final filtered = products.where((product) {
      final matchesCategory =
          selected == 'All' ||
          product.category.toLowerCase() == selected.toLowerCase();
      if (!matchesCategory) {
        return false;
      }
      if (query.isEmpty) {
        return true;
      }
      return product.name.toLowerCase().contains(query) ||
          product.category.toLowerCase().contains(query);
    }).toList();

    return ColoredBox(
      color: AppColors.background,
      child: Stack(
        children: [
          CustomScrollView(
            key: const ValueKey('shop-scroll'),
            physics: const BouncingScrollPhysics(),
            slivers: [
              SliverPersistentHeader(
                pinned: true,
                delegate: _ShopHeaderDelegate(
                  extent: headerExtent,
                  searchController: widget.searchController,
                  searchFocusNode: widget.searchFocusNode,
                  onBack: widget.onBack,
                  hasText: widget.searchController.text.isNotEmpty,
                ),
              ),
              SliverToBoxAdapter(
                child: SizedBox(
                  height: 52,
                  child: ListView.separated(
                    scrollDirection: Axis.horizontal,
                    padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
                    itemCount: chips.length,
                    separatorBuilder: (_, _) => const SizedBox(width: 8),
                    itemBuilder: (context, index) {
                      final label = chips[index];
                      return _CategoryChip(
                        label: label,
                        selected: label == selected,
                        onTap: () {
                          if (label != selected) {
                            widget.onCategoryChanged(label);
                          }
                        },
                      );
                    },
                  ),
                ),
              ),
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(16, 18, 16, 10),
                sliver: SliverToBoxAdapter(
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          selected == 'All' ? 'All products' : selected,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: GoogleFonts.poppins(
                            fontSize: 17,
                            fontWeight: FontWeight.w600,
                            color: AppColors.charcoal,
                          ),
                        ),
                      ),
                      if (catalog.isLoading && products.isEmpty)
                        Text(
                          'Loading...',
                          style: GoogleFonts.inter(
                            fontSize: 12,
                            color: AppColors.textSecondary,
                          ),
                        )
                      else
                        Text(
                          '${filtered.length} ${filtered.length == 1 ? 'product' : 'products'}',
                          style: GoogleFonts.inter(
                            fontSize: 12,
                            fontWeight: FontWeight.w500,
                            color: AppColors.textSecondary,
                          ),
                        ),
                    ],
                  ),
                ),
              ),
              ..._buildProductSlivers(
                context,
                catalog: catalog,
                filtered: filtered,
                hasQueryOrFilter: query.isNotEmpty || selected != 'All',
              ),
              SliverToBoxAdapter(
                child: SizedBox(
                  height: bottomInset + (cart.isEmpty ? 24 : 104),
                ),
              ),
            ],
          ),
          Positioned(
            left: 16,
            right: 16,
            bottom: bottomInset + _kShopFloatingBarBottomGap,
            child: AnimatedSwitcher(
              duration: const Duration(milliseconds: 240),
              transitionBuilder: (child, animation) {
                return FadeTransition(
                  opacity: animation,
                  child: SlideTransition(
                    position: Tween<Offset>(
                      begin: const Offset(0, 0.35),
                      end: Offset.zero,
                    ).animate(animation),
                    child: child,
                  ),
                );
              },
              child: cart.isEmpty
                  ? const SizedBox.shrink(key: ValueKey('cart-bar-empty'))
                  : FloatingCartBar(
                      key: const ValueKey('cart-bar'),
                      onTap: () => showQuickCartSheet(
                        context,
                        onOpenCart: widget.onOpenCart,
                        onCheckout: widget.onCheckout,
                      ),
                    ),
            ),
          ),
        ],
      ),
    );
  }

  List<Widget> _buildProductSlivers(
    BuildContext context, {
    required CatalogProvider catalog,
    required List<Product> filtered,
    required bool hasQueryOrFilter,
  }) {
    if (catalog.isLoading && catalog.products.isEmpty) {
      return const [
        SliverToBoxAdapter(
          child: Padding(
            padding: EdgeInsets.symmetric(horizontal: 16),
            child: ProductGridSkeleton(itemCount: 6, padding: EdgeInsets.zero),
          ),
        ),
      ];
    }
    if (catalog.errorMessage != null && catalog.products.isEmpty) {
      return [
        SliverFillRemaining(
          hasScrollBody: false,
          child: AppErrorState(
            message: catalog.errorMessage!,
            onRetry: () => context.read<CatalogProvider>().refresh(),
          ),
        ),
      ];
    }
    if (catalog.products.isEmpty) {
      return const [
        SliverFillRemaining(
          hasScrollBody: false,
          child: AppEmptyState(
            emoji: '🛒',
            title: 'The shelves are empty',
            message: 'No products are available right now. Check back soon.',
          ),
        ),
      ];
    }
    if (filtered.isEmpty) {
      return [
        SliverFillRemaining(
          hasScrollBody: false,
          child: AppEmptyState(
            icon: Icons.search_off_rounded,
            title: 'No matches found',
            message: widget.searchController.text.trim().isNotEmpty
                ? 'No products match "${widget.searchController.text.trim()}". Try a different search.'
                : 'No products in ${widget.selectedCategory} yet.',
            actionLabel: hasQueryOrFilter ? 'Clear filters' : null,
            onAction: hasQueryOrFilter ? _clearFilters : null,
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
          delegate: SliverChildBuilderDelegate(
            (context, index) => ProductCard(product: filtered[index]),
            childCount: filtered.length,
          ),
        ),
      ),
    ];
  }
}

class _ShopHeaderDelegate extends SliverPersistentHeaderDelegate {
  const _ShopHeaderDelegate({
    required this.extent,
    required this.searchController,
    required this.searchFocusNode,
    required this.hasText,
    this.onBack,
  });

  final double extent;
  final TextEditingController searchController;
  final FocusNode searchFocusNode;
  final bool hasText;
  final VoidCallback? onBack;

  @override
  double get minExtent => extent;

  @override
  double get maxExtent => extent;

  @override
  Widget build(
    BuildContext context,
    double shrinkOffset,
    bool overlapsContent,
  ) {
    return SizedBox.expand(
      child: _ShopHeader(
        searchController: searchController,
        searchFocusNode: searchFocusNode,
        onBack: onBack,
      ),
    );
  }

  @override
  bool shouldRebuild(covariant _ShopHeaderDelegate oldDelegate) {
    return oldDelegate.extent != extent ||
        oldDelegate.searchController != searchController ||
        oldDelegate.searchFocusNode != searchFocusNode ||
        oldDelegate.hasText != hasText ||
        oldDelegate.onBack != onBack;
  }
}

class _ShopHeader extends StatelessWidget {
  const _ShopHeader({
    required this.searchController,
    required this.searchFocusNode,
    this.onBack,
  });

  final TextEditingController searchController;
  final FocusNode searchFocusNode;
  final VoidCallback? onBack;

  @override
  Widget build(BuildContext context) {
    final hasText = searchController.text.isNotEmpty;
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light.copyWith(
        statusBarColor: Colors.transparent,
      ),
      child: Container(
        key: const ValueKey('shop-header'),
        decoration: const BoxDecoration(
          gradient: AppColors.headerGradient,
          borderRadius: BorderRadius.vertical(bottom: Radius.circular(30)),
          boxShadow: [
            BoxShadow(
              color: Color(0x29206A2A),
              blurRadius: 20,
              offset: Offset(0, 8),
            ),
          ],
        ),
        child: SafeArea(
          bottom: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(18, 12, 18, 20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SizedBox(
                  height: 52,
                  child: Row(
                    children: [
                      if (onBack != null) ...[
                        Material(
                          color: Colors.white.withValues(alpha: 0.14),
                          shape: const CircleBorder(),
                          child: InkWell(
                            onTap: onBack,
                            customBorder: const CircleBorder(),
                            child: const SizedBox(
                              width: 40,
                              height: 40,
                              child: Tooltip(
                                message: 'Back to home',
                                child: Icon(
                                  Icons.arrow_back_rounded,
                                  color: Colors.white,
                                  size: 21,
                                ),
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 10),
                      ],
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Shop',
                              style: GoogleFonts.poppins(
                                fontSize: 25,
                                fontWeight: FontWeight.w700,
                                color: Colors.white,
                                height: 1.15,
                                letterSpacing: -0.3,
                              ),
                            ),
                            const SizedBox(height: 3),
                            Text(
                              'Browse every aisle at Grocery Store',
                              style: GoogleFonts.inter(
                                fontSize: 12.5,
                                fontWeight: FontWeight.w400,
                                color: Colors.white.withValues(alpha: 0.82),
                              ),
                            ),
                          ],
                        ),
                      ),
                      Container(
                        width: 44,
                        height: 44,
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.14),
                          shape: BoxShape.circle,
                        ),
                        child: const Icon(
                          Icons.storefront_rounded,
                          color: AppColors.limeBright,
                          size: 23,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 16),
                Container(
                  height: 50,
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(26),
                  ),
                  child: TextField(
                    controller: searchController,
                    focusNode: searchFocusNode,
                    textInputAction: TextInputAction.search,
                    style: GoogleFonts.inter(
                      fontSize: 14,
                      color: AppColors.charcoal,
                    ),
                    decoration: InputDecoration(
                      hintText: 'Search products...',
                      hintStyle: GoogleFonts.inter(
                        fontSize: 13.5,
                        color: AppColors.textHint,
                      ),
                      filled: false,
                      isDense: true,
                      border: InputBorder.none,
                      enabledBorder: InputBorder.none,
                      focusedBorder: InputBorder.none,
                      contentPadding: const EdgeInsets.symmetric(vertical: 14),
                      prefixIcon: const Icon(
                        Icons.search_rounded,
                        color: AppColors.leaf,
                        size: 22,
                      ),
                      suffixIcon: hasText
                          ? IconButton(
                              tooltip: 'Clear search',
                              icon: const Icon(
                                Icons.close_rounded,
                                size: 19,
                                color: AppColors.textSecondary,
                              ),
                              onPressed: searchController.clear,
                            )
                          : null,
                    ),
                    onSubmitted: (_) => FocusScope.of(context).unfocus(),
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

class _CategoryChip extends StatelessWidget {
  const _CategoryChip({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(22),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
          decoration: BoxDecoration(
            gradient: selected ? AppColors.ctaGradient : null,
            color: selected ? null : Colors.white,
            borderRadius: BorderRadius.circular(22),
            border: Border.all(
              color: selected ? Colors.transparent : AppColors.border,
            ),
            boxShadow: selected
                ? [
                    BoxShadow(
                      color: AppColors.leaf.withValues(alpha: 0.24),
                      blurRadius: 10,
                      offset: const Offset(0, 4),
                    ),
                  ]
                : null,
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (label == 'All') ...[
                Icon(
                  Icons.grid_view_rounded,
                  size: 14,
                  color: selected ? Colors.white : AppColors.forest,
                ),
                const SizedBox(width: 5),
              ],
              Text(
                label,
                style: GoogleFonts.inter(
                  fontSize: 12.5,
                  fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
                  color: selected ? Colors.white : AppColors.charcoal,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
