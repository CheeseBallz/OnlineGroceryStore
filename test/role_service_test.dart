import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:onlinegrocerystore/models/role_models.dart';
import 'package:onlinegrocerystore/services/role_service.dart';

void main() {
  late FakeFirebaseFirestore firestore;
  late FirestoreRoleService service;

  setUp(() {
    firestore = FakeFirebaseFirestore();
    service = FirestoreRoleService(firestore);
  });

  RiderApplication application({
    String uid = 'rider-1',
    String name = 'Rider One',
    RiderApplicationStatus status = RiderApplicationStatus.pending,
  }) {
    return RiderApplication(
      uid: uid,
      name: name,
      email: '$uid@example.com',
      phone: '03001234567',
      cnic: '12345-1234567-1',
      licenseNumber: 'LIC-1234',
      vehicleNumber: 'ABC-123',
      status: status,
    );
  }

  Future<void> createPending(RiderApplication app) async {
    await firestore.collection('riderRequests').doc(app.uid).set({
      ...app.toMap(),
      'status': 'pending',
      'createdAt': DateTime(2026, 1, 1),
    });
  }

  test('pending application resolves as pending rider access', () async {
    await createPending(application());

    final access = await service.resolveAccess('rider-1');

    expect(access.isPendingRider, isTrue);
    expect(access.isRider, isFalse);
    expect(access.isCustomer, isFalse);
    expect(access.isAdmin, isFalse);
  });

  test('approval writes role and request, then resolves as rider', () async {
    final app = application();
    await createPending(app);

    await service.approveRider(application: app, adminUid: 'admin-1');

    final role = await firestore.collection('roles').doc('rider-1').get();
    expect(role.data()!['role'], 'rider');
    expect(role.data()!['active'], isTrue);

    final request = await firestore
        .collection('riderRequests')
        .doc('rider-1')
        .get();
    expect(request.data()!['status'], 'approved');
    expect(request.data()!['reviewedBy'], 'admin-1');

    final access = await service.resolveAccess('rider-1');
    expect(access.isRider, isTrue);
    expect(access.isPendingRider, isFalse);
    expect(access.isCustomer, isFalse);
  });

  test('rejected rider can reapply and becomes pending again', () async {
    final app = application();
    await createPending(app);
    await service.rejectRider(application: app, adminUid: 'admin-1');

    var access = await service.resolveAccess('rider-1');
    expect(access.isRejectedRider, isTrue);

    await service.reapplyRider(
      RiderApplication(
        uid: 'rider-1',
        name: 'Rider One Updated',
        email: app.email,
        phone: '0300-123 4567',
        cnic: '12345-1234567-1',
        licenseNumber: ' LIC-5678 ',
        vehicleNumber: ' XYZ-789 ',
      ),
    );

    final request = await firestore
        .collection('riderRequests')
        .doc('rider-1')
        .get();
    expect(request.data()!['name'], 'Rider One Updated');
    expect(request.data()!['phone'], '03001234567');
    expect(request.data()!['cnic'], '1234512345671');
    expect(request.data()!['licenseNumber'], 'LIC-5678');
    expect(request.data()!['vehicleNumber'], 'XYZ-789');
    expect(request.data()!['status'], 'pending');
    expect(request.data()!['reviewedBy'], isNull);
    expect(request.data()!['reviewedAt'], isNull);

    access = await service.resolveAccess('rider-1');
    expect(access.isPendingRider, isTrue);
  });

  test('reapply is rejected for applications that are not rejected', () async {
    final app = application();
    await createPending(app);

    await expectLater(
      service.reapplyRider(application(uid: 'rider-1', name: 'Changed Name')),
      throwsA(
        isA<RoleFailure>().having(
          (failure) => failure.message,
          'message',
          contains('Only a rejected application'),
        ),
      ),
    );

    final request = await firestore
        .collection('riderRequests')
        .doc('rider-1')
        .get();
    expect(request.data()!['name'], 'Rider One');
    expect(request.data()!['status'], 'pending');
  });

  test('reapply validates normalized rider fields before writing', () async {
    final app = application();
    await createPending(app);
    await service.rejectRider(application: app, adminUid: 'admin-1');

    await expectLater(
      service.reapplyRider(
        RiderApplication(
          uid: 'rider-1',
          name: 'Rider One',
          email: app.email,
          phone: '03001234567',
          cnic: '12345',
          licenseNumber: 'LIC-1234',
          vehicleNumber: 'ABC-123',
        ),
      ),
      throwsA(
        isA<RoleFailure>().having(
          (failure) => failure.message,
          'message',
          contains('13 digits'),
        ),
      ),
    );

    final request = await firestore
        .collection('riderRequests')
        .doc('rider-1')
        .get();
    expect(request.data()!['status'], 'rejected');
  });

  test('disabling a rider updates both docs and resolves disabled', () async {
    final app = application();
    await createPending(app);
    await service.approveRider(application: app, adminUid: 'admin-1');

    await service.setRiderActive(uid: 'rider-1', active: false);

    final role = await firestore.collection('roles').doc('rider-1').get();
    expect(role.data()!['active'], isFalse);
    final request = await firestore
        .collection('riderRequests')
        .doc('rider-1')
        .get();
    expect(request.data()!['active'], isFalse);

    final access = await service.resolveAccess('rider-1');
    expect(access.isDisabled, isTrue);
    expect(access.isRider, isFalse);
  });

  test(
    'approved rider stream lists active flag and fetchApplication works',
    () async {
      final app = application();
      await createPending(app);
      await service.approveRider(application: app, adminUid: 'admin-1');

      final riders = await service.watchApprovedRiders().first;
      expect(riders, hasLength(1));
      expect(riders.single.uid, 'rider-1');
      expect(riders.single.active, isTrue);

      final fetched = await service.fetchApplication('rider-1');
      expect(fetched, isNotNull);
      expect(fetched!.name, 'Rider One');
      expect(fetched.status, RiderApplicationStatus.approved);
    },
  );

  test('rider can toggle online availability after approval', () async {
    final app = application();
    await createPending(app);
    await service.approveRider(application: app, adminUid: 'admin-1');

    var watched = await service.watchApplication('rider-1').first;
    expect(watched, isNotNull);
    expect(watched!.isOnline, isFalse);

    await service.setRiderOnline(uid: 'rider-1', online: true);

    watched = await service.watchApplication('rider-1').first;
    expect(watched!.isOnline, isTrue);
    final request = await firestore
        .collection('riderRequests')
        .doc('rider-1')
        .get();
    expect(request.data()!['isOnline'], isTrue);

    await service.setRiderOnline(uid: 'rider-1', online: false);

    watched = await service.watchApplication('rider-1').first;
    expect(watched!.isOnline, isFalse);
  });

  test('rider cannot go offline with an active delivery', () async {
    final app = application();
    await createPending(app);
    await service.approveRider(application: app, adminUid: 'admin-1');
    await service.setRiderOnline(uid: 'rider-1', online: true);

    await firestore.collection('orders').doc('TRK000000000001').set({
      'riderId': 'rider-1',
      'status': 'assigned',
    });

    await expectLater(
      service.setRiderOnline(uid: 'rider-1', online: false),
      throwsA(isA<RoleFailure>()),
    );
    var watched = await service.watchApplication('rider-1').first;
    expect(watched!.isOnline, isTrue);

    await firestore.collection('orders').doc('TRK000000000001').update({
      'status': 'delivered',
    });
    await service.setRiderOnline(uid: 'rider-1', online: false);
    watched = await service.watchApplication('rider-1').first;
    expect(watched!.isOnline, isFalse);
  });

  test('watchAccess emits pending then rider after approval', () async {
    final app = application();
    await createPending(app);

    final emissions = <UserAccess>[];
    final subscription = service.watchAccess('rider-1').listen(emissions.add);
    await Future<void>.delayed(Duration.zero);

    expect(emissions.last.isPendingRider, isTrue);

    await service.approveRider(application: app, adminUid: 'admin-1');
    await Future<void>.delayed(Duration.zero);

    expect(emissions.last.isRider, isTrue);

    await subscription.cancel();
  });
}
