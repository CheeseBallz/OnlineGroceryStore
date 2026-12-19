import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';

import 'package:onlinegrocerystore/app_routes.dart';
import 'package:onlinegrocerystore/models/complaint.dart';
import 'package:onlinegrocerystore/models/user_profile.dart';
import 'package:onlinegrocerystore/providers/auth_provider.dart';
import 'package:onlinegrocerystore/screens/customer/submit_complaint_screen.dart';
import 'package:onlinegrocerystore/screens/customer/support_tab.dart';
import 'package:onlinegrocerystore/services/auth_service.dart';
import 'package:onlinegrocerystore/services/complaint_service.dart';
import 'package:onlinegrocerystore/theme/app_theme.dart';

const _faqQuestions = [
  'How do I place an order?',
  'What payment methods are supported?',
  'How is delivery charged?',
  'How do I set or reuse my delivery address?',
  'How do I track my order?',
];

void main() {
  testWidgets(
    'FAQ lists the five current questions and a complaint action beside Close',
    (tester) async {
      await _pumpSupport(tester);

      expect(find.text('Answers to five common questions'), findsOneWidget);

      await tester.tap(find.byKey(const ValueKey('support-faq-card')));
      await tester.pumpAndSettle();

      for (final question in _faqQuestions) {
        expect(find.text(question), findsOneWidget);
      }
      expect(find.textContaining('Cash on Delivery or Card'), findsNothing);
      expect(find.textContaining('Card payment is simulated'), findsNothing);
      expect(
        find.textContaining('Cash on Delivery (COD) is supported'),
        findsOneWidget,
      );
      expect(find.textContaining('total order weight'), findsOneWidget);
      expect(find.textContaining('number of distinct items'), findsOneWidget);
      expect(find.textContaining('20 km by road'), findsOneWidget);
      expect(find.textContaining('Previously saved address'), findsOneWidget);
      expect(find.textContaining('Orders tab'), findsOneWidget);

      expect(find.text('Close'), findsOneWidget);
      expect(
        find.byKey(const ValueKey('faq-submit-complaint')),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: find.byType(AlertDialog),
          matching: find.text('Submit a complaint'),
        ),
        findsOneWidget,
      );

      await tester.tap(find.text('Close'));
      await tester.pumpAndSettle();
      expect(find.byType(AlertDialog), findsNothing);
    },
  );

  testWidgets('FAQ complaint action opens the dedicated submission screen', (
    tester,
  ) async {
    final fixture = await _pumpSupport(tester);

    await tester.tap(find.byKey(const ValueKey('support-faq-card')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('faq-submit-complaint')));
    await tester.pumpAndSettle();

    expect(find.byType(AlertDialog), findsNothing);
    expect(find.byType(SubmitComplaintScreen), findsOneWidget);
    expect(find.text('Describe your issue'), findsOneWidget);
    expect(find.byKey(const ValueKey('complaint-field')), findsOneWidget);
    expect(find.text('Your complaints'), findsNothing);
    expect(fixture.service.submitCalls, 0);
  });

  testWidgets(
    'complaint submission validates, shows loading, returns a ticket code and keeps history on Support',
    (tester) async {
      final fixture = await _pumpSupport(
        tester,
        history: [
          Complaint(
            id: 'previous',
            uid: 'user-1',
            text: 'Previous issue',
            ticketCode: 'CMP-OLD00001',
            createdAt: DateTime(2026, 12, 18, 9, 30),
          ),
        ],
      );

      expect(find.text('Your complaints'), findsOneWidget);
      expect(find.text('Previous issue'), findsOneWidget);

      await tester.tap(find.byKey(const ValueKey('support-complaint-entry')));
      await tester.pumpAndSettle();
      expect(find.byType(SubmitComplaintScreen), findsOneWidget);

      await tester.tap(find.byKey(const ValueKey('complaint-submit')));
      await tester.pump();
      expect(find.text('Complaint or query cannot be empty.'), findsOneWidget);
      expect(fixture.service.submitCalls, 0);

      final pending = Completer<void>();
      fixture.service.pendingSubmit = pending;
      await tester.enterText(
        find.byKey(const ValueKey('complaint-field')),
        '  Missing item from my order  ',
      );
      await tester.tap(find.byKey(const ValueKey('complaint-submit')));
      await tester.pump();

      expect(fixture.service.submitCalls, 1);
      expect(fixture.service.submittedUid, 'user-1');
      expect(fixture.service.submittedText, 'Missing item from my order');
      expect(find.byType(CircularProgressIndicator), findsOneWidget);
      expect(
        find.textContaining('Complaint submitted. Ticket code:'),
        findsNothing,
      );

      pending.complete();
      await tester.pumpAndSettle();

      expect(
        find.text(
          'Complaint submitted. Ticket code: CMP-AB12CD34. '
          'Keep this code for follow-up.',
        ),
        findsOneWidget,
      );
      final field = tester.widget<TextFormField>(
        find.byKey(const ValueKey('complaint-field')),
      );
      expect(field.controller!.text, isEmpty);

      await tester.tap(find.byTooltip('Back'));
      await tester.pumpAndSettle();

      expect(find.byType(SubmitComplaintScreen), findsNothing);
      expect(find.text('Your complaints'), findsOneWidget);
      expect(find.text('Previous issue'), findsOneWidget);
    },
  );

  testWidgets('complaint failure is shown and keeps the entered text', (
    tester,
  ) async {
    final fixture = await _pumpSupport(tester);
    fixture.service.failureMessage = 'The store is unreachable right now. Check your connection and try again.';

    await tester.tap(find.byKey(const ValueKey('support-complaint-entry')));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const ValueKey('complaint-field')),
      'Late delivery',
    );
    await tester.tap(find.byKey(const ValueKey('complaint-submit')));
    await tester.pumpAndSettle();

    expect(
      find.text(
        'The store is unreachable right now. Check your connection and try again.',
      ),
      findsOneWidget,
    );
    final field = tester.widget<TextFormField>(
      find.byKey(const ValueKey('complaint-field')),
    );
    expect(field.controller!.text, 'Late delivery');
  });

  testWidgets('unexpected complaint failure shows the generic error', (
    tester,
  ) async {
    final fixture = await _pumpSupport(tester);
    fixture.service.failGenerically = true;

    await tester.tap(find.byKey(const ValueKey('support-complaint-entry')));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const ValueKey('complaint-field')),
      'Wrong item delivered',
    );
    await tester.tap(find.byKey(const ValueKey('complaint-submit')));
    await tester.pumpAndSettle();

    expect(
      find.text('Could not submit your complaint. Please try again.'),
      findsOneWidget,
    );
  });
}

