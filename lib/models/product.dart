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

  Product copyWith({
    String? id,
    String? name,
    double? price,
    String? unit,
    String? category,
    double? weightKg,
    bool? active,
  }) {
    return Product(
      id: id ?? this.id,
      name: name ?? this.name,
      price: price ?? this.price,
      unit: unit ?? this.unit,
      category: category ?? this.category,
      weightKg: weightKg ?? this.weightKg,
      active: active ?? this.active,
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
    );
  }
}
