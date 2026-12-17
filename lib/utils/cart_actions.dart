import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/product.dart';
import '../providers/cart_provider.dart';

double _round2(double value) => (value * 100).round() / 100;

/// Next lower quantity offered by steppers (whole steps, then common decimals).
double? cartStepDown(double quantity) {
  if (quantity > 1.000001) {
    return _round2(quantity - 1);
  }
  if (quantity > 0.500001) {
    return 0.5;
  }
  if (quantity > 0.250001) {
    return 0.25;
  }
  return null;
}

/// Next higher quantity offered by steppers, clamped to the 100 limit.
double? cartStepUp(double quantity) {
  final next = quantity < 1 ? 1.0 : _round2(quantity + 1);
  if (next > 100) {
    return null;
  }
  return next;
}

/// Updates a cart line's quantity using only the existing [CartProvider] API.
///
/// Increments go through [CartProvider.addItem] with the delta; reductions
/// remove the line and re-add it at the new quantity.
bool updateCartQuantity(
  BuildContext context,
  Product product,
  double newQuantity,
) {
  final cart = context.read<CartProvider>();
  final existing = cart.itemFor(product);
  if (existing == null) {
    return false;
  }
  final target = _round2(newQuantity);
  if (target <= 0) {
    cart.removeItem(product);
    return true;
  }
  if (target > 100 + 1e-9) {
    return false;
  }
  if ((target - existing.quantity).abs() < 1e-9) {
    return true;
  }
  if (target > existing.quantity) {
    return cart.addItem(product, _round2(target - existing.quantity));
  }
  final previous = existing.quantity;
  cart.removeItem(product);
  final ok = cart.addItem(product, target);
  if (!ok) {
    cart.addItem(product, previous);
  }
  return ok;
}
