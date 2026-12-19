import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' show ImageFilter;

import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';

import '../../app_routes.dart';
import '../../models/user_profile.dart';
import '../../providers/auth_provider.dart';
import '../../providers/cart_provider.dart';
import '../../services/notification_service.dart';
import '../../theme/app_colors.dart';
import '../../theme/layout_metrics.dart';
import '../../widgets/bump_badge.dart';
import 'cart_tab.dart';
import 'home_tab.dart';
import 'orders_tab.dart';
import 'profile_tab.dart';
import 'shop_tab.dart';
import 'support_tab.dart';

/// Root customer experience with the five-tab bottom navigation:
/// Home · Orders · Cart · Support · Profile.
///
/// Horizontal swipes across the main pages stay in sync with the floating
/// navigation pill. The dedicated Shop page is an overlay page inside the
/// shell (index [shopPage]) so its floating cart bar can use the full screen
/// while the bottom navigation is hidden. It can be reached from Home, the
/// Orders/Cart empty states and the legacy `/store` routes.
class CustomerShell extends StatefulWidget {
  const CustomerShell({super.key, this.initialIndex = 0});

  final int initialIndex;

  static const int homeTab = 0;
  static const int ordersTab = 1;
  static const int cartTab = 2;
  static const int supportTab = 3;
  static const int profileTab = 4;
  static const int shopPage = 5;

  static final ValueNotifier<int> _tabRequestCounter = ValueNotifier<int>(0);
  static int _requestedTab = 0;

  /// Asks any mounted [CustomerShell] to switch to [index]. Used by screens
  /// such as order success that return to the root shell.
  static void requestTab(int index) {
    _requestedTab = index.clamp(homeTab, shopPage);
    _tabRequestCounter.value++;
  }

  @override
  State<CustomerShell> createState() => _CustomerShellState();
}

