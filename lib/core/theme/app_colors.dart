import 'package:flutter/material.dart';

/// Kinbo brand colors. See the Phase 1 document, "UI/UX ডিজাইন সিস্টেম".
///
/// Rule: never put white text on [brand] (contrast ~2.5:1). Use [onBrand].
abstract final class AppColors {
  static const brand = Color(0xFF35ADFB);
  static const onBrand = Color(0xFF00344F);
  static const brandSoft = Color(0xFFD6EEFE);
  static const textPrimary = Color(0xFF0F1B24);
  static const textSecondary = Color(0xFF4A5A66);
  static const surfaceLight = Color(0xFFF4F8FB);
  static const outline = Color(0xFFE1EAF1);
  static const warningBg = Color(0xFFFFF1DC);
  static const warningText = Color(0xFF7A3E00);
  static const danger = Color(0xFFB3261E);
}
