import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:onlinegrocerystore/models/admin_analytics.dart';
import 'package:onlinegrocerystore/models/complaint.dart';
import 'package:onlinegrocerystore/models/order.dart';
import 'package:onlinegrocerystore/models/product.dart';
import 'package:onlinegrocerystore/models/role_models.dart';
import 'package:onlinegrocerystore/models/user_profile.dart';
import 'package:onlinegrocerystore/providers/auth_provider.dart';
import 'package:onlinegrocerystore/screens/admin/admin_analytics.dart';
import 'package:onlinegrocerystore/screens/admin/admin_home.dart';
import 'package:onlinegrocerystore/screens/admin/admin_orders.dart';
import 'package:onlinegrocerystore/screens/admin/admin_products.dart';
import 'package:onlinegrocerystore/screens/admin/admin_riders.dart';
import 'package:onlinegrocerystore/services/auth_service.dart';
import 'package:onlinegrocerystore/services/catalog_service.dart';
import 'package:onlinegrocerystore/services/complaint_service.dart';
import 'package:onlinegrocerystore/services/order_service.dart';
import 'package:onlinegrocerystore/services/role_service.dart';
import 'package:onlinegrocerystore/theme/app_theme.dart';
import 'package:onlinegrocerystore/widgets/gradient_button.dart';
import 'package:onlinegrocerystore/widgets/order_details.dart';
import 'package:onlinegrocerystore/widgets/rider_availability_badge.dart';
import 'package:provider/provider.dart';