class _CustomerShellState extends State<CustomerShell>
    with WidgetsBindingObserver {
  late int _index;
  late final PageController _pageController;
  int? _programmaticTargetPage;
  int? _previewTab;
  double? _dragOriginPage;
  final TextEditingController _shopSearchController = TextEditingController();
  final FocusNode _shopSearchFocus = FocusNode();
  String _shopCategory = 'All';

  UserProfile? _profile;
  bool _profileLoading = true;
  String? _profileError;
  int _profileRequestId = 0;
  int _lastTabRequest = 0;
  NotificationService? _notifications;
  StreamSubscription<String>? _orderOpenSubscription;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _index = widget.initialIndex.clamp(
      CustomerShell.homeTab,
      CustomerShell.shopPage,
    );
    _pageController = PageController(
      initialPage: _index == CustomerShell.shopPage
          ? CustomerShell.homeTab
          : _index,
    );
    _lastTabRequest = CustomerShell._tabRequestCounter.value;
    CustomerShell._tabRequestCounter.addListener(_handleTabRequest);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        _loadProfile();
        _syncNotifications();
      }
    });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final service = _notificationService();
    if (identical(service, _notifications)) {
      return;
    }
    _orderOpenSubscription?.cancel();
    _notifications = service;
    if (service == null) {
      return;
    }
    _orderOpenSubscription = service.orderOpenRequests.listen(
      _handleOrderOpenRequest,
    );
    // A tap that launched the app may have arrived before this listener was
    // attached; consume it once and jump to the Orders tab.
    final pending = service.takePendingOrderOpen();
    if (pending != null) {
      _handleOrderOpenRequest(pending);
    }
  }

  /// Jumps back to the root shell's Orders tab when a notification is tapped.
  void _handleOrderOpenRequest(String orderId) {
    final id = orderId.trim();
    if (id.isEmpty || !mounted) {
      return;
    }
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) {
        return;
      }
      Navigator.of(context).popUntil((route) => route.isFirst);
      _selectTab(CustomerShell.ordersTab);
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(content: Text('Showing your order $id in My orders.')),
        );
    });
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _syncNotifications(askIfNeeded: false);
    }
  }

  NotificationService? _notificationService() {
    try {
      return context.read<NotificationService>();
    } catch (_) {
      return null;
    }
  }

  Future<void> _syncNotifications({bool askIfNeeded = true}) async {
    final service = _notificationService();
    final uid = context.read<AuthProvider>().user?.uid;
    if (service == null || uid == null) {
      return;
    }
    await service.enableForCustomer(uid, askIfNeeded: askIfNeeded);
  }

  Future<void> _refreshNotificationPermission() async {
    final service = _notificationService();
    if (service == null) {
      return;
    }
    await service.refreshPermissionState();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _orderOpenSubscription?.cancel();
    CustomerShell._tabRequestCounter.removeListener(_handleTabRequest);
    _pageController.dispose();
    _shopSearchController.dispose();
    _shopSearchFocus.dispose();
    super.dispose();
  }

  void _handleTabRequest() {
    final seq = CustomerShell._tabRequestCounter.value;
    if (!mounted || seq == _lastTabRequest) {
      return;
    }
    _lastTabRequest = seq;
    _selectTab(CustomerShell._requestedTab);
  }

  /// Fetches the user profile while ignoring stale responses from older calls.
  Future<void> _loadProfile({bool showLoading = true}) async {
    final auth = context.read<AuthProvider>();
    final requestId = ++_profileRequestId;
    if (showLoading && mounted) {
      setState(() {
        _profileLoading = true;
        _profileError = null;
      });
    }
    try {
      final profile = await auth.fetchProfile();
      if (!mounted || requestId != _profileRequestId) {
        return;
      }
      setState(() {
        _profile = profile;
        _profileLoading = false;
        _profileError = null;
      });
    } catch (_) {
      if (!mounted || requestId != _profileRequestId) {
        return;
      }
      setState(() {
        _profileLoading = false;
        _profileError = 'Could not load your profile details.';
      });
    }
  }

  void _applyMainTab(int page, {bool dismissFocus = false}) {
    final tab = page.clamp(CustomerShell.homeTab, CustomerShell.profileTab);
    if (tab == _index) {
      return;
    }
    if (dismissFocus) {
      FocusScope.of(context).unfocus();
    }
    if (tab == CustomerShell.profileTab) {
      unawaited(_refreshNotificationPermission());
    }
    setState(() => _index = tab);
  }

  void _handlePageChanged(int page) {
    if (_programmaticTargetPage != null || _index == CustomerShell.shopPage) {
      return;
    }
    _applyMainTab(page, dismissFocus: true);
  }

  void _setPreviewTab(int? tab) {
    if (_previewTab == tab) {
      return;
    }
    setState(() => _previewTab = tab);
  }

  bool _handlePageScroll(ScrollNotification notification) {
    if (notification.depth != 0 ||
        notification.metrics.axis != Axis.horizontal) {
      return false;
    }
    final metrics = notification.metrics;
    if (metrics.viewportDimension <= 0) {
      return false;
    }
    final page = metrics.pixels / metrics.viewportDimension;
    if (notification is ScrollStartNotification) {
      _dragOriginPage = notification.dragDetails != null ? page : null;
      if (notification.dragDetails == null) {
        _setPreviewTab(null);
      }
    } else if (notification is ScrollUpdateNotification) {
      final origin = _dragOriginPage;
      if (origin == null) {
        return false;
      }
      final offset = page - origin;
      if (offset.abs() <= 0.01) {
        _setPreviewTab(null);
        return false;
      }
      final candidate = offset > 0 ? origin.round() + 1 : origin.round() - 1;
      _setPreviewTab(
        candidate == CustomerShell.homeTab ||
                candidate == CustomerShell.profileTab
            ? candidate
            : null,
      );
    } else if (notification is ScrollEndNotification) {
      _dragOriginPage = null;
      _setPreviewTab(null);
    }
    return false;
  }

  Future<void> _animatePageTo(int page) async {
    if (!_pageController.hasClients) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && _index == page && _pageController.hasClients) {
          _pageController.jumpToPage(page);
        }
      });
      return;
    }
    _programmaticTargetPage = page;
    try {
      await _pageController.animateToPage(
        page,
        duration: const Duration(milliseconds: 320),
        curve: Curves.easeOutCubic,
      );
    } finally {
      if (_programmaticTargetPage == page) {
        _programmaticTargetPage = null;
        if (mounted && _index != CustomerShell.shopPage) {
          final settled = _pageController.hasClients
              ? _pageController.page?.round()
              : null;
          if (settled != null &&
              settled >= CustomerShell.homeTab &&
              settled <= CustomerShell.profileTab &&
              settled != _index) {
            _applyMainTab(settled);
          }
        }
      }
    }
  }

  /// Switches tabs and keeps the PageView synced with the overlay Shop page.
  void _selectTab(int index) {
    final target = index.clamp(CustomerShell.homeTab, CustomerShell.shopPage);
    if (target == _index) {
      return;
    }
    final wasShop = _index == CustomerShell.shopPage;
    FocusScope.of(context).unfocus();
    if (target == CustomerShell.profileTab) {
      unawaited(_refreshNotificationPermission());
    }
    if (target == CustomerShell.shopPage) {
      setState(() => _index = target);
      return;
    }
    if (wasShop) {
      setState(() => _index = target);
      if (_pageController.hasClients) {
        _pageController.jumpToPage(target);
      } else {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted && _index == target && _pageController.hasClients) {
            _pageController.jumpToPage(target);
          }
        });
      }
      return;
    }
    setState(() => _index = target);
    unawaited(_animatePageTo(target));
  }

  void _openShop({String? category, bool focusSearch = false}) {
    setState(() {
      if (category != null) {
        _shopCategory = category;
      }
      _index = CustomerShell.shopPage;
    });
    if (focusSearch) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) {
          _shopSearchFocus.requestFocus();
        }
      });
    } else {
      FocusScope.of(context).unfocus();
    }
  }

  Future<void> _openCheckout() async {
    final cart = context.read<CartProvider>();
    if (cart.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Your cart is empty. Add items before checking out.'),
        ),
      );
      return;
    }
    await Navigator.of(context).pushNamed(AppRoutes.checkout);
    if (!mounted) {
      return;
    }
    // Checkout saves the map-selected delivery address; refresh so Home's
    // "Deliver to" label reflects it as soon as the route returns.
    unawaited(_loadProfile(showLoading: false));
  }

  Widget _buildTab(int index) {
    switch (index) {
      case CustomerShell.homeTab:
        return HomeTab(
          profile: _profile,
          profileLoading: _profileLoading,
          onSearchTap: () => _openShop(focusSearch: true),
          onOpenShop: () => _openShop(),
          onOpenCategory: (category) => _openShop(category: category),
          onOpenOrders: () => _selectTab(CustomerShell.ordersTab),
          onOpenProfile: () => _selectTab(CustomerShell.profileTab),
        );
      case CustomerShell.ordersTab:
        return OrdersTab(onBrowseShop: () => _openShop());
      case CustomerShell.cartTab:
        return CartTab(
          onBrowseShop: () => _openShop(),
          onCheckout: _openCheckout,
        );
      case CustomerShell.supportTab:
        return const SupportTab();
      case CustomerShell.profileTab:
        return ProfileTab(
          profile: _profile,
          loading: _profileLoading,
          error: _profileError,
          notifications: _notificationService(),
          onReload: _loadProfile,
          onProfileUpdated: () => _loadProfile(showLoading: false),
        );
      default:
        return ShopTab(
          searchController: _shopSearchController,
          searchFocusNode: _shopSearchFocus,
          selectedCategory: _shopCategory,
          onCategoryChanged: (category) {
            setState(() => _shopCategory = category);
          },
          onOpenCart: () => _selectTab(CustomerShell.cartTab),
          onCheckout: _openCheckout,
          onBack: () => _selectTab(CustomerShell.homeTab),
        );
    }
  }

  @override
  Widget build(BuildContext context) {
    final isShop = _index == CustomerShell.shopPage;
    return PopScope(
      canPop: _index == CustomerShell.homeTab,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && _index != CustomerShell.homeTab) {
          _selectTab(CustomerShell.homeTab);
        }
      },
      child: Scaffold(
        backgroundColor: AppColors.background,
        extendBody: !isShop,
        body: IndexedStack(
          index: _index == CustomerShell.shopPage ? 1 : 0,
          children: [
            NotificationListener<ScrollNotification>(
              onNotification: _handlePageScroll,
              child: PageView(
                controller: _pageController,
                physics: const BouncingScrollPhysics(),
                onPageChanged: _handlePageChanged,
                children: [
                  for (
                    var i = CustomerShell.homeTab;
                    i <= CustomerShell.profileTab;
                    i++
                  )
                    _KeepAliveTab(
                      key: ValueKey<int>(i),
                      child: HeroMode(
                        enabled: _index == i,
                        child: TickerMode(
                          enabled: _index == i || _previewTab == i,
                          child: _buildTab(i),
                        ),
                      ),
                    ),
                ],
              ),
            ),
            HeroMode(
              enabled: _index == CustomerShell.shopPage,
              child: TickerMode(
                enabled: _index == CustomerShell.shopPage,
                child: _buildTab(CustomerShell.shopPage),
              ),
            ),
          ],
        ),
        bottomNavigationBar: isShop
            ? null
            : _CustomerBottomNav(index: _index, onSelect: _selectTab),
      ),
    );
  }
}

