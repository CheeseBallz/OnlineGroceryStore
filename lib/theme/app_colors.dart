import 'package:flutter/material.dart';

/// Grocery Store fresh green-and-white palette.
///
/// Forest/lime greens carry the brand gradients, soft off-white keeps the
/// layout airy, and charcoal/grey inks stay high-contrast on both.
class AppColors {
  AppColors._();

  // Brand greens
  static const Color forestDark = Color(0xFF16451C);
  static const Color forest = Color(0xFF1F5E24);
  static const Color leaf = Color(0xFF3E9B33);
  static const Color fresh = Color(0xFF58B53A);
  static const Color lime = Color(0xFF9FD356);
  static const Color limeBright = Color(0xFFBDEB6C);
  static const Color mint = Color(0xFFE7F4DD);
  static const Color mintLight = Color(0xFFF1F8EA);

  // Neutrals
  static const Color background = Color(0xFFF5F7F2);
  static const Color surface = Color(0xFFFFFFFF);
  static const Color fieldFill = Color(0xFFF1F4ED);
  static const Color border = Color(0xFFE4E9DF);
  static const Color borderStrong = Color(0xFFD2DAC9);

  // Text
  static const Color charcoal = Color(0xFF1D241E);
  static const Color textSecondary = Color(0xFF6B7770);
  static const Color textHint = Color(0xFF98A29B);
  static const Color textOnGreen = Color(0xFFFFFFFF);

  // Semantic
  static const Color success = Color(0xFF2E9E5B);
  static const Color successSoft = Color(0xFFE3F4E8);
  static const Color warning = Color(0xFFE39A2D);
  static const Color warningSoft = Color(0xFFFFF3DF);
  static const Color warningText = Color(0xFFA2650F);
  static const Color error = Color(0xFFD24A3E);
  static const Color errorSoft = Color(0xFFFCEBE8);
  static const Color info = Color(0xFF3F7EC4);
  static const Color infoSoft = Color(0xFFE8F1FB);

  // Gradients
  static const LinearGradient headerGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [Color(0xFF16451C), Color(0xFF2E7C2A), Color(0xFF58B53A)],
    stops: [0.0, 0.55, 1.0],
  );

  static const LinearGradient ctaGradient = LinearGradient(
    begin: Alignment.centerLeft,
    end: Alignment.centerRight,
    colors: [Color(0xFF236321), Color(0xFF3E9A31), Color(0xFF74C83B)],
    stops: [0.0, 0.55, 1.0],
  );

  static const LinearGradient limeGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [Color(0xFFA8D95C), Color(0xFF7CC443)],
  );

  static const LinearGradient softMintGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [Color(0xFFF4FBEE), Color(0xFFE5F3DA)],
  );

  static const LinearGradient disabledGradient = LinearGradient(
    colors: [Color(0xFFB7C4B1), Color(0xFFC8D2C3)],
  );
}
