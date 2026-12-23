import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'app_colors.dart';

/// Centralised type scale. Manrope reads calm and modern without being
/// cold. Always build text styles through here (never `fontFamily:
/// 'Manrope'` directly) so google_fonts resolves the real font file.
class AppTextStyles {
  AppTextStyles._();

  static TextStyle _base({
    required double size,
    required FontWeight weight,
    Color color = AppColors.ink,
    double? height,
    double letterSpacing = 0,
  }) {
    return GoogleFonts.manrope(
      fontSize: size,
      fontWeight: weight,
      color: color,
      height: height,
      letterSpacing: letterSpacing,
    );
  }

  static TextStyle get display =>
      _base(size: 34, weight: FontWeight.w700, height: 1.15, letterSpacing: -0.5);
  static TextStyle get h1 =>
      _base(size: 26, weight: FontWeight.w700, height: 1.2, letterSpacing: -0.3);
  static TextStyle get h2 => _base(size: 21, weight: FontWeight.w700, height: 1.25);
  static TextStyle get h3 => _base(size: 17, weight: FontWeight.w600, height: 1.3);

  static TextStyle get bodyLarge =>
      _base(size: 16, weight: FontWeight.w500, color: AppColors.inkSoft, height: 1.5);
  static TextStyle get body =>
      _base(size: 15, weight: FontWeight.w500, color: AppColors.inkSoft, height: 1.5);
  static TextStyle get bodyOnGlass =>
      _base(size: 15, weight: FontWeight.w500, color: AppColors.ink, height: 1.5);
  static TextStyle get caption =>
      _base(size: 13, weight: FontWeight.w500, color: AppColors.inkFaint, height: 1.4);

  static TextStyle get button => _base(
      size: 15.5, weight: FontWeight.w700, color: Colors.white, letterSpacing: 0.1);
  static TextStyle get buttonSecondary => _base(
      size: 15.5, weight: FontWeight.w700, color: AppColors.violet, letterSpacing: 0.1);

  static TextStyle get wordmark =>
      _base(size: 22, weight: FontWeight.w800, letterSpacing: -0.5);
  static TextStyle get tagline =>
      _base(size: 13.5, weight: FontWeight.w500, color: AppColors.inkFaint, letterSpacing: 0.4);

  /// Label for selectable cards/chips; flips to white on the selected gradient.
  static TextStyle choice({required bool selected, double size = 15}) => _base(
        size: size,
        weight: FontWeight.w600,
        color: selected ? Colors.white : AppColors.ink,
      );

  static TextStyle choiceSubtitle({required bool selected}) => _base(
        size: 12.5,
        weight: FontWeight.w500,
        color: selected ? Colors.white.withOpacity(0.9) : AppColors.inkFaint,
      );
}