void main() {
  testWidgets('admin home shows live counts and opens filtered screens', (
    tester,
  ) async {
    _usePhoneSurface(tester);
    final now = DateTime.now();

    final pendingApplication = _rider(
      uid: 'applicant-pending',
      name: 'Ayesha Applicant',
      status: RiderApplicationStatus.pending,
      active: true,
      isOnline: false,
      vehicleNumber: 'APP-1',
    );
    final rejectedApplication = _rider(
      uid: 'applicant-rejected',
      name: 'Rejected Applicant',
      status: RiderApplicationStatus.rejected,
      active: true,
      isOnline: false,
      vehicleNumber: 'REJ-1',
    );
    final approvedRiders = [
      _rider(
        uid: 'r-online',
        name: 'Zara Online',
        isOnline: true,
        vehicleNumber: 'V1',
      ),
      _rider(
        uid: 'r-offline',
        name: 'Bilal Offline',
        isOnline: false,
        vehicleNumber: 'V2',
      ),
      _rider(
        uid: 'r-disabled',
        name: 'Disabled Rider',
        active: false,
        isOnline: true,
        vehicleNumber: 'V3',
      ),
    ];
    final orders = [
      _order(
        id: 'order-unassigned',
        trackingId: 'TRK-UNASSIGNED',
        status: OrderStatuses.pending,
        uid: 'uid-unassigned',
        customerName: 'Ayesha Customer',
        createdAt: now.subtract(const Duration(minutes: 90)),
      ),
      _order(
        id: 'order-assigned',
        trackingId: 'TRK-ASSIGNED',
        status: OrderStatuses.assigned,
        uid: 'uid-assigned',
        customerName: 'Bilal Customer',
        riderId: 'r-online',
        riderName: 'Zara Online',
        createdAt: now.subtract(const Duration(minutes: 60)),
        assignedAt: now.subtract(const Duration(minutes: 45)),
      ),
      _order(
        id: 'order-delivered',
        trackingId: 'TRK-DELIVERED',
        status: OrderStatuses.delivered,
        uid: 'uid-delivered',
        customerName: 'Chand Delivered',
        riderId: 'r-online',
        riderName: 'Zara Online',
        subtotal: 480,
        deliveryFee: 20,
        total: 500,
        createdAt: now.subtract(const Duration(minutes: 45)),
        assignedAt: now.subtract(const Duration(minutes: 30)),
        deliveredAt: now.subtract(const Duration(minutes: 15)),
      ),
    ];
    final complaints = [
      Complaint(
        id: 'resolved',
        uid: 'customer-resolved',
        text: 'Resolved complaint',
        resolved: true,
        createdAt: now.subtract(const Duration(hours: 2)),
        resolvedAt: now.subtract(const Duration(hours: 1)),
      ),
      Complaint(
        id: 'open',
        uid: 'customer-open',
        text: 'Open complaint',
        createdAt: now.subtract(const Duration(minutes: 20)),
      ),
    ];
    final products = [
      const Product(
        id: 'p-apple',
        name: 'Apples',
        price: 100,
        unit: 'kg',
        category: 'Fruits',
      ),
    ];

    final fakeAuth = _FakeAuthService();
    final roleService = _FakeRoleService(
      applications: [pendingApplication, rejectedApplication],
      approved: approvedRiders,
    );
    final orderService = _FakeOrderService(orders);
    final complaintService = _FakeComplaintService(complaints);
    final catalogService = _FakeCatalogService(products);
    final auth = AuthProvider(fakeAuth, roleService: roleService);
    addTearDown(() async {
      auth.dispose();
      await fakeAuth.dispose();
    });

    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider<AuthProvider>.value(value: auth),
          Provider<AuthService>.value(value: fakeAuth),
          Provider<RoleService>.value(value: roleService),
          Provider<OrderService>.value(value: orderService),
          Provider<ComplaintService>.value(value: complaintService),
          Provider<CatalogService>.value(value: catalogService),
        ],
        child: MaterialApp(
          theme: AppTheme.light(),
          home: const AdminHomeScreen(),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Live overview'), findsOneWidget);
    expect(_metricValue('overview-pending-applications', '1'), findsOneWidget);
    expect(_metricValue('overview-online-riders', '1 / 2'), findsOneWidget);
    expect(_metricValue('overview-unassigned-orders', '1'), findsOneWidget);
    expect(_metricValue('overview-unresolved-complaints', '1'), findsOneWidget);
    expect(roleService.watchApplicationsCalls, 1);
    expect(roleService.watchApprovedCalls, 1);
    expect(orderService.watchAllOrdersCalls, 1);
    expect(complaintService.watchAllComplaintsCalls, 1);

    await tester.tap(find.text('Analytics'));
    await tester.pumpAndSettle();
    expect(find.text('Overview'), findsOneWidget);
    expect(find.text('Sales'), findsOneWidget);
    expect(find.text('Deliveries'), findsOneWidget);
    expect(find.text('Customers'), findsOneWidget);
    expect(find.text('Delivered order value'), findsOneWidget);
    expect(find.text('Rs. 500.00'), findsWidgets);
    await tester.pageBack();
    await tester.pumpAndSettle();

    await tester.tap(find.text('Unassigned orders'));
    await tester.pumpAndSettle();
    expect(find.text('Unassigned (1)'), findsOneWidget);
    expect(find.text('TRK-UNASSIGNED'), findsOneWidget);
    expect(find.text('TRK-ASSIGNED'), findsNothing);
    await tester.pageBack();
    await tester.pumpAndSettle();

    await tester.tap(find.text('Pending applications'));
    await tester.pumpAndSettle();
    expect(find.text('Applications'), findsOneWidget);
    expect(find.text('Ayesha Applicant'), findsOneWidget);
    expect(find.text('Rejected Applicant'), findsNothing);
    await tester.pageBack();
    await tester.pumpAndSettle();

    await tester.tap(find.text('Online / active riders'));
    await tester.pumpAndSettle();
    expect(find.text('Approved riders'), findsOneWidget);
    expect(find.text('Zara Online'), findsOneWidget);
    expect(find.text('Bilal Offline'), findsOneWidget);
    expect(find.text('Disabled Rider'), findsOneWidget);
    expect(find.text('Online'), findsOneWidget);
    expect(find.text('Offline'), findsOneWidget);
    expect(find.text('Disabled'), findsOneWidget);
    await tester.pageBack();
    await tester.pumpAndSettle();

    await tester.tap(find.text('Unresolved complaints'));
    await tester.pumpAndSettle();
    expect(find.text('Unresolved (1)'), findsOneWidget);
    expect(find.text('Open complaint'), findsOneWidget);
    expect(find.text('#2'), findsOneWidget);
    expect(find.text('Resolved complaint'), findsNothing);
  });

  testWidgets('admin orders search, counted filters and cached stream work', (
    tester,
  ) async {
    _usePhoneSurface(tester);
    final now = DateTime.now();
    final orders = [
      _order(
        id: 'order-unassigned',
        trackingId: 'TRK-UNASSIGNED',
        status: OrderStatuses.pending,
        uid: 'uid-unassigned',
        customerName: 'Ayesha Customer',
        customerPhone: '03001111111',
        createdAt: now.subtract(const Duration(hours: 2)),
      ),
      _order(
        id: 'order-assigned',
        trackingId: 'TRK-ASSIGNED',
        status: OrderStatuses.assigned,
        uid: 'uid-assigned',
        customerName: 'Bilal Customer',
        customerPhone: '03002222222',
        riderId: 'r-online',
        riderName: 'Zara Rider',
        createdAt: now.subtract(const Duration(hours: 3)),
        assignedAt: now.subtract(const Duration(hours: 2, minutes: 50)),
      ),
      _order(
        id: 'order-delivered',
        trackingId: 'TRK-DONE',
        status: OrderStatuses.delivered,
        uid: 'uid-delivered',
        customerName: 'Chand Customer',
        customerPhone: '03003333333',
        riderId: 'r-online',
        riderName: 'Zara Rider',
        createdAt: now.subtract(const Duration(hours: 5)),
        assignedAt: now.subtract(const Duration(hours: 4, minutes: 50)),
        deliveredAt: now.subtract(const Duration(hours: 4, minutes: 20)),
      ),
      _order(
        id: 'order-cancelled',
        trackingId: 'TRK-CANCELLED',
        status: OrderStatuses.cancelled,
        uid: 'uid-cancelled',
        customerName: 'Dani Customer',
        customerPhone: '03004444444',
        createdAt: now.subtract(const Duration(hours: 7)),
        cancelledAt: now.subtract(const Duration(hours: 6)),
      ),
    ];
    final orderService = _FakeOrderService(orders);

    await tester.pumpWidget(
      Provider<OrderService>.value(
        value: orderService,
        child: MaterialApp(
          theme: AppTheme.light(),
          home: const AdminOrdersScreen(),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(orderService.watchAllOrdersCalls, 1);
    expect(find.text('All (4)'), findsOneWidget);
    expect(find.text('Unassigned (1)'), findsOneWidget);
    expect(find.text('Pending (1)'), findsOneWidget);
    expect(find.text('Assigned (1)'), findsOneWidget);
    expect(find.text('TRK-UNASSIGNED'), findsOneWidget);
    expect(find.text('TRK-ASSIGNED'), findsOneWidget);
    expect(find.text('TRK-DONE'), findsOneWidget);
    expect(find.text('TRK-CANCELLED'), findsOneWidget);

    await tester.tap(find.text('Unassigned (1)'));
    await tester.pumpAndSettle();
    expect(find.text('TRK-UNASSIGNED'), findsOneWidget);
    expect(find.text('Unassigned'), findsOneWidget);
    expect(find.text('TRK-ASSIGNED'), findsNothing);
    expect(find.text('TRK-DONE'), findsNothing);
    expect(find.text('TRK-CANCELLED'), findsNothing);
    expect(orderService.watchAllOrdersCalls, 1);

    await tester.tap(find.text('All (4)'));
    await tester.pumpAndSettle();
    final searchField = find.byType(TextField);

    await tester.enterText(searchField, 'bilal');
    await tester.pump();
    expect(find.text('TRK-ASSIGNED'), findsOneWidget);
    expect(find.text('All (1)'), findsOneWidget);
    expect(find.text('Unassigned (0)'), findsOneWidget);
    expect(find.text('TRK-UNASSIGNED'), findsNothing);
    expect(find.text('TRK-DONE'), findsNothing);

    await tester.enterText(searchField, 'zara');
    await tester.pump();
    expect(find.text('TRK-ASSIGNED'), findsOneWidget);
    expect(find.text('TRK-DONE'), findsOneWidget);
    expect(find.text('All (2)'), findsOneWidget);
    expect(find.text('TRK-UNASSIGNED'), findsNothing);

    await tester.enterText(searchField, 'trk-done');
    await tester.pump();
    expect(find.text('TRK-DONE'), findsOneWidget);
    expect(find.text('TRK-ASSIGNED'), findsNothing);

    await tester.enterText(searchField, '03004444444');
    await tester.pump();
    expect(find.text('TRK-CANCELLED'), findsOneWidget);
    expect(find.text('TRK-DONE'), findsNothing);

    await tester.enterText(searchField, 'uid-delivered');
    await tester.pump();
    expect(find.text('TRK-DONE'), findsOneWidget);
    expect(find.text('TRK-CANCELLED'), findsNothing);

    await tester.enterText(searchField, 'no-such-order');
    await tester.pump();
    expect(find.text('No matching orders'), findsOneWidget);
    expect(find.text('Try a different search or filter.'), findsOneWidget);
    expect(find.text('Clear filters'), findsOneWidget);

    await tester.tap(find.text('Clear filters'));
    await tester.pumpAndSettle();
    expect(find.text('All (4)'), findsOneWidget);
    expect(find.text('TRK-UNASSIGNED'), findsOneWidget);
    expect(find.text('TRK-ASSIGNED'), findsOneWidget);
    expect(find.text('TRK-DONE'), findsOneWidget);
    expect(find.text('TRK-CANCELLED'), findsOneWidget);

    await tester.drag(
      find.byKey(const ValueKey('order-filter-list')),
      const Offset(-260, 0),
    );
    await tester.pumpAndSettle();
    expect(find.text('Delivered (1)'), findsOneWidget);
    expect(find.text('Cancelled (1)'), findsOneWidget);

    await tester.tap(find.text('Delivered (1)'));
    await tester.pumpAndSettle();
    expect(find.text('TRK-DONE'), findsOneWidget);
    expect(find.text('TRK-ASSIGNED'), findsNothing);
    expect(find.text('TRK-UNASSIGNED'), findsNothing);

    await tester.tap(find.text('Cancelled (1)'));
    await tester.pumpAndSettle();
    expect(find.text('TRK-CANCELLED'), findsOneWidget);
    expect(find.text('TRK-DONE'), findsNothing);
    expect(orderService.watchAllOrdersCalls, 1);
  });

  testWidgets(
    'admin order assignment blocks offline riders and assigns online ones',
    (tester) async {
      _usePhoneSurface(tester);
      final now = DateTime.now();
      final orderService = _FakeOrderService([
        _order(
          id: 'order-unassigned',
          trackingId: 'TRK-UNASSIGNED',
          status: OrderStatuses.pending,
          uid: 'uid-unassigned',
          customerName: 'Ayesha Customer',
          createdAt: now.subtract(const Duration(minutes: 30)),
          deliveryAttempts: [
            DeliveryAttempt(
              riderId: 'r-online',
              riderName: 'Zara Online',
              reason: 'Customer unavailable',
              at: now.subtract(const Duration(minutes: 12)),
            ),
          ],
        ),
      ]);
      final roleService = _FakeRoleService(
        approved: [
          _rider(
            uid: 'r-online',
            name: 'Zara Online',
            isOnline: true,
            vehicleNumber: 'V1',
          ),
          _rider(
            uid: 'r-offline',
            name: 'Bilal Offline',
            isOnline: false,
            vehicleNumber: 'V2',
          ),
          _rider(
            uid: 'r-disabled',
            name: 'Disabled Rider',
            active: false,
            isOnline: true,
            vehicleNumber: 'V3',
          ),
        ],
      );

      await tester.pumpWidget(
        MultiProvider(
          providers: [
            Provider<OrderService>.value(value: orderService),
            Provider<RoleService>.value(value: roleService),
          ],
          child: MaterialApp(
            theme: AppTheme.light(),
            home: const AdminOrdersScreen(),
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.text('TRK-UNASSIGNED'));
      await tester.pumpAndSettle();
      expect(find.text('Order details'), findsOneWidget);
      expect(roleService.watchApprovedCalls, 1);

      final sheetScrollable = find
          .descendant(
            of: find.byType(OrderDetailsView),
            matching: find.byType(Scrollable),
          )
          .first;
      await tester.scrollUntilVisible(
        find.text('Failed delivery attempts'),
        250,
        scrollable: sheetScrollable,
      );
      await tester.pumpAndSettle();
      expect(find.text('Failed delivery attempts'), findsOneWidget);
      expect(find.text('Customer unavailable'), findsOneWidget);
      final dropdown = find.byWidgetPredicate(
        (widget) => widget is DropdownButtonFormField<String>,
      );
      await tester.scrollUntilVisible(
        dropdown,
        300,
        scrollable: sheetScrollable,
        maxScrolls: 80,
      );
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('offline-rider-warning')), findsNothing);
      expect(find.byKey(const ValueKey('offline-riders-note')), findsOneWidget);
      expect(
        find.text(
          '1 offline rider is disabled. Only online riders can be assigned.',
        ),
        findsOneWidget,
      );

      final assignButtonFinder = find.ancestor(
        of: find.text('Assign rider'),
        matching: find.byType(GradientButton),
      );
      await tester.ensureVisible(assignButtonFinder);
      await tester.pumpAndSettle();
      expect(
        tester.widget<GradientButton>(assignButtonFinder).onPressed,
        isNull,
      );

      await tester.tap(dropdown);
      await tester.pumpAndSettle();
      expect(find.text('Zara Online • V1 • Online'), findsOneWidget);
      expect(find.text('Bilal Offline • V2 • Offline'), findsOneWidget);
      expect(find.text('Disabled Rider • V3 • Online'), findsNothing);
      final offlineMenuItem = tester.widget<DropdownMenuItem<String>>(
        find.ancestor(
          of: find.text('Bilal Offline • V2 • Offline'),
          matching: find.byWidgetPredicate(
            (widget) => widget is DropdownMenuItem<String>,
          ),
        ),
      );
      expect(offlineMenuItem.enabled, isFalse);

      await tester.tap(find.text('Zara Online • V1 • Online'));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('offline-rider-warning')), findsNothing);
      expect(
        tester.widget<GradientButton>(assignButtonFinder).onPressed,
        isNotNull,
      );
      await tester.ensureVisible(find.text('Assign rider'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Assign rider'));
      await tester.pumpAndSettle();

      expect(orderService.assignments, [
        'order-unassigned:r-online:Zara Online',
      ]);
      expect(find.text('Order updated.'), findsOneWidget);
    },
  );

  testWidgets(
    'reassigning an offline-held order requires choosing an online rider',
    (tester) async {
      _usePhoneSurface(tester);
      final now = DateTime.now();
      final orderService = _FakeOrderService([
        _order(
          id: 'order-offline',
          trackingId: 'TRK-OFFLINE',
          status: OrderStatuses.assigned,
          uid: 'uid-offline',
          customerName: 'Ayesha Customer',
          riderId: 'r-offline',
          riderName: 'Bilal Offline',
          createdAt: now.subtract(const Duration(minutes: 40)),
          assignedAt: now.subtract(const Duration(minutes: 20)),
        ),
      ]);
      final roleService = _FakeRoleService(
        approved: [
          _rider(
            uid: 'r-online',
            name: 'Zara Online',
            isOnline: true,
            vehicleNumber: 'V1',
          ),
          _rider(
            uid: 'r-offline',
            name: 'Bilal Offline',
            isOnline: false,
            vehicleNumber: 'V2',
          ),
        ],
      );

      await tester.pumpWidget(
        MultiProvider(
          providers: [
            Provider<OrderService>.value(value: orderService),
            Provider<RoleService>.value(value: roleService),
          ],
          child: MaterialApp(
            theme: AppTheme.light(),
            home: const AdminOrdersScreen(),
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.text('TRK-OFFLINE'));
      await tester.pumpAndSettle();
      final sheetScrollable = find
          .descendant(
            of: find.byType(OrderDetailsView),
            matching: find.byType(Scrollable),
          )
          .first;
      final dropdown = find.byWidgetPredicate(
        (widget) => widget is DropdownButtonFormField<String>,
      );
      await tester.scrollUntilVisible(
        dropdown,
        300,
        scrollable: sheetScrollable,
        maxScrolls: 80,
      );
      await tester.pumpAndSettle();

      expect(
        find.byKey(const ValueKey('offline-rider-warning')),
        findsOneWidget,
      );
      expect(
        find.text(
          'Bilal Offline is offline and cannot be assigned. Choose an online '
          'rider or wait until they go online.',
        ),
        findsOneWidget,
      );
      final reassignFinder = find.ancestor(
        of: find.text('Reassign rider'),
        matching: find.byType(GradientButton),
      );
      await tester.ensureVisible(reassignFinder);
      await tester.pumpAndSettle();
      expect(tester.widget<GradientButton>(reassignFinder).onPressed, isNull);

      await tester.tap(dropdown);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Zara Online • V1 • Online'));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('offline-rider-warning')), findsNothing);
      expect(
        tester.widget<GradientButton>(reassignFinder).onPressed,
        isNotNull,
      );
      await tester.ensureVisible(reassignFinder);
      await tester.pumpAndSettle();
      await tester.tap(reassignFinder);
      await tester.pumpAndSettle();

      expect(orderService.assignments, ['order-offline:r-online:Zara Online']);
      expect(find.text('Order updated.'), findsOneWidget);
    },
  );

  testWidgets('approved riders show separate availability badges and toggle', (
    tester,
  ) async {
    _usePhoneSurface(tester);
    final roleService = _FakeRoleService(
      applications: [
        _rider(
          uid: 'applicant',
          name: 'Ayesha Applicant',
          status: RiderApplicationStatus.pending,
          vehicleNumber: 'APP-1',
        ),
      ],
      approved: [
        _rider(
          uid: 'r-online',
          name: 'Zara Online',
          isOnline: true,
          vehicleNumber: 'V1',
        ),
        _rider(
          uid: 'r-offline',
          name: 'Bilal Offline',
          isOnline: false,
          vehicleNumber: 'V2',
        ),
        _rider(
          uid: 'r-disabled',
          name: 'Disabled Rider',
          active: false,
          isOnline: true,
          vehicleNumber: 'V3',
        ),
      ],
    );

    await tester.pumpWidget(
      Provider<RoleService>.value(
        value: roleService,
        child: MaterialApp(
          theme: AppTheme.light(),
          home: const AdminRidersScreen(initialTab: 1),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(roleService.watchApplicationsCalls, 1);
    expect(roleService.watchApprovedCalls, 1);
    expect(find.byType(RiderAvailabilityBadge), findsNWidgets(3));
    expect(find.text('Online'), findsOneWidget);
    expect(find.text('Offline'), findsOneWidget);
    expect(find.text('Disabled'), findsOneWidget);
    expect(find.text('Ayesha Applicant'), findsNothing);

    await tester.tap(find.byType(Switch).first);
    await tester.pumpAndSettle();
    expect(roleService.activeWrites, ['r-online:false']);
    expect(find.text('Zara Online disabled.'), findsOneWidget);
    expect(roleService.watchApplicationsCalls, 1);
    expect(roleService.watchApprovedCalls, 1);

    tester
        .state<ScaffoldMessengerState>(find.byType(ScaffoldMessenger))
        .clearSnackBars();
    await tester.pumpAndSettle();
    await tester.tap(find.byType(Switch).last);
    await tester.pumpAndSettle();
    expect(roleService.activeWrites, ['r-online:false', 'r-disabled:true']);
  });

  testWidgets('admin products search, visibility filters and cache work', (
    tester,
  ) async {
    _usePhoneSurface(tester);
    const products = [
      Product(
        id: 'p-apple',
        name: 'Apples',
        price: 100,
        unit: 'kg',
        category: 'Fruits',
      ),
      Product(
        id: 'p-milk',
        name: 'Milk',
        price: 120,
        unit: 'liter',
        category: 'Dairy',
      ),
      Product(
        id: 'p-juice',
        name: 'Hidden Juice',
        price: 80,
        unit: 'liter',
        category: 'Beverages',
        active: false,
      ),
      Product(
        id: 'p-bread',
        name: 'Bread',
        price: 40,
        unit: 'loaf',
        category: 'Bakery',
      ),
    ];
    final catalogService = _FakeCatalogService(products);

    await tester.pumpWidget(
      Provider<CatalogService>.value(
        value: catalogService,
        child: MaterialApp(
          theme: AppTheme.light(),
          home: const AdminProductsScreen(),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(catalogService.watchAllProductsCalls, 1);
    expect(find.text('All (4)'), findsOneWidget);
    expect(find.text('Visible (3)'), findsOneWidget);
    expect(find.text('Hidden (1)'), findsOneWidget);
    expect(find.text('4 products in 4 categories'), findsOneWidget);
    expect(find.text('Expand all'), findsOneWidget);
    expect(find.text('Bakery'), findsOneWidget);
    expect(find.text('Beverages'), findsOneWidget);
    expect(find.text('Dairy'), findsOneWidget);
    expect(find.text('Fruits'), findsOneWidget);
    expect(find.text('Apples'), findsNothing);
    expect(find.text('Milk'), findsNothing);
    expect(find.text('Hidden Juice'), findsNothing);
    expect(find.text('Bread'), findsNothing);
    expect(find.byType(Switch), findsNothing);

    await tester.tap(find.byKey(const ValueKey('product-category-Fruits')));
    await tester.pumpAndSettle();
    expect(find.text('Apples'), findsOneWidget);
    expect(find.text('Hidden weight 1 kg'), findsOneWidget);
    expect(find.text('Milk'), findsNothing);
    expect(find.byType(Switch), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('product-category-Fruits')));
    await tester.pumpAndSettle();
    expect(find.text('Apples'), findsNothing);
    expect(find.byType(Switch), findsNothing);

    await tester.tap(
      find.byKey(const ValueKey('products-toggle-all-categories')),
    );
    await tester.pumpAndSettle();
    expect(find.text('Collapse all'), findsOneWidget);
    expect(find.text('Apples'), findsOneWidget);
    expect(find.text('Milk'), findsOneWidget);
    expect(find.text('Hidden Juice'), findsOneWidget);
    expect(find.text('Bread'), findsOneWidget);
    expect(find.text('Visible'), findsNWidgets(3));
    expect(find.text('Hidden'), findsOneWidget);

    await tester.tap(
      find.byKey(const ValueKey('products-toggle-all-categories')),
    );
    await tester.pumpAndSettle();
    expect(find.text('Expand all'), findsOneWidget);
    expect(find.text('Apples'), findsNothing);
    expect(find.text('Bread'), findsNothing);

    await tester.tap(
      find.byKey(const ValueKey('products-toggle-all-categories')),
    );
    await tester.pumpAndSettle();
    expect(find.text('Collapse all'), findsOneWidget);

    await tester.tap(find.text('Hidden (1)'));
    await tester.pumpAndSettle();
    expect(find.text('1 product in 1 category'), findsOneWidget);
    expect(find.text('Beverages'), findsOneWidget);
    expect(find.text('Hidden Juice'), findsOneWidget);
    expect(find.text('Apples'), findsNothing);
    expect(find.text('Milk'), findsNothing);
    expect(find.text('Bread'), findsNothing);
    expect(find.text('Bakery'), findsNothing);
    expect(find.text('Dairy'), findsNothing);
    expect(find.text('Fruits'), findsNothing);

    await tester.tap(find.text('Visible (3)'));
    await tester.pumpAndSettle();
    expect(find.text('3 products in 3 categories'), findsOneWidget);
    expect(find.text('Hidden Juice'), findsNothing);
    expect(find.text('Beverages'), findsNothing);
    expect(find.text('Bakery'), findsOneWidget);
    expect(find.text('Dairy'), findsOneWidget);
    expect(find.text('Fruits'), findsOneWidget);
    expect(find.text('Apples'), findsOneWidget);
    expect(find.text('Milk'), findsOneWidget);
    expect(find.text('Bread'), findsOneWidget);

    await tester.tap(find.text('All (4)'));
    await tester.pumpAndSettle();
    expect(find.text('4 products in 4 categories'), findsOneWidget);
    await tester.tap(
      find.byKey(const ValueKey('products-toggle-all-categories')),
    );
    await tester.pumpAndSettle();
    expect(find.text('Bread'), findsNothing);

    final searchField = find.byType(TextField);

    await tester.enterText(searchField, 'dairy');
    await tester.pump();
    expect(find.text('1 product in 1 category'), findsOneWidget);
    expect(find.text('Dairy'), findsOneWidget);
    expect(find.text('Milk'), findsOneWidget);
    expect(find.text('Apples'), findsNothing);
    expect(find.text('Hidden Juice'), findsNothing);
    expect(find.text('Bread'), findsNothing);

    await tester.enterText(searchField, 'liter');
    await tester.pump();
    expect(find.text('2 products in 2 categories'), findsOneWidget);
    expect(find.text('Beverages'), findsOneWidget);
    expect(find.text('Dairy'), findsOneWidget);
    expect(find.text('Milk'), findsOneWidget);
    expect(find.text('Hidden Juice'), findsOneWidget);
    expect(find.text('Apples'), findsNothing);
    expect(find.text('Bread'), findsNothing);

    await tester.enterText(searchField, 'no-such-product');
    await tester.pump();
    expect(find.text('No matching products'), findsOneWidget);
    expect(find.text('Try a different search or filter.'), findsOneWidget);
    expect(find.text('Clear filters'), findsOneWidget);

    await tester.tap(find.text('Clear filters'));
    await tester.pumpAndSettle();
    expect(find.text('All (4)'), findsOneWidget);
    expect(find.text('4 products in 4 categories'), findsOneWidget);
    expect(find.text('Expand all'), findsOneWidget);
    expect(find.text('Apples'), findsNothing);
    expect(find.text('Milk'), findsNothing);
    expect(find.text('Hidden Juice'), findsNothing);
    expect(find.text('Bread'), findsNothing);
    expect(catalogService.watchAllProductsCalls, 1);

    await tester.tap(find.byKey(const ValueKey('product-category-Fruits')));
    await tester.pumpAndSettle();
    expect(find.text('Apples'), findsOneWidget);
    final appleSwitch = find.descendant(
      of: find.byKey(const ValueKey('product-section-Fruits')),
      matching: find.byType(Switch),
    );
    expect(appleSwitch, findsOneWidget);
    await tester.tap(appleSwitch);
    await tester.pumpAndSettle();
    expect(catalogService.activeWrites, ['p-apple:false']);
    expect(find.text('Apples is hidden from customers.'), findsOneWidget);
    expect(catalogService.watchAllProductsCalls, 1);
  });

  testWidgets(
    'admin analytics tabs, periods, caveats and rider badges render',
    (tester) async {
      _usePhoneSurface(tester);
      final now = DateTime.now();
      final today = DateTime(now.year, now.month, now.day);
      final yesterday = today.subtract(const Duration(days: 1));

      final orderService = _FakeOrderService([
        _order(
          id: 'analytics-delivered-today',
          trackingId: 'TRK-TODAY',
          status: OrderStatuses.delivered,
          uid: 'uid-1',
          customerName: 'Asha',
          riderId: 'r-online',
          riderName: 'Zara Online',
          items: const [
            OrderItem(
              name: 'Apples',
              productId: 'p-apple',
              qty: 2,
              unit: 'kg',
              unitPrice: 45,
              lineTotal: 90,
            ),
            OrderItem(
              name: 'Milk',
              productId: 'p-milk',
              qty: 1,
              unit: 'liter',
              unitPrice: 90,
              lineTotal: 90,
            ),
          ],
          subtotal: 180,
          deliveryFee: 20,
          total: 200,
          distanceKm: 3,
          paymentMethod: 'cod',
          weightKg: 2,
          createdAt: today.add(const Duration(minutes: 10)),
          assignedAt: today.add(const Duration(minutes: 20)),
          deliveredAt: today.add(const Duration(minutes: 30)),
        ),
        _order(
          id: 'analytics-delivered-yesterday',
          trackingId: 'TRK-YESTERDAY',
          status: OrderStatuses.delivered,
          uid: 'uid-1',
          customerName: 'Asha',
          riderId: 'r-online',
          riderName: 'Zara Online',
          items: const [
            OrderItem(
              name: 'Apples',
              productId: 'p-apple',
              qty: 3,
              unit: 'kg',
              unitPrice: 33.34,
              lineTotal: 100,
            ),
          ],
          subtotal: 100,
          deliveryFee: 20,
          total: 120,
          distanceKm: 4,
          paymentMethod: 'card',
          weightKg: 1.5,
          createdAt: yesterday.add(const Duration(hours: 10)),
          assignedAt: yesterday.add(const Duration(hours: 10, minutes: 10)),
          deliveredAt: yesterday.add(const Duration(hours: 10, minutes: 40)),
        ),
        _order(
          id: 'analytics-delivered-10d',
          trackingId: 'TRK-10D',
          status: OrderStatuses.delivered,
          uid: 'uid-3',
          customerName: 'Chand',
          items: const [
            OrderItem(
              name: 'Bread',
              productId: 'p-bread',
              qty: 5,
              unit: 'loaf',
              unitPrice: 20,
              lineTotal: 100,
            ),
          ],
          subtotal: 80,
          deliveryFee: 20,
          total: 100,
          distanceKm: 2,
          paymentMethod: 'cod',
          weightKg: 1,
          createdAt: today
              .subtract(const Duration(days: 10))
              .add(const Duration(hours: 9)),
          assignedAt: today
              .subtract(const Duration(days: 10))
              .add(const Duration(hours: 9, minutes: 10)),
          deliveredAt: today
              .subtract(const Duration(days: 10))
              .add(const Duration(hours: 9, minutes: 40)),
        ),
        _order(
          id: 'analytics-delivered-40d',
          trackingId: 'TRK-40D',
          status: OrderStatuses.delivered,
          uid: 'uid-4',
          customerName: 'Dani',
          items: const [
            OrderItem(
              name: 'Bread',
              productId: 'p-bread',
              qty: 3,
              unit: 'loaf',
              unitPrice: 20,
              lineTotal: 60,
            ),
          ],
          subtotal: 40,
          deliveryFee: 20,
          total: 60,
          distanceKm: 2,
          paymentMethod: 'cod',
          weightKg: 1,
          createdAt: today
              .subtract(const Duration(days: 40))
              .add(const Duration(hours: 9)),
          assignedAt: today
              .subtract(const Duration(days: 40))
              .add(const Duration(hours: 9, minutes: 10)),
          deliveredAt: today
              .subtract(const Duration(days: 40))
              .add(const Duration(hours: 9, minutes: 40)),
        ),
        _order(
          id: 'analytics-live-pending',
          trackingId: 'TRK-LIVE',
          status: OrderStatuses.pending,
          uid: 'uid-2',
          customerName: 'Bilal',
          subtotal: 60,
          deliveryFee: 20,
          total: 80,
          createdAt: now.subtract(const Duration(minutes: 30)),
        ),
      ]);
      final catalogService = _FakeCatalogService(const [
        Product(
          id: 'p-apple',
          name: 'Apples',
          price: 100,
          unit: 'kg',
          category: 'Fruits',
        ),
        Product(
          id: 'p-milk',
          name: 'Milk',
          price: 120,
          unit: 'liter',
          category: 'Dairy',
        ),
        Product(
          id: 'p-bread',
          name: 'Bread',
          price: 40,
          unit: 'loaf',
          category: 'Bakery',
        ),
        Product(
          id: 'p-juice',
          name: 'Hidden Juice',
          price: 80,
          unit: 'liter',
          category: 'Beverages',
          active: false,
        ),
      ]);
      final roleService = _FakeRoleService(
        approved: [
          _rider(
            uid: 'r-online',
            name: 'Zara Online',
            isOnline: true,
            vehicleNumber: 'V1',
          ),
          _rider(
            uid: 'r-offline',
            name: 'Bilal Offline',
            isOnline: false,
            vehicleNumber: 'V2',
          ),
          _rider(
            uid: 'r-disabled',
            name: 'Disabled Rider',
            active: false,
            isOnline: true,
            vehicleNumber: 'V3',
          ),
        ],
      );
      final complaintService = _FakeComplaintService([
        Complaint(
          id: 'complaint-open',
          uid: 'uid-1',
          text: 'Open complaint',
          createdAt: now.subtract(const Duration(minutes: 20)),
        ),
        Complaint(
          id: 'complaint-resolved',
          uid: 'uid-2',
          text: 'Resolved complaint',
          resolved: true,
          createdAt: now.subtract(const Duration(hours: 2)),
          resolvedAt: now.subtract(const Duration(hours: 1)),
        ),
      ]);

      await tester.pumpWidget(
        MultiProvider(
          providers: [
            Provider<OrderService>.value(value: orderService),
            Provider<CatalogService>.value(value: catalogService),
            Provider<RoleService>.value(value: roleService),
            Provider<ComplaintService>.value(value: complaintService),
          ],
          child: MaterialApp(
            theme: AppTheme.light(),
            home: const AdminAnalyticsScreen(),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(orderService.watchAllOrdersCalls, 1);
      expect(catalogService.watchAllProductsCalls, 1);
      expect(roleService.watchApprovedCalls, 1);
      expect(complaintService.watchAllComplaintsCalls, 1);
      expect(
        find.byKey(const ValueKey('analytics-floating-tabs')),
        findsOneWidget,
      );
      expect(
        find.byKey(const ValueKey('analytics-period-menu')),
        findsOneWidget,
      );
      final periodMenu = tester.widget<PopupMenuButton<AnalyticsPeriod>>(
        find.byKey(const ValueKey('analytics-period-menu')),
      );
      expect(
        periodMenu.popUpAnimationStyle?.duration,
        const Duration(milliseconds: 50),
      );
      expect(
        periodMenu.popUpAnimationStyle?.reverseDuration,
        const Duration(milliseconds: 50),
      );
      expect(find.text('Overview'), findsOneWidget);
      expect(find.text('Sales'), findsOneWidget);
      expect(find.text('Deliveries'), findsOneWidget);
      expect(find.text('Customers'), findsOneWidget);
      expect(
        find.text('Metrics use orders placed in the selected period.'),
        findsNothing,
      );
      expect(find.text('Period: 7 days'), findsOneWidget);
      expect(find.text('Today'), findsNothing);
      expect(find.text('7 days'), findsNothing);
      expect(find.text('30 days'), findsNothing);
      expect(find.text('All time'), findsNothing);
      expect(find.text('Live operations'), findsOneWidget);
      expect(find.text('Oldest unassigned order: 30 min'), findsOneWidget);
      expect(find.text('Delivered order value'), findsOneWidget);
      expect(find.text('Rs. 320.00'), findsOneWidget);
      expect(find.text('Rs. 160.00'), findsOneWidget);
      expect(find.text('Delivered orders'), findsOneWidget);

      await _selectAnalyticsPeriod(tester, 'Today');
      expect(find.text('Period: Today'), findsOneWidget);
      expect(find.text('Rs. 200.00'), findsNWidgets(2));
      expect(find.text('Rs. 320.00'), findsNothing);

      await _selectAnalyticsPeriod(tester, '30 days');
      expect(find.text('Period: 30 days'), findsOneWidget);
      expect(find.text('Rs. 420.00'), findsOneWidget);
      expect(find.text('Rs. 140.00'), findsOneWidget);

      await _selectAnalyticsPeriod(tester, 'All time');
      expect(find.text('Period: All time'), findsOneWidget);
      expect(find.text('Rs. 480.00'), findsOneWidget);
      expect(find.text('Rs. 120.00'), findsOneWidget);

      await _selectAnalyticsPeriod(tester, '7 days');
      expect(find.text('Period: 7 days'), findsOneWidget);
      expect(find.text('Rs. 320.00'), findsOneWidget);
      expect(
        find.textContaining('Order value is the customer total'),
        findsNothing,
      );

      await tester.scrollUntilVisible(
        find.text('Order outcomes'),
        250,
        scrollable: _tabScrollable('analytics-overview'),
      );
      await tester.pumpAndSettle();
      expect(find.text('Payment mix'), findsNothing);
      expect(find.text('Busy hours'), findsNothing);
      expect(
        find.textContaining('Order value is the customer total'),
        findsNothing,
      );

      await tester.tap(find.text('Sales'));
      await tester.pumpAndSettle();
      expect(find.text('Units sold'), findsOneWidget);
      expect(find.text('Customer delivery fees'), findsOneWidget);
      expect(find.text('Top products'), findsOneWidget);
      expect(find.text('Apples • 5 units'), findsOneWidget);
      await tester.scrollUntilVisible(
        find.text('Category sales'),
        250,
        scrollable: _tabScrollable('analytics-sales'),
      );
      await tester.pumpAndSettle();
      expect(find.text('Zero-sales visible products'), findsNothing);
      expect(
        find.textContaining('Order value is the customer total'),
        findsNothing,
      );

      await tester.tap(find.text('Deliveries'));
      await tester.pumpAndSettle();
      expect(find.text('Avg time to assign'), findsOneWidget);
      expect(find.text('Avg rider delivery time'), findsOneWidget);
      expect(find.text('Avg total delivery time'), findsOneWidget);
      expect(find.text('Distance covered'), findsOneWidget);
      await tester.scrollUntilVisible(
        find.text('Timing and fees'),
        250,
        scrollable: _tabScrollable('analytics-deliveries'),
      );
      await tester.pumpAndSettle();
      expect(find.text('Median total delivery time'), findsOneWidget);
      expect(find.text('Avg customer delivery fee'), findsOneWidget);
      expect(find.text('Completion rate'), findsNothing);
      expect(find.text('Median time to assign'), findsNothing);
      expect(find.text('Median rider delivery time'), findsNothing);
      expect(find.text('Orders with failed attempts'), findsNothing);
      await tester.scrollUntilVisible(
        find.text('Rider activity'),
        350,
        scrollable: _tabScrollable('analytics-deliveries'),
        maxScrolls: 80,
      );
      await tester.pumpAndSettle();
      expect(find.text('Zara Online'), findsOneWidget);
      expect(find.text('Bilal Offline'), findsOneWidget);
      expect(find.text('Disabled Rider'), findsOneWidget);
      expect(find.text('Online'), findsOneWidget);
      expect(find.text('Offline'), findsOneWidget);
      expect(find.text('Disabled'), findsOneWidget);
      expect(
        find.textContaining('Order value is the customer total'),
        findsNothing,
      );

      await tester.tap(find.text('Customers'));
      await tester.pumpAndSettle();
      expect(find.text('Ordering customers'), findsOneWidget);
      expect(find.text('New customers'), findsOneWidget);
      expect(find.text('Returning customers'), findsOneWidget);
      expect(find.text('Repeat purchase rate'), findsOneWidget);
      expect(find.text('Top customers'), findsOneWidget);
      expect(find.text('Asha • 2 orders'), findsOneWidget);
      await tester.scrollUntilVisible(
        find.text('Customer support'),
        300,
        scrollable: _tabScrollable('analytics-customers'),
      );
      await tester.pumpAndSettle();
      expect(find.text('Complaints submitted'), findsOneWidget);
      expect(find.text('Resolved (selected period)'), findsOneWidget);
      expect(find.text('Avg resolution time'), findsOneWidget);
      expect(
        find.textContaining('Order value is the customer total'),
        findsNothing,
      );
      expect(orderService.watchAllOrdersCalls, 1);
      expect(catalogService.watchAllProductsCalls, 1);
      expect(roleService.watchApprovedCalls, 1);
      expect(complaintService.watchAllComplaintsCalls, 1);
    },
  );
}

Future<void> _selectAnalyticsPeriod(WidgetTester tester, String label) async {
  await tester.tap(find.byKey(const ValueKey('analytics-period-menu')));
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 50));
  expect(find.text(label), findsOneWidget);
  await tester.tap(find.text(label));
  await tester.pumpAndSettle();
}

void _usePhoneSurface(WidgetTester tester) {
  tester.view.physicalSize = const Size(390, 844);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
}

Finder _metricValue(String key, String value) {
  return find.descendant(
    of: find.byKey(ValueKey(key)),
    matching: find.text(value),
  );
}

Finder _tabScrollable(String storageKey) {
  return find
      .descendant(
        of: find.byKey(PageStorageKey<String>(storageKey)),
        matching: find.byType(Scrollable),
      )
      .first;
}

RiderApplication _rider({
  required String uid,
  required String name,
  RiderApplicationStatus status = RiderApplicationStatus.approved,
  bool active = true,
  bool isOnline = false,
  String vehicleNumber = 'V1',
}) {
  return RiderApplication(
    uid: uid,
    name: name,
    email: '$uid@example.com',
    phone: '03001234567',
    cnic: '12345-1234567-1',
    licenseNumber: 'LIC-$uid',
    vehicleNumber: vehicleNumber,
    status: status,
    active: active,
    isOnline: isOnline,
  );
}

Order _order({
  String? id,
  required String trackingId,
  required String status,
  String uid = 'customer-1',
  String customerName = '',
  String customerPhone = '03001234567',
  String? riderId,
  String? riderName,
  List<OrderItem>? items,
  double subtotal = 180,
  double deliveryFee = 20,
  double total = 200,
  double distanceKm = 2,
  String paymentMethod = 'cod',
  double weightKg = 1,
  DateTime? createdAt,
  DateTime? assignedAt,
  DateTime? deliveredAt,
  DateTime? cancelledAt,
  List<DeliveryAttempt> deliveryAttempts = const [],
}) {
  final resolvedItems =
      items ??
      [
        OrderItem(
          name: 'Apples',
          productId: 'p-apple',
          qty: 1,
          unit: 'kg',
          unitPrice: subtotal,
          lineTotal: subtotal,
        ),
      ];
  return Order(
    id: id ?? trackingId,
    uid: uid,
    items: resolvedItems,
    subtotal: subtotal,
    deliveryFee: deliveryFee,
    total: total,
    paymentMethod: paymentMethod,
    deliveryAddress: 'House 1, Test Street',
    billingAddress: 'House 1, Test Street',
    distanceKm: distanceKm,
    trackingId: trackingId,
    customerName: customerName,
    customerPhone: customerPhone,
    totalWeightKg: weightKg,
    lineCount: resolvedItems.length,
    status: status,
    riderId: riderId,
    riderName: riderName,
    assignedAt: assignedAt,
    deliveredAt: deliveredAt,
    cancelledAt: cancelledAt,
    createdAt: createdAt,
    deliveryAttempts: deliveryAttempts,
  );
}

class _FakeAuthService extends AuthService {
  AuthUser? _user = const AuthUser(uid: 'admin-1', email: 'admin@example.com');
  final _controller = StreamController<AuthUser?>.broadcast(sync: true);

  @override
  Stream<AuthUser?> get authStateChanges async* {
    yield _user;
    yield* _controller.stream;
  }

  @override
  AuthUser? get currentUser => _user;

  @override
  Future<AuthUser> signUp({
    required String name,
    required String email,
    required String username,
    required String password,
  }) async {
    throw UnimplementedError();
  }

  @override
  Future<AuthUser> signIn({
    required String email,
    required String password,
  }) async {
    throw UnimplementedError();
  }

  @override
  Future<void> signOut() async {
    _user = null;
    _controller.add(null);
  }

  @override
  Future<void> sendPasswordResetEmail(String email) async {}

  @override
  Future<void> changePassword({
    required String currentPassword,
    required String newPassword,
  }) async {}

  @override
  Future<UserProfile?> fetchProfile(String uid) async => null;

  Future<void> dispose() => _controller.close();
}

class _FakeRoleService extends RoleService {
  _FakeRoleService({
    List<RiderApplication> applications = const [],
    List<RiderApplication> approved = const [],
  }) : applications = List<RiderApplication>.of(applications),
       approved = List<RiderApplication>.of(approved);

  final List<RiderApplication> applications;
  final List<RiderApplication> approved;
  int watchApplicationsCalls = 0;
  int watchApprovedCalls = 0;
  final List<String> activeWrites = <String>[];

  @override
  Future<UserAccess> resolveAccess(String uid) async {
    return const UserAccess(role: UserRole.admin);
  }

  @override
  Future<RiderApplication?> fetchApplication(String uid) async => null;

  @override
  Stream<RiderApplication?> watchApplication(String uid) =>
      Stream<RiderApplication?>.value(null);

  @override
  Stream<UserAccess> watchAccess(String uid) =>
      Stream<UserAccess>.value(const UserAccess(role: UserRole.admin));

  @override
  Stream<List<RiderApplication>> watchApplications() {
    watchApplicationsCalls++;
    return Stream<List<RiderApplication>>.value(applications);
  }

  @override
  Stream<List<RiderApplication>> watchApprovedRiders() {
    watchApprovedCalls++;
    return Stream<List<RiderApplication>>.value(approved);
  }

  @override
  Future<void> approveRider({
    required RiderApplication application,
    required String adminUid,
  }) async {}

  @override
  Future<void> rejectRider({
    required RiderApplication application,
    required String adminUid,
  }) async {}

  @override
  Future<void> reapplyRider(RiderApplication application) async {}

  @override
  Future<void> setRiderActive({
    required String uid,
    required bool active,
  }) async {
    activeWrites.add('$uid:$active');
  }

  @override
  Future<void> setRiderOnline({
    required String uid,
    required bool online,
  }) async {}
}

class _FakeOrderService extends OrderService {
  _FakeOrderService(this.orders);

  final List<Order> orders;
  int watchAllOrdersCalls = 0;
  final List<String> assignments = <String>[];

  @override
  Future<void> placeOrder({
    required Order order,
    Duration timeout = const Duration(seconds: 15),
  }) async {}

  @override
  Stream<List<Order>> watchAllOrders() {
    watchAllOrdersCalls++;
    return Stream<List<Order>>.value(orders);
  }

  @override
  Stream<Order?> watchOrder(String orderId) {
    Order? found;
    for (final order in orders) {
      if (order.id == orderId) {
        found = order;
        break;
      }
    }
    return Stream<Order?>.value(found);
  }

  @override
  Future<void> adminAssignOrder({
    required String orderId,
    required String riderId,
    required String riderName,
  }) async {
    assignments.add('$orderId:$riderId:$riderName');
  }

  @override
  Future<void> adminUnassignOrder(String orderId) async {}

  @override
  Future<void> adminCancelOrder(String orderId) async {}
}

class _FakeCatalogService extends CatalogService {
  _FakeCatalogService(this.products);

  final List<Product> products;
  int watchAllProductsCalls = 0;
  final List<String> activeWrites = <String>[];
  final List<String> deletedIds = <String>[];

  @override
  Stream<List<Product>> watchAllProducts() {
    watchAllProductsCalls++;
    return Stream<List<Product>>.value(products);
  }

  @override
  Stream<List<Product>> watchActiveProducts() {
    return Stream<List<Product>>.value(
      products.where((product) => product.active).toList(growable: false),
    );
  }

  @override
  Future<Product> addProduct(Product product) async => product;

  @override
  Future<void> updateProduct(Product product) async {}

  @override
  Future<void> setActive(String id, bool active) async {
    activeWrites.add('$id:$active');
  }

  @override
  Future<void> deleteProduct(String id) async {
    deletedIds.add(id);
    products.removeWhere((product) => product.id == id);
  }
}

class _FakeComplaintService extends ComplaintService {
  _FakeComplaintService(this.complaints);

  final List<Complaint> complaints;
  int watchAllComplaintsCalls = 0;

  @override
  Future<void> submitComplaint({
    required String uid,
    required String text,
    Duration timeout = const Duration(seconds: 15),
  }) async {}

  @override
  Stream<List<Complaint>> watchAllComplaints() {
    watchAllComplaintsCalls++;
    return Stream<List<Complaint>>.value(complaints);
  }

  @override
  Stream<Complaint?> watchComplaint(String id) {
    Complaint? found;
    for (final complaint in complaints) {
      if (complaint.id == id) {
        found = complaint;
        break;
      }
    }
    return Stream<Complaint?>.value(found);
  }

  @override
  Future<void> markResolved(String id) async {}
}
