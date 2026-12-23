import 'package:flutter/material.dart';

/// MELO's palette: white-first with soft lavender, blue and pink gradients,
/// grounded by a deep indigo ink for type. Keep everything calm — no neon,
/// no saturated primaries.
class AppColors {
  AppColors._();

  // Base
  static const Color background = Color(0xFFFFFFFF);
  static const Color surface = Color(0xFFFBFAFF);
  static const Color surfaceAlt = Color(0xFFF5F3FD);

  // Ink
  static const Color ink = Color(0xFF211C45); // deep indigo — primary text
  static const Color inkSoft = Color(0xFF524C7D); // secondary text
  static const Color inkFaint = Color(0xFF7D77A3); // tertiary / hints (AA on white)

  // Accents
  static const Color lavender = Color(0xFFB6A6F2);
  static const Color lavenderSoft = Color(0xFFE7E0FB);
  static const Color violet = Color(0xFF7C5CE8);
  static const Color periwinkle = Color(0xFF8FA8F5);
  static const Color skyBlue = Color(0xFFA9C9FA);
  static const Color skyBlueSoft = Color(0xFFDCEAFD);
  static const Color blush = Color(0xFFF6C6DE);
  static const Color blushSoft = Color(0xFFFBE3EE);

  // Semantic
  static const Color success = Color(0xFF6FCF97);
  static const Color warning = Color(0xFFF2B84B);
  static const Color danger = Color(0xFFD95C5C);

  // Glass
  static Color glassBorder = Colors.white.withOpacity(0.7);
  static Color glassShadow = const Color(0xFF6A5AAE).withOpacity(0.12);

  static const List<Color> orbGradient = [lavender, periwinkle, skyBlue];
  static const List<Color> brandGradient = [violet, periwinkle];
}
