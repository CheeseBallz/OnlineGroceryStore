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

  /// Optional photo URL (http/https), bundled `assets/...` path, or empty to
  /// fall back to the bundled seed photo / category icon tile.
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
    return Product(
      id: id,
      name: map['name'] as String? ?? '',
      price: (map['price'] as num?)?.toDouble() ?? 0,
      unit: map['unit'] as String? ?? '',
      category: map['category'] as String? ?? 'Other',
      weightKg: (map['weightKg'] as num?)?.toDouble() ?? 1,
      active: map['active'] as bool? ?? true,
      imageUrl: map['imageUrl'] as String? ?? '',
      description: map['description'] as String? ?? '',
    );
  }
}
