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

  /// Permanently removes a product document. Past orders keep item snapshots.
  Future<void> deleteProduct(String id) => throw UnimplementedError();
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
    final products = <Product>[];
    for (final doc in snapshot.docs) {
      try {
        products.add(Product.fromMap(doc.id, doc.data()));
      } catch (_) {
        // Isolate a malformed product document instead of breaking the
        // customer/admin catalog stream.
      }
    }
    products.sort(
      (a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()),
    );
    return products;
  }

  /// Trims free-text fields and validates the exact constraints enforced by
  /// Firestore rules so admin writes fail with a friendly message.
  Product _prepare(Product product) {
    final name = product.name.trim();
    final unit = product.unit.trim();
    final category = product.category.trim();
    final imageUrl = product.imageUrl.trim();
    final description = product.description.trim();

    if (name.isEmpty || name.length > 100) {
      throw const CatalogFailure('Product name must be 1 to 100 characters.');
    }
    if (!product.price.isFinite ||
        product.price <= 0 ||
        product.price > 1000000) {
      throw const CatalogFailure(
        'Price must be greater than 0 and at most Rs. 1,000,000.',
      );
    }
    if (unit.isEmpty || unit.length > 30) {
      throw const CatalogFailure('Unit must be 1 to 30 characters.');
    }
    if (category.isEmpty || category.length > 50) {
      throw const CatalogFailure('Category must be 1 to 50 characters.');
    }
    if (!product.weightKg.isFinite ||
        product.weightKg <= 0 ||
        product.weightKg > 1000) {
      throw const CatalogFailure('Weight must be between 0 and 1000 kg.');
    }
    if (imageUrl.isNotEmpty && !_isHttpUrl(imageUrl)) {
      throw const CatalogFailure(
        'Image URL must start with http:// or https://.',
      );
    }
    if (imageUrl.length > 500) {
      throw const CatalogFailure('Image URL cannot exceed 500 characters.');
    }
    if (description.length > 1000) {
      throw const CatalogFailure('Description cannot exceed 1000 characters.');
    }
    return product.copyWith(
      name: name,
      unit: unit,
      category: category,
      imageUrl: imageUrl,
      description: description,
    );
  }

  bool _isHttpUrl(String value) {
    return value.startsWith('http://') || value.startsWith('https://');
  }

  @override
  Future<Product> addProduct(Product product) async {
    final prepared = _prepare(product);
    try {
      final doc = _products.doc();
      final saved = prepared.copyWith(id: doc.id);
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
    if (product.id.trim().isEmpty) {
      throw const CatalogFailure('This product has no Firestore ID.');
    }
    final prepared = _prepare(product);
    try {
      await _products.doc(prepared.id).set({
        ...prepared.toMap(),
        'updatedAt': FieldValue.serverTimestamp(),
      }, SetOptions(merge: true));
    } on FirebaseException catch (error) {
      throw CatalogFailure(_message(error, 'Could not update the product.'));
    }
  }

  @override
  Future<void> setActive(String id, bool active) async {
    if (id.trim().isEmpty) {
      throw const CatalogFailure('This product has no Firestore ID.');
    }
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
  Future<void> deleteProduct(String id) async {
    if (id.trim().isEmpty) {
      throw const CatalogFailure('This product has no Firestore ID.');
    }
    try {
      await _products.doc(id).delete();
    } on FirebaseException catch (error) {
      throw CatalogFailure(_message(error, 'Could not delete the product.'));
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
