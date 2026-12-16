/// A catalog item. The 20 products are hardcoded in `data/catalog.dart`.
class Product {
  const Product({required this.name, required this.price, required this.unit});

  final String name;

  /// Price in rupees per [unit].
  final double price;

  /// Unit of measurement, e.g. kg, dozen, liter, packet.
  final String unit;
}
