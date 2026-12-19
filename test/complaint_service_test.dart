import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:onlinegrocerystore/services/complaint_service.dart';

void main() {
  late FakeFirebaseFirestore firestore;
  late FirestoreComplaintService service;

  setUp(() {
    firestore = FakeFirebaseFirestore();
    service = FirestoreComplaintService(firestore);
  });

  test(
    'submits a complaint with a stable ticket code and safe fields',
    () async {
      final code = await service.submitComplaintWithCode(
        uid: 'user-1',
        text: '  Missing item in my bag  ',
      );

      expect(code, matches(RegExp(r'^CMP-[A-Z0-9]{8}$')));

      final snapshot = await firestore.collection('complaints').get();
      expect(snapshot.docs, hasLength(1));
      final data = snapshot.docs.single.data();
      expect(data.keys.toSet(), {
        'uid',
        'text',
        'ticketCode',
        'resolved',
        'createdAt',
      });
      expect(data['uid'], 'user-1');
      expect(data['text'], 'Missing item in my bag');
      expect(data['ticketCode'], code);
      expect(data['resolved'], isFalse);
      expect(data['createdAt'], isA<Timestamp>());

      final complaints = await service.watchCustomerComplaints('user-1').first;
      expect(complaints, hasLength(1));
      expect(complaints.single.displayCode(99), code);
    },
  );

  test('rejects empty and overly long complaints before writing', () async {
    await expectLater(
      service.submitComplaintWithCode(uid: 'user-1', text: '   '),
      throwsA(isA<ComplaintFailure>()),
    );
    await expectLater(
      service.submitComplaintWithCode(uid: 'user-1', text: 'a' * 501),
      throwsA(isA<ComplaintFailure>()),
    );

    expect((await firestore.collection('complaints').get()).docs, isEmpty);
  });

  test('marking resolved writes server state', () async {
    final code = await service.submitComplaintWithCode(
      uid: 'user-1',
      text: 'Late delivery',
    );
    expect(code, isNotNull);
    final doc = (await firestore.collection('complaints').get()).docs.single;

    await service.markResolved(doc.id);

    final updated = await firestore.collection('complaints').doc(doc.id).get();
    expect(updated.data()!['resolved'], isTrue);
    expect(updated.data()!['resolvedAt'], isA<Timestamp>());
  });
}
