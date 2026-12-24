import 'package:flutter/material.dart';

/// Brand colours, matching the "Color" variables in the Figma file.
abstract final class AppColors {
  static const night = Color(0xFF022C22);
  static const deep = Color(0xFF064E3B);
  static const primaryDark = Color(0xFF0F766E);
  static const primary = Color(0xFF0D9488);
  static const mint = Color(0xFF5EEAD4);
  static const mintSoft = Color(0xFFCCFBF1);
  static const gold = Color(0xFFFBBF24);

  static const background = Color(0xFFF4F8F7);
  static const card = Color(0xFFFFFFFF);
  static const border = Color(0xFFE2E8F0);

  static const textPrimary = Color(0xFF0F172A);
  static const textSecondary = Color(0xFF64748B);
  static const onBrand = Color(0xFFFFFFFF);

  static const error = Color(0xFFDC2626);
  static const moneyIn = Color(0xFF16A34A);

  static const buttonGradient = LinearGradient(colors: [primary, primaryDark]);
  static const heroGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [deep, primary],
  );
  static const iconTileGradient = LinearGradient(
    begin: Alignment.topCenter,
    end: Alignment.bottomCenter,
    colors: [Colors.white, mintSoft],
  );
}
