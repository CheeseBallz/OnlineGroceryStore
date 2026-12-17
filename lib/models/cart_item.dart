import 'product.dart';

/// One line in the in-memory cart. Lines are unique per product.
class CartItem {
  const CartItem({required this.product, required this.quantity});

  final Product product;
  final double quantity;

  /// Shipping weight of this line, in kilograms.
  double get weightKg => product.weightKg * quantity;

  CartItem copyWithQuantity(double newQuantity) {
    return CartItem(product: product, quantity: newQuantity);
  }
}