class _KeepAliveTab extends StatefulWidget {
  const _KeepAliveTab({super.key, required this.child});

  final Widget child;

  @override
  State<_KeepAliveTab> createState() => _KeepAliveTabState();
}

class _KeepAliveTabState extends State<_KeepAliveTab>
    with AutomaticKeepAliveClientMixin {
  @override
  bool get wantKeepAlive => true;

  @override
  Widget build(BuildContext context) {
    super.build(context);
    return widget.child;
  }
}

class _NavDestination {
  const _NavDestination({
    required this.label,
    required this.icon,
    required this.activeIcon,
    this.isCart = false,
  });

  final String label;
  final IconData icon;
  final IconData activeIcon;
  final bool isCart;
}

const List<_NavDestination> _destinations = [
  _NavDestination(
    label: 'Home',
    icon: Icons.home_outlined,
    activeIcon: Icons.home_rounded,
  ),
  _NavDestination(
    label: 'Orders',
    icon: Icons.receipt_long_outlined,
    activeIcon: Icons.receipt_long_rounded,
  ),
  _NavDestination(
    label: 'Cart',
    icon: Icons.shopping_bag_outlined,
    activeIcon: Icons.shopping_bag_rounded,
    isCart: true,
  ),
  _NavDestination(
    label: 'Support',
    icon: Icons.support_agent_outlined,
    activeIcon: Icons.support_agent_rounded,
  ),
  _NavDestination(
    label: 'Profile',
    icon: Icons.person_outline_rounded,
    activeIcon: Icons.person_rounded,
  ),
];

