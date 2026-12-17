import 'package:flutter/material.dart';

/// Visual identity for a product category: an emoji glyph plus soft pastel
/// background/foreground colors. Used by product image fallbacks, category
/// tiles and tags.
class CategoryStyle {
  const CategoryStyle({
    required this.emoji,
    required this.background,
    required this.foreground,
  });

  final String emoji;
  final Color background;
  final Color foreground;
}

const Map<String, CategoryStyle> _categoryStyles = {
  'fruits': CategoryStyle(
    emoji: '🍎',
    background: Color(0xFFFFF0E1),
    foreground: Color(0xFFDD7A2B),
  ),
  'vegetables': CategoryStyle(
    emoji: '🥬',
    background: Color(0xFFE9F6E3),
    foreground: Color(0xFF3E8F33),
  ),
  'dairy': CategoryStyle(
    emoji: '🥛',
    background: Color(0xFFE9F2FB),
    foreground: Color(0xFF3F7EC4),
  ),
  'bakery': CategoryStyle(
    emoji: '🍞',
    background: Color(0xFFFAF0E1),
    foreground: Color(0xFFB0713A),
  ),
  'meat': CategoryStyle(
    emoji: '🍖',
    background: Color(0xFFFCECE9),
    foreground: Color(0xFFC9564A),
  ),
  'pantry': CategoryStyle(
    emoji: '🥫',
    background: Color(0xFFF4F1E3),
    foreground: Color(0xFF8B7B3E),
  ),
};

const CategoryStyle _defaultCategoryStyle = CategoryStyle(
  emoji: '🛒',
  background: Color(0xFFEDF3E7),
  foreground: Color(0xFF547A46),
);

CategoryStyle categoryStyleFor(String category) {
  return _categoryStyles[category.trim().toLowerCase()] ??
      _defaultCategoryStyle;
}