Future<_SupportFixture> _pumpSupport(
  WidgetTester tester, {
  List<Complaint> history = const [],
}) async {
  tester.view.physicalSize = const Size(1080, 2400);
  tester.view.devicePixelRatio = 3.0;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);

  final authService = _FakeAuthService();
  final auth = AuthProvider(authService);
  authService.emit(const AuthUser(uid: 'user-1', email: 'test@example.com'));
  final service = _FakeComplaintService(history: history);
  addTearDown(() {
    auth.dispose();
    authService.dispose();
  });

  await tester.pumpWidget(
    MultiProvider(
      providers: [
        ChangeNotifierProvider<AuthProvider>.value(value: auth),
        Provider<ComplaintService>.value(value: service),
      ],
      child: MaterialApp(
        theme: AppTheme.light(),
        onGenerateRoute: AppRoutes.onGenerateRoute,
        home: const Scaffold(body: SupportTab()),
      ),
    ),
  );
  await tester.pumpAndSettle();
  return _SupportFixture(service: service);
}

class _SupportFixture {
  const _SupportFixture({required this.service});

  final _FakeComplaintService service;
}

class _FakeComplaintService extends ComplaintService {
  _FakeComplaintService({this.history = const []});

  final List<Complaint> history;
  Completer<void>? pendingSubmit;
  String? failureMessage;
  bool failGenerically = false;
  int submitCalls = 0;
  String? submittedUid;
  String? submittedText;
  String ticketCode = 'CMP-AB12CD34';

  @override
  Future<void> submitComplaint({
    required String uid,
    required String text,
    Duration timeout = const Duration(seconds: 15),
  }) async {}

  @override
  Future<String?> submitComplaintWithCode({
    required String uid,
    required String text,
    Duration timeout = const Duration(seconds: 15),
  }) async {
    submitCalls++;
    submittedUid = uid;
    submittedText = text;
    final pending = pendingSubmit;
    if (pending != null) {
      await pending.future;
    }
    if (failGenerically) {
      throw Exception('network failed');
    }
    final failure = failureMessage;
    if (failure != null) {
      throw ComplaintFailure(failure);
    }
    return ticketCode;
  }

  @override
  Stream<List<Complaint>> watchCustomerComplaints(String uid) =>
      Stream.value(history);
}

class _FakeAuthService extends AuthService {
  final _controller = StreamController<AuthUser?>.broadcast(sync: true);
  AuthUser? _currentUser;

  void emit(AuthUser? user) {
    _currentUser = user;
    _controller.add(user);
  }

  @override
  Stream<AuthUser?> get authStateChanges => _controller.stream;

  @override
  AuthUser? get currentUser => _currentUser;

  @override
  Future<AuthUser> signIn({
    required String email,
    required String password,
  }) async => _currentUser!;

  @override
  Future<AuthUser> signUp({
    required String name,
    required String email,
    required String username,
    required String password,
  }) async => _currentUser!;

  @override
  Future<void> signOut() async => emit(null);

  @override
  Future<void> sendPasswordResetEmail(String email) async {}

  @override
  Future<void> changePassword({
    required String currentPassword,
    required String newPassword,
  }) async {}

  @override
  Future<UserProfile?> fetchProfile(String uid) async {
    return const UserProfile(
      name: 'Test Customer',
      email: 'test@example.com',
      phone: '03001234567',
    );
  }

  @override
  Future<void> updatePhone({
    required String uid,
    required String phone,
  }) async {}

  void dispose() {
    _controller.close();
  }
}