class _CustomerBottomNav extends StatefulWidget {
  const _CustomerBottomNav({required this.index, required this.onSelect});

  final int index;
  final ValueChanged<int> onSelect;

  @override
  State<_CustomerBottomNav> createState() => _CustomerBottomNavState();
}

class _CustomerBottomNavState extends State<_CustomerBottomNav>
    with SingleTickerProviderStateMixin {
  static const double _knobWidth = 44;
  static const double _knobHeight = 34;
  static const Duration _knobDuration = Duration(milliseconds: 320);

  late final AnimationController _knobController;
  int _fromIndex = 0;
  int _toIndex = 0;

  bool _showsKnob(int index) => index >= 0 && index < _destinations.length;

  int _tabIndex(int index) =>
      _showsKnob(index) ? index : _destinations.length - 1;

  @override
  void initState() {
    super.initState();
    final tab = _tabIndex(widget.index);
    _fromIndex = tab;
    _toIndex = tab;
    _knobController = AnimationController(
      vsync: this,
      duration: _knobDuration,
      value: 1,
    );
  }

  @override
  void didUpdateWidget(covariant _CustomerBottomNav oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.index == widget.index) {
      return;
    }
    final oldShowsKnob = _showsKnob(oldWidget.index);
    final newShowsKnob = _showsKnob(widget.index);
    if (!newShowsKnob) {
      _knobController.stop();
      return;
    }
    final oldTab = _tabIndex(oldWidget.index);
    final newTab = _tabIndex(widget.index);
    if (!oldShowsKnob) {
      _fromIndex = newTab;
      _toIndex = newTab;
      _knobController.value = 1;
      return;
    }
    if (oldTab != newTab) {
      _fromIndex = oldTab;
      _toIndex = newTab;
      _knobController.forward(from: 0);
    }
  }

  @override
  void dispose() {
    _knobController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final cart = context.watch<CartProvider>();
    final showKnob = _showsKnob(widget.index);
    return Padding(
      padding: EdgeInsets.only(
        left: 16,
        right: 16,
        bottom: MediaQuery.paddingOf(context).bottom + kFloatingNavBottomGap,
      ),
      child: Container(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(34),
          boxShadow: [
            BoxShadow(
              color: AppColors.forestDark.withValues(alpha: 0.2),
              blurRadius: 24,
              offset: const Offset(0, 10),
            ),
            BoxShadow(
              color: Colors.white.withValues(alpha: 0.65),
              blurRadius: 2,
              offset: const Offset(0, -1),
            ),
          ],
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(34),
          child: BackdropFilter(
            filter: ImageFilter.blur(sigmaX: 18, sigmaY: 18),
            child: Container(
              key: const ValueKey('customer-nav-pill'),
              height: kFloatingNavHeight,
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [
                    Colors.white.withValues(alpha: 0.86),
                    const Color(0xFFEAF5E2).withValues(alpha: 0.72),
                    Colors.white.withValues(alpha: 0.78),
                  ],
                ),
                borderRadius: BorderRadius.circular(34),
                border: Border.all(
                  color: Colors.white.withValues(alpha: 0.85),
                  width: 1.1,
                ),
              ),
              child: LayoutBuilder(
                builder: (context, constraints) {
                  final tabWidth = constraints.maxWidth / _destinations.length;
                  return Stack(
                    fit: StackFit.expand,
                    clipBehavior: Clip.none,
                    children: [
                      if (showKnob)
                        AnimatedBuilder(
                          animation: _knobController,
                          builder: (context, _) {
                            final raw = _knobController.value;
                            final eased = Curves.easeOutCubic.transform(raw);
                            final centerX =
                                (_fromIndex +
                                    (_toIndex - _fromIndex) * eased +
                                    0.5) *
                                tabWidth;
                            final deform = math.sin(math.pi * raw);
                            final scaleX = 1 + 0.24 * deform;
                            final scaleY = 1 - 0.18 * deform;
                            return Positioned(
                              left: centerX - _knobWidth / 2,
                              top: (kFloatingNavHeight - _knobHeight) / 2 - 7,
                              width: _knobWidth,
                              height: _knobHeight,
                              child: IgnorePointer(
                                child: Transform(
                                  alignment: Alignment.center,
                                  transform: Matrix4.diagonal3Values(
                                    scaleX,
                                    scaleY,
                                    1,
                                  ),
                                  child: DecoratedBox(
                                    decoration: BoxDecoration(
                                      gradient: AppColors.ctaGradient,
                                      borderRadius: BorderRadius.circular(17),
                                      boxShadow: [
                                        BoxShadow(
                                          color: AppColors.leaf.withValues(
                                            alpha: 0.32,
                                          ),
                                          blurRadius: 12,
                                          offset: const Offset(0, 4),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              ),
                            );
                          },
                        ),
                      Row(
                        children: [
                          for (var i = 0; i < _destinations.length; i++)
                            Expanded(
                              child: _NavItem(
                                destination: _destinations[i],
                                selected: widget.index == i,
                                cartCount: cart.itemCount,
                                onTap: () => widget.onSelect(i),
                              ),
                            ),
                        ],
                      ),
                    ],
                  );
                },
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _NavItem extends StatelessWidget {
  const _NavItem({
    required this.destination,
    required this.selected,
    required this.cartCount,
    required this.onTap,
  });

  final _NavDestination destination;
  final bool selected;
  final int cartCount;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final iconColor = selected ? Colors.white : AppColors.textSecondary;
    Widget icon = Icon(
      selected ? destination.activeIcon : destination.icon,
      size: 21,
      color: iconColor,
    );

    if (destination.isCart) {
      icon = Stack(
        clipBehavior: Clip.none,
        children: [
          icon,
          if (cartCount > 0)
            Positioned(
              top: -7,
              right: -12,
              child: BumpBadge(
                count: cartCount,
                backgroundColor: AppColors.limeBright,
                foregroundColor: AppColors.forestDark,
                borderColor: selected ? AppColors.forest : Colors.white,
                minWidth: 18,
                height: 18,
                fontSize: 10,
              ),
            ),
        ],
      );
    }

    return Semantics(
      button: true,
      selected: selected,
      label: destination.label,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(22),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            mainAxisSize: MainAxisSize.min,
            children: [
              SizedBox(height: 34, child: Center(child: icon)),
              const SizedBox(height: 1),
              AnimatedDefaultTextStyle(
                duration: const Duration(milliseconds: 200),
                curve: Curves.easeOutCubic,
                style: GoogleFonts.inter(
                  fontSize: 10.5,
                  fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
                  color: selected ? AppColors.forest : AppColors.textSecondary,
                ),
                child: Text(
                  destination.label,
                  maxLines: 1,
                  overflow: TextOverflow.visible,
                  softWrap: false,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
