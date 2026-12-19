import 'package:flutter/material.dart';

import 'app_colors.dart';

/// Deterministic, neutral visual identity derived from a category name.
///
/// Any Firestore category gets a stable pastel background, accessible
/// foreground and initial. Icons are mapped from common grocery keywords with
/// a generic basket fallback so unknown categories still look intentional.
class CategoryStyle {
  const CategoryStyle({
    required this.initial,
    required this.background,
    required this.foreground,
  });

  /// Uppercase first letter of the category name, or `?` when empty.
  final String initial;

  final Color background;
  final Color foreground;
}

CategoryStyle categoryStyleFor(String category) {
  final label = category.trim();
  if (label.isEmpty) {
    return const CategoryStyle(
      initial: '?',
      background: AppColors.mint,
      foreground: AppColors.forestDark,
    );
  }

  final initial = String.fromCharCode(label.runes.first).toUpperCase();
  final hash = _hashCategory(label.toLowerCase());
  final hue = (hash % 360).toDouble();
  final background = HSLColor.fromAHSL(1, hue, 0.55, 0.94).toColor();
  final foreground = HSLColor.fromAHSL(1, hue, 0.52, 0.30).toColor();
  return CategoryStyle(
    initial: initial,
    background: background,
    foreground: foreground,
  );
}

/// Picks a recognizable grocery icon for a category, falling back to a basket
/// when the category is unknown or custom.
IconData categoryIconFor(String category) {
  final value = category.trim().toLowerCase();
  if (value.isEmpty) {
    return Icons.shopping_basket_rounded;
  }
  bool has(String keyword) => value.contains(keyword);

  if (has('fruit') || has('produce')) return Icons.eco_rounded;
  if (has('veg') || has('salad')) return Icons.grass_rounded;
  if (has('dairy') ||
      has('milk') ||
      has('egg') ||
      has('cheese') ||
      has('butter') ||
      has('yogurt')) {
    return Icons.egg_alt_rounded;
  }
  if (has('bak') || has('bread')) return Icons.bakery_dining_rounded;
  if (has('meat') ||
      has('chicken') ||
      has('poultry') ||
      has('fish') ||
      has('seafood') ||
      has('mutton') ||
      has('beef')) {
    return Icons.set_meal_rounded;
  }
  if (has('snack') ||
      has('chip') ||
      has('sweet') ||
      has('candy') ||
      has('choc') ||
      has('biscuit')) {
    return Icons.cake_rounded;
  }
  if (has('bever') ||
      has('drink') ||
      has('juice') ||
      has('tea') ||
      has('coffee') ||
      has('water') ||
      has('soda')) {
    return Icons.local_cafe_rounded;
  }
  if (has('frozen') || has('ice cream') || has('icecream')) {
    return Icons.ac_unit_rounded;
  }
  if (has('baby') || has('kid') || has('infant')) {
    return Icons.child_care_rounded;
  }
  if (has('pet') || has('animal')) return Icons.pets_rounded;
  if (has('house') || has('clean') || has('laundry') || has('detergent')) {
    return Icons.cleaning_services_rounded;
  }
  if (has('personal') ||
      has('beauty') ||
      has('care') ||
      has('hygiene') ||
      has('health') ||
      has('pharma')) {
    return Icons.spa_rounded;
  }
  if (has('pantry') ||
      has('staple') ||
      has('grain') ||
      has('rice') ||
      has('oil') ||
      has('spice') ||
      has('flour') ||
      has('sugar')) {
    return Icons.rice_bowl_rounded;
  }
  return Icons.shopping_basket_rounded;
}

/// Stable FNV-1a hash so the generated palette never depends on Dart's
/// randomized [String.hashCode].
int _hashCategory(String value) {
  var hash = 0x811C9DC5;
  for (final codeUnit in value.codeUnits) {
    hash ^= codeUnit;
    hash = (hash * 0x01000193) & 0xFFFFFFFF;
  }
  return hash;
}
