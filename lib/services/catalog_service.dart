import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';

import '../models/product.dart';

/// Friendly failure raised by a [CatalogService].
class CatalogFailure implements Exception {
  const CatalogFailure(this.message);

  final String message;

  @override
  String toString() => message;
}

/// Dependency inversion boundary for the Firestore product catalog.
abstract class CatalogService {
  Stream<List<Product>> watchActiveProducts();

  Stream<List<Product>> watchAllProducts();

  Future<Product> addProduct(Product product);

  Future<void> updateProduct(Product product);

  Future<void> setActive(String id, bool active);

  /// Writes the starter catalog only when the collection is empty.
  Future<int> seedDefaults(List<Product> products);
}

/// Firestore implementation at `products/{id}`.
class FirestoreCatalogService implements CatalogService {
  FirestoreCatalogService(this._firestore);

  final FirebaseFirestore _firestore;

  CollectionReference<Map<String, dynamic>> get _products =>
      _firestore.collection('products');

  @override
  Stream<List<Product>> watchActiveProducts() {
    return _products
        .where('active', isEqualTo: true)
        .snapshots()
        .map(_toProducts);
  }

  @override
  Stream<List<Product>> watchAllProducts() {
    return _products.snapshots().map(_toProducts);
  }

  List<Product> _toProducts(QuerySnapshot<Map<String, dynamic>> snapshot) {
    final products = snapshot.docs
        .map((doc) => Product.fromMap(doc.id, doc.data()))
        .toList();
    products.sort(
      (a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()),
    );
    return products;
  }

  @override
  Future<Product> addProduct(Product product) async {
    try {
      final doc = _products.doc();
      final saved = product.copyWith(id: doc.id);
      await doc.set({
        ...saved.toMap(),
        'createdAt': FieldValue.serverTimestamp(),
        'updatedAt': FieldValue.serverTimestamp(),
      });
      return saved;
    } on FirebaseException catch (error) {
      throw CatalogFailure(_message(error, 'Could not save the product.'));
    }
  }

  @override
  Future<void> updateProduct(Product product) async {
    if (product.id.isEmpty) {
      throw const CatalogFailure('This product has no Firestore ID.');
    }
    try {
      await _products.doc(product.id).set({
        ...product.toMap(),
        'updatedAt': FieldValue.serverTimestamp(),
      }, SetOptions(merge: true));
    } on FirebaseException catch (error) {
      throw CatalogFailure(_message(error, 'Could not update the product.'));
    }
  }

  @override
  Future<void> setActive(String id, bool active) async {
    try {
      await _products.doc(id).set({
        'active': active,
        'updatedAt': FieldValue.serverTimestamp(),
      }, SetOptions(merge: true));
    } on FirebaseException catch (error) {
      throw CatalogFailure(
        _message(error, 'Could not change the product status.'),
      );
    }
  }

  @override
  Future<int> seedDefaults(List<Product> products) async {
    try {
      final existing = await _products.limit(1).get();
      if (existing.docs.isNotEmpty) {
        return 0;
      }
      final batch = _firestore.batch();
      for (final product in products) {
        final doc = product.id.isEmpty
            ? _products.doc()
            : _products.doc(product.id);
        batch.set(doc, {
          ...product.copyWith(id: doc.id).toMap(),
          'createdAt': FieldValue.serverTimestamp(),
          'updatedAt': FieldValue.serverTimestamp(),
        });
      }
      await batch.commit();
      return products.length;
    } on FirebaseException catch (error) {
      throw CatalogFailure(_message(error, 'Could not seed the catalog.'));
    }
  }

  String _message(FirebaseException error, String fallback) {
    if (error.code == 'permission-denied') {
      return 'Only an admin can change the catalog.';
    }
    if (error.code == 'unavailable') {
      return 'The store is unreachable right now. Check your connection.';
    }
    return fallback;
  }
}
