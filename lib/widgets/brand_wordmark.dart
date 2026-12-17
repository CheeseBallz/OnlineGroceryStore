import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../theme/app_colors.dart';

/// The "Grocery Store." wordmark with a lime accent dot.
class BrandWordmark extends StatelessWidget {
  const BrandWordmark({
    super.key,
    this.fontSize = 30,
    this.color = Colors.white,
    this.dotColor = AppColors.limeBright,
    this.showDot = true,
  });

  final double fontSize;
  final Color color;
  final Color dotColor;
  final bool showDot;

  @override
  Widget build(BuildContext context) {
    return Text.rich(
      TextSpan(
        style: GoogleFonts.poppins(
          fontSize: fontSize,
          fontWeight: FontWeight.w700,
          color: color,
          letterSpacing: -0.6,
          height: 1.1,
        ),
        children: [
          const TextSpan(text: 'Grocery Store'),
          if (showDot)
            TextSpan(
              text: '.',
              style: TextStyle(color: dotColor),
            ),
        ],
      ),
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
    );
  }
}
