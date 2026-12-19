import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';

import 'package:onlinegrocerystore/models/complaint.dart';
import 'package:onlinegrocerystore/models/user_profile.dart';
import 'package:onlinegrocerystore/screens/admin/admin_complaints.dart';
import 'package:onlinegrocerystore/services/auth_service.dart';
import 'package:onlinegrocerystore/services/complaint_service.dart';
import 'package:onlinegrocerystore/theme/app_theme.dart';

void main() {
  Widget wrapScreen(ComplaintService complaints, [AuthService? auth]) {
    return MultiProvider(
      providers: [
        Provider<ComplaintService>.value(value: complaints),
        Provider<AuthService>.value(value: auth ?? _FakeAuthService()),
      ],
      child: MaterialApp(
        theme: AppTheme.light(),
        home: const AdminComplaintsScreen(),
      ),
    );
  }

  testWidgets(
    'admin complaints are numbered and open an independent detail page',
    (tester) async {
      tester.view.physicalSize = const Size(1080, 2400);
      tester.view.devicePixelRatio = 3.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final service = _FakeComplaintService([
        Complaint(
          id: 'first',
          uid: 'customer-a',
          text: 'The delivery was late.',
          createdAt: DateTime(2026, 12, 1, 10, 30),
        ),
        Complaint(
          id: 'second',
          uid: 'customer-b',
          text: 'A product was missing from my bag.',
          createdAt: DateTime(2026, 12, 2, 11, 0),
        ),
      ]);

      await tester.pumpWidget(wrapScreen(service));
      await tester.pumpAndSettle();

      expect(find.text('#1'), findsOneWidget);
      expect(find.text('#2'), findsOneWidget);
      expect(find.text('The delivery was late.'), findsOneWidget);
      expect(find.text('A product was missing from my bag.'), findsOneWidget);

      await tester.tap(find.text('#1'));
      await tester.pumpAndSettle();

      expect(find.text('Complaint #1'), findsWidgets);
      expect(find.text('The delivery was late.'), findsOneWidget);
      expect(find.text('Mark resolved'), findsOneWidget);

      await tester.tap(find.text('Mark resolved'));
      await tester.pumpAndSettle();

      expect(service.resolvedIds, ['first']);
      expect(
        find.text('This complaint has been marked resolved.'),
        findsOneWidget,
      );
      expect(find.text('Mark resolved'), findsNothing);
    },
  );

  testWidgets('stable ticket codes are shown in the list and detail page', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 3.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final service = _FakeComplaintService([
      Complaint(
        id: 'first',
        uid: 'customer-a',
        text: 'The delivery was late.',
        ticketCode: 'CMP-AB12CD34',
        createdAt: DateTime(2026, 12, 1, 10, 30),
      ),
    ]);

    await tester.pumpWidget(wrapScreen(service));
    await tester.pumpAndSettle();

    expect(find.text('CMP-AB12CD34'), findsOneWidget);
    expect(find.text('#1'), findsNothing);

    await tester.tap(find.text('CMP-AB12CD34'));
    await tester.pumpAndSettle();

    expect(find.text('Complaint CMP-AB12CD34'), findsWidgets);
    expect(find.text('CMP-AB12CD34'), findsWidgets);
    expect(find.text('Complaint #1'), findsNothing);
  });

  testWidgets('filters keep legacy complaint numbers stable', (tester) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 3.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final service = _FakeComplaintService([
      Complaint(
        id: 'resolved-first',
        uid: 'customer-a',
        text: 'Resolved issue.',
        resolved: true,
        createdAt: DateTime(2026, 12, 1),
      ),
      Complaint(
        id: 'open',
        uid: 'customer-b',
        text: 'Open issue.',
        createdAt: DateTime(2026, 12, 2),
      ),
    ]);

    await tester.pumpWidget(wrapScreen(service));
    await tester.pumpAndSettle();

    expect(find.text('All (2)'), findsOneWidget);
    expect(find.text('Unresolved (1)'), findsOneWidget);
    expect(find.text('Resolved (1)'), findsOneWidget);
    expect(find.text('#2'), findsOneWidget);
    expect(find.text('#1'), findsNothing);
    expect(find.text('Open issue.'), findsOneWidget);
    expect(find.text('Resolved issue.'), findsNothing);

    await tester.tap(find.text('All (2)'));
    await tester.pumpAndSettle();

    expect(find.text('#1'), findsOneWidget);
    expect(find.text('#2'), findsOneWidget);
    expect(find.text('Resolved issue.'), findsOneWidget);
    expect(find.text('Open issue.'), findsOneWidget);

    await tester.tap(find.text('Resolved (1)'));
    await tester.pumpAndSettle();

    expect(find.text('#1'), findsOneWidget);
    expect(find.text('#2'), findsNothing);
    expect(find.text('Resolved issue.'), findsOneWidget);
    expect(find.text('Open issue.'), findsNothing);
  });

  testWidgets('complaint detail copies its ticket code and customer email', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final copied = <String>[];
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
      if (call.method == 'Clipboard.setData') {
        final arguments = call.arguments as Map<dynamic, dynamic>;
        copied.add(arguments['text'] as String);
      }
      return null;
    });
    addTearDown(
      () => messenger.setMockMethodCallHandler(SystemChannels.platform, null),
    );

    final service = _FakeComplaintService([
      Complaint(
        id: 'first',
        uid: 'customer-a',
        text: 'The delivery was late.',
        ticketCode: 'CMP-AB12CD34',
        createdAt: DateTime(2026, 12, 1, 10, 30),
      ),
    ]);

    await tester.pumpWidget(wrapScreen(service));
    await tester.pumpAndSettle();
    expect(find.text('Customer: customer.a@gmail.com'), findsOneWidget);
    await tester.tap(find.text('CMP-AB12CD34'));
    await tester.pumpAndSettle();
    expect(find.text('Customer email'), findsOneWidget);
    expect(find.text('customer.a@gmail.com'), findsOneWidget);

    await tester.tap(find.byTooltip('Copy ticket code'));
    await tester.pumpAndSettle();
    expect(copied, ['CMP-AB12CD34']);
    expect(find.text('Ticket code copied.'), findsOneWidget);

    tester
        .state<ScaffoldMessengerState>(find.byType(ScaffoldMessenger))
        .clearSnackBars();
    await tester.pumpAndSettle();

    await tester.tap(find.byTooltip('Copy customer email'));
    await tester.pumpAndSettle();
    expect(copied, ['CMP-AB12CD34', 'customer.a@gmail.com']);
    expect(find.text('Customer email copied.'), findsOneWidget);
  });
}

