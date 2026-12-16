import 'product.dart';

/// One line in the in-memory cart. Lines are unique per product name.
class CartItem {
  const CartItem({required this.product, required this.quantity});

  final Product product;
  final double quantity;

  CartItem copyWithQuantity(double newQuantity) {
    return CartItem(product: product, quantity: newQuantity);
  }
}
