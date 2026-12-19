import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:onlinegrocerystore/models/order.dart';
import 'package:onlinegrocerystore/models/role_models.dart';
import 'package:onlinegrocerystore/models/user_profile.dart';
import 'package:onlinegrocerystore/providers/auth_provider.dart';
import 'package:onlinegrocerystore/screens/rider/rider_home.dart';
import 'package:onlinegrocerystore/services/auth_service.dart';
import 'package:onlinegrocerystore/services/order_service.dart';
import 'package:onlinegrocerystore/services/role_service.dart';
import 'package:onlinegrocerystore/theme/app_theme.dart';
import 'package:provider/provider.dart';

void main() {
  testWidgets(
    'rider panel gates available orders until online and shows profile stats',
    (tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final now = DateTime.now();
      final deliveredAt = DateTime(now.year, now.month, now.day, 12);
      final assignedAt = deliveredAt.subtract(const Duration(minutes: 30));

      final availableOrder = _buildOrder(
        trackingId: 'TRK1234',
        status: OrderStatuses.pending,
        isSummary: true,
      );
      final deliveredOrder = _buildOrder(
        id: 'delivered-1',
        trackingId: 'TRK9999',
        status: OrderStatuses.delivered,
        riderId: 'rider-1',
        riderName: 'Rider One',
        customerName: 'Ayesha',
        deliveryFee: 200,
        distanceKm: 4.5,
        assignedAt: assignedAt,
        deliveredAt: deliveredAt,
      );
      final assignedOrder = _buildOrder(
        id: 'assigned-1',
        trackingId: 'TRK7777',
        status: OrderStatuses.assigned,
        riderId: 'rider-1',
        riderName: 'Rider One',
        customerName: 'Bilal',
        deliveryFee: 100,
        distanceKm: 2,
        assignedAt: now.subtract(const Duration(minutes: 5)),
        deliveryAttempts: [
          DeliveryAttempt(
            riderId: 'rider-1',
            riderName: 'Rider One',
            reason: 'Customer unavailable',
            at: now.subtract(const Duration(minutes: 8)),
          ),
        ],
      );

      final fakeAuth = _FakeAuthService();
      final roleService = _FakeRoleService(_riderApplication(isOnline: false));
      final orderService = _FakeOrderService(
        availableOrders: [availableOrder],
        riderOrders: [deliveredOrder, assignedOrder],
      );
      final auth = AuthProvider(fakeAuth, roleService: roleService);
      addTearDown(() async {
        auth.dispose();
        await roleService.dispose();
        await fakeAuth.dispose();
      });

      await tester.pumpWidget(
        MultiProvider(
          providers: [
            ChangeNotifierProvider<AuthProvider>.value(value: auth),
            Provider<RoleService>.value(value: roleService),
            Provider<OrderService>.value(value: orderService),
          ],
          child: MaterialApp(
            theme: AppTheme.light(),
            home: const RiderHomeScreen(),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Available'), findsOneWidget);
      expect(find.text('My deliveries'), findsOneWidget);
      expect(find.text('Profile'), findsOneWidget);
      expect(find.text("You're offline"), findsNothing);
      expect(find.text("You're online"), findsNothing);
      expect(find.byType(Switch), findsNothing);
      expect(find.text('Delivery requests paused'), findsOneWidget);
      expect(find.text('TRK1234'), findsNothing);

      await tester.tap(find.text('Go online'));
      await tester.pumpAndSettle();

      expect(roleService.onlineWrites, [true]);
      expect(find.text('Delivery requests paused'), findsNothing);
      expect(find.text('TRK1234'), findsOneWidget);

      await tester.tap(find.text('My deliveries'));
      await tester.pumpAndSettle();

      expect(find.text('Today'), findsOneWidget);
      expect(find.text('Active'), findsOneWidget);
      expect(find.text('Avg time'), findsOneWidget);
      expect(find.text('30 min'), findsOneWidget);
      expect(find.text('TRK9999'), findsOneWidget);

      await tester.tap(find.text('TRK7777'));
      await tester.pumpAndSettle();
      expect(find.text('Order details'), findsOneWidget);
      expect(find.text('Total weight'), findsOneWidget);
      await tester.drag(find.byType(ListView), const Offset(0, -900));
      await tester.pumpAndSettle();
      expect(find.text('Failed delivery attempts'), findsNothing);
      expect(find.text('Customer unavailable'), findsNothing);
      await tester.pageBack();
      await tester.pumpAndSettle();
      expect(find.text('TRK7777'), findsOneWidget);

      await tester.tap(find.text('Profile'));
      await tester.pumpAndSettle();

      expect(find.text('Rider One'), findsOneWidget);
      expect(find.text('Approved rider'), findsOneWidget);
      final availabilitySwitch = tester.widget<Switch>(find.byType(Switch));
      expect(availabilitySwitch.value, isTrue);
      expect(availabilitySwitch.onChanged, isNull);
      expect(
        find.text(
          'Finish or return your active delivery before going offline.',
        ),
        findsOneWidget,
      );
      expect(find.text('Delivery performance'), findsOneWidget);
      expect(find.text('Gross fees'), findsOneWidget);
      expect(
        find.text(
          'Gross fees are customer delivery fees on completed orders, '
          'not a payout or earnings amount.',
        ),
        findsOneWidget,
      );
      expect(find.text('Rs. 200.00'), findsOneWidget);

      await tester.drag(find.byType(ListView), const Offset(0, -360));
      await tester.pumpAndSettle();

      expect(find.text('••••••••••••5671'), findsOneWidget);

      await tester.drag(find.byType(ListView), const Offset(0, -500));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Log out'));
      await tester.pumpAndSettle();

      // Logout must preserve the rider's online status.
      expect(roleService.onlineWrites, [true]);
      expect(fakeAuth.signOutCalls, 1);
    },
  );
}

RiderApplication _riderApplication({required bool isOnline}) {
  return RiderApplication(
    uid: 'rider-1',
    name: 'Rider One',
    email: 'rider@example.com',
    phone: '03001234567',
    cnic: '12345-1234567-1',
    licenseNumber: 'LIC-1234',
    vehicleNumber: 'ABC-123',
    status: RiderApplicationStatus.approved,
    active: true,
    isOnline: isOnline,
    createdAt: DateTime(2026, 1, 10, 9),
    reviewedAt: DateTime(2026, 1, 11, 10),
  );
}

Order _buildOrder({
  String id = '',
  required String trackingId,
  required String status,
  bool isSummary = false,
  String? riderId,
  String? riderName,
  String customerName = '',
  double deliveryFee = 100,
  double distanceKm = 2,
  DateTime? assignedAt,
  DateTime? deliveredAt,
  List<DeliveryAttempt> deliveryAttempts = const [],
}) {
  return Order(
    id: id,
    uid: 'customer-1',
    items: const [
      OrderItem(
        name: 'apple',
        qty: 1,
        unit: 'kg',
        unitPrice: 200,
        lineTotal: 200,
      ),
    ],
    subtotal: 200,
    deliveryFee: deliveryFee,
    total: 200 + deliveryFee,
    paymentMethod: 'cod',
    deliveryAddress: 'House 1, Street 2',
    billingAddress: 'House 1, Street 2',
    distanceKm: distanceKm,
    trackingId: trackingId,
    customerName: customerName,
    customerPhone: customerName.isEmpty ? '' : '03001234567',
    totalWeightKg: 1,
    lineCount: 1,
    status: status,
    riderId: riderId,
    riderName: riderName,
    assignedAt: assignedAt,
    deliveredAt: deliveredAt,
    deliveryAttempts: deliveryAttempts,
    isSummary: isSummary,
  );
}

class _FakeAuthService extends AuthService {
  AuthUser? _user = const AuthUser(uid: 'rider-1', email: 'rider@example.com');
  final _controller = StreamController<AuthUser?>.broadcast(sync: true);
  int signOutCalls = 0;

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
    signOutCalls++;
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
  _FakeRoleService(this._application);

  RiderApplication _application;
  final _applicationController = StreamController<RiderApplication?>.broadcast(
    sync: true,
  );
  final onlineWrites = <bool>[];
  bool failNextOnline = false;

  @override
  Stream<RiderApplication?> watchApplication(String uid) async* {
    yield _application;
    yield* _applicationController.stream;
  }

  @override
  Stream<UserAccess> watchAccess(String uid) async* {
    yield const UserAccess(
      role: UserRole.rider,
      riderStatus: RiderApplicationStatus.approved,
    );
  }

  @override
  Future<void> setRiderOnline({
    required String uid,
    required bool online,
  }) async {
    onlineWrites.add(online);
    if (failNextOnline) {
      failNextOnline = false;
      throw const RoleFailure('Could not update your availability.');
    }
    _application = _riderApplication(isOnline: online);
    _applicationController.add(_application);
  }

  @override
  Future<UserAccess> resolveAccess(String uid) async => const UserAccess(
    role: UserRole.rider,
    riderStatus: RiderApplicationStatus.approved,
  );

  @override
  Future<RiderApplication?> fetchApplication(String uid) async => _application;

  @override
  Stream<List<RiderApplication>> watchApplications() =>
      const Stream<List<RiderApplication>>.empty();

  @override
  Stream<List<RiderApplication>> watchApprovedRiders() =>
      const Stream<List<RiderApplication>>.empty();

  @override
  Future<void> approveRider({
    required RiderApplication application,
    required String adminUid,
  }) async {
    throw UnimplementedError();
  }

  @override
  Future<void> rejectRider({
    required RiderApplication application,
    required String adminUid,
  }) async {
    throw UnimplementedError();
  }

  @override
  Future<void> reapplyRider(RiderApplication application) async {
    throw UnimplementedError();
  }

  @override
  Future<void> setRiderActive({
    required String uid,
    required bool active,
  }) async {
    throw UnimplementedError();
  }

  Future<void> dispose() => _applicationController.close();
}

class _FakeOrderService extends OrderService {
  _FakeOrderService({required this.availableOrders, required this.riderOrders});

  final List<Order> availableOrders;
  final List<Order> riderOrders;

  @override
  Future<void> placeOrder({
    required Order order,
    Duration timeout = const Duration(seconds: 15),
  }) async {}

  @override
  Stream<List<Order>> watchAvailableOrders() =>
      Stream<List<Order>>.value(availableOrders);

  @override
  Stream<List<Order>> watchRiderOrders(String uid) =>
      Stream<List<Order>>.value(riderOrders);
}
