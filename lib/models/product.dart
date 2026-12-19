/// A catalog item stored at `products/{id}`.
class Product {
  const Product({
    this.id = '',
    required this.name,
    required this.price,
    required this.unit,
    this.category = 'Other',
    this.weightKg = 1,
    this.active = true,
    this.imageUrl = '',
    this.description = '',
  });

  /// Firestore document ID. Empty for a not-yet-saved product.
  final String id;
  final String name;

  /// Price in rupees per [unit].
  final double price;

  /// Unit of measurement, e.g. kg, dozen, liter, packet.
  final String unit;

  final String category;

  /// Hidden shipping weight of one [unit], in kilograms.
  final double weightKg;

  final bool active;

  /// Optional photo URL (http/https), or empty to fall back to the neutral
  /// basket placeholder.
  final String imageUrl;

  /// Optional customer-facing description shown on the product page.
  final String description;

  Product copyWith({
    String? id,
    String? name,
    double? price,
    String? unit,
    String? category,
    double? weightKg,
    bool? active,
    String? imageUrl,
    String? description,
  }) {
    return Product(
      id: id ?? this.id,
      name: name ?? this.name,
      price: price ?? this.price,
      unit: unit ?? this.unit,
      category: category ?? this.category,
      weightKg: weightKg ?? this.weightKg,
      active: active ?? this.active,
      imageUrl: imageUrl ?? this.imageUrl,
      description: description ?? this.description,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'name': name,
      'price': price,
      'unit': unit,
      'category': category,
      'weightKg': weightKg,
      'active': active,
      'imageUrl': imageUrl,
      'description': description,
    };
  }

  factory Product.fromMap(String id, Map<String, dynamic> map) {
    final price = map['price'];
    final weight = map['weightKg'];
    final active = map['active'];
    return Product(
      id: id,
      name: _string(map['name']),
      price: price is num && price.isFinite ? price.toDouble() : 0,
      unit: _string(map['unit']),
      category: _string(map['category']).isEmpty
          ? 'Other'
          : _string(map['category']),
      weightKg: weight is num && weight.isFinite ? weight.toDouble() : 1,
      active: active is bool ? active : true,
      imageUrl: _string(map['imageUrl']),
      description: _string(map['description']),
    );
  }

  static String _string(dynamic value) => value is String ? value : '';
}