class _FakeAuthService extends AuthService {
  final Map<String, UserProfile> _profiles = const {
    'customer-a': UserProfile(
      name: 'Customer A',
      email: 'customer.a@gmail.com',
    ),
    'customer-b': UserProfile(
      name: 'Customer B',
      email: 'customer.b@gmail.com',
    ),
  };

  @override
  Stream<AuthUser?> get authStateChanges => const Stream<AuthUser?>.empty();

  @override
  AuthUser? get currentUser => null;

  @override
  Future<UserProfile?> fetchProfile(String uid) async => _profiles[uid];

  @override
  Future<AuthUser> signIn({required String email, required String password}) =>
      throw UnimplementedError();

  @override
  Future<void> signOut() => throw UnimplementedError();

  @override
  Future<AuthUser> signUp({
    required String name,
    required String email,
    required String username,
    required String password,
  }) => throw UnimplementedError();

  @override
  Future<void> sendPasswordResetEmail(String email) =>
      throw UnimplementedError();

  @override
  Future<void> changePassword({
    required String currentPassword,
    required String newPassword,
  }) => throw UnimplementedError();
}

class _FakeComplaintService extends ComplaintService {
  _FakeComplaintService(this.complaints);

  final List<Complaint> complaints;
  final List<String> resolvedIds = [];

  @override
  Future<void> submitComplaint({
    required String uid,
    required String text,
    Duration timeout = const Duration(seconds: 15),
  }) async {}

  @override
  Stream<List<Complaint>> watchAllComplaints() => Stream.value(complaints);

  @override
  Future<void> markResolved(String id) async {
    resolvedIds.add(id);
  }
}
