import 'package:flutter/material.dart';

import 'app_colors.dart';

/// Deterministic, neutral visual identity derived from a category name.
///
/// No category names, emojis or colors are hardcoded: any Firestore category
/// gets a stable pastel background, accessible foreground and initial.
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
