import 'package:flutter/material.dart';

import '../models/product.dart';
import '../theme/category_style.dart';

/// Starter catalog IDs that may ship with a bundled photo at
/// `assets/products/<id>.png`.
const Set<String> seedProductIds = {
  'apple',
  'banana',
  'milk',
  'bread',
  'rice',
  'eggs',
  'chicken',
  'tomato',
  'tea',
  'oil',
  'sugar',
  'salt',
  'butter',
  'cheese',
  'onion',
  'potato',
  'orange',
  'coffee',
  'fish',
  'meat',
};

/// Product picture with graceful fallbacks.
///
/// Resolution order:
/// 1. Admin-entered `imageUrl` when it is an http(s) URL or an `assets/` path.
/// 2. Bundled photo `assets/products/<id>.png` for starter products.
/// 3. Category emoji tile (always works, even offline).
class ProductImage extends StatelessWidget {
  const ProductImage({
    super.key,
    required this.product,
    this.size,
    this.width,
    this.height,
    this.radius = 20,
    this.fit = BoxFit.contain,
    this.padding = 0,
    this.background,
  });

  final Product product;
  final double? size;
  final double? width;
  final double? height;
  final double radius;
  final BoxFit fit;
  final double padding;
  final Color? background;

  @override
  Widget build(BuildContext context) {
    final resolvedWidth = width ?? size;
    final resolvedHeight = height ?? size;
    final url = product.imageUrl.trim();

    if (url.startsWith('http://') || url.startsWith('https://')) {
      return ClipRRect(
        borderRadius: BorderRadius.circular(radius),
        child: Container(
          width: resolvedWidth,
          height: resolvedHeight,
          color: background ?? const Color(0xFFF7F9F4),
          child: Image.network(
            url,
            fit: fit,
            width: resolvedWidth,
            height: resolvedHeight,
            errorBuilder: (_, _, _) => _Fallback(
              product: product,
              size: size,
              width: width,
              height: height,
              radius: radius,
              background: background,
            ),
            loadingBuilder: (context, child, progress) {
              if (progress == null) {
                return child;
              }
              return _Fallback(
                product: product,
                size: size,
                width: width,
                height: height,
                radius: radius,
                background: background,
              );
            },
          ),
        ),
      );
    }

    if (url.startsWith('assets/')) {
      return ClipRRect(
        borderRadius: BorderRadius.circular(radius),
        child: Container(
          width: resolvedWidth,
          height: resolvedHeight,
          color: background ?? Colors.white,
          padding: EdgeInsets.all(padding),
          child: Image.asset(
            url,
            fit: fit,
            width: resolvedWidth,
            height: resolvedHeight,
            errorBuilder: (_, _, _) => _Fallback(
              product: product,
              size: size,
              width: width,
              height: height,
              radius: radius,
              background: background,
            ),
          ),
        ),
      );
    }

    if (seedProductIds.contains(product.id)) {
      return ClipRRect(
        borderRadius: BorderRadius.circular(radius),
        child: Container(
          width: resolvedWidth,
          height: resolvedHeight,
          color: background ?? const Color(0xFFF7F9F4),
          padding: EdgeInsets.all(padding),
          child: Image.asset(
            'assets/products/${product.id}.png',
            fit: fit,
            width: resolvedWidth,
            height: resolvedHeight,
            errorBuilder: (_, _, _) => _Fallback(
              product: product,
              size: size,
              width: width,
              height: height,
              radius: radius,
              background: background,
            ),
          ),
        ),
      );
    }

    return _Fallback(
      product: product,
      size: size,
      width: width,
      height: height,
      radius: radius,
      background: background,
    );
  }
}

class _Fallback extends StatelessWidget {
  const _Fallback({
    required this.product,
    this.size,
    this.width,
    this.height,
    required this.radius,
    this.background,
  });

  final Product product;
  final double? size;
  final double? width;
  final double? height;
  final double radius;
  final Color? background;

  @override
  Widget build(BuildContext context) {
    final style = categoryStyleFor(product.category);
    final w = width ?? size;
    final h = height ?? size;
    final base = (size ?? (h != null && h.isFinite ? h : 72)).toDouble();

    return Container(
      width: w,
      height: h,
      decoration: BoxDecoration(
        color: background ?? style.background,
        borderRadius: BorderRadius.circular(radius),
      ),
      alignment: Alignment.center,
      child: Padding(
        padding: EdgeInsets.all(base * 0.16),
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(style.emoji, style: TextStyle(fontSize: base * 0.5)),
        ),
      ),
    );
  }
}
