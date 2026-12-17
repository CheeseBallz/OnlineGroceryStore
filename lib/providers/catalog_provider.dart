import 'dart:async';

import 'package:flutter/foundation.dart';

import '../models/product.dart';
import '../services/catalog_service.dart';

/// Live, read-only customer catalog stream from Firestore.
///
/// The provider starts only after a user is signed in, because Firestore rules
/// require authentication to read products.
class CatalogProvider extends ChangeNotifier {
  CatalogProvider(this._catalogService);

  final CatalogService _catalogService;
  StreamSubscription<List<Product>>? _subscription;
  String? _uid;

  List<Product> _products = const <Product>[];
  bool _isLoading = false;
  String? _errorMessage;
  bool _disposed = false;

  List<Product> get products => _products;
  bool get isLoading => _isLoading;
  String? get errorMessage => _errorMessage;

  void setCurrentUser(String? uid) {
    if (_uid == uid) {
      return;
    }
    _uid = uid;
    _subscription?.cancel();
    _subscription = null;
    _products = const <Product>[];
    _errorMessage = null;
    if (uid == null) {
      _isLoading = false;
      _notify();
      return;
    }
    _subscribe();
  }

  void _subscribe() {
    _subscription?.cancel();
    _isLoading = true;
    _errorMessage = null;
    _notify();
    _subscription = _catalogService.watchActiveProducts().listen(
      (products) {
        _products = products;
        _isLoading = false;
        _errorMessage = null;
        _notify();
      },
      onError: (Object error) {
        _isLoading = false;
        _errorMessage =
            'Could not load the catalog. Check your connection and retry.';
        _notify();
      },
    );
  }

  void refresh() {
    if (_uid != null) {
      _subscribe();
    }
  }

  void _notify() {
    if (!_disposed) {
      notifyListeners();
    }
  }

  @override
  void dispose() {
    _disposed = true;
    _subscription?.cancel();
    super.dispose();
  }
}
