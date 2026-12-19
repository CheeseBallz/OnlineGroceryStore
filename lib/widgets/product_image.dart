import 'package:flutter/material.dart';

import '../models/product.dart';
import '../theme/app_colors.dart';

/// Product picture with graceful fallbacks.
///
/// Resolution order:
/// 1. Admin-entered `imageUrl` when it is an http(s) URL.
/// 2. Neutral generic basket tile (always works, even offline).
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
          padding: padding > 0 ? EdgeInsets.all(padding) : null,
          color: background ?? const Color(0xFFF7F9F4),
          child: Image.network(
            url,
            fit: fit,
            width: resolvedWidth,
            height: resolvedHeight,
            errorBuilder: (_, _, _) => _Fallback(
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

    return _Fallback(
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
    this.size,
    this.width,
    this.height,
    required this.radius,
    this.background,
  });

  final double? size;
  final double? width;
  final double? height;
  final double radius;
  final Color? background;

  @override
  Widget build(BuildContext context) {
    final w = width ?? size;
    final h = height ?? size;
    final base = (size ?? (h != null && h.isFinite ? h : 72)).toDouble();

    return Container(
      width: w,
      height: h,
      decoration: BoxDecoration(
        color: background ?? AppColors.mint,
        borderRadius: BorderRadius.circular(radius),
      ),
      alignment: Alignment.center,
      child: Icon(
        Icons.shopping_basket_rounded,
        size: base * 0.42,
        color: AppColors.forest.withValues(alpha: 0.65),
      ),
    );
  }
}
