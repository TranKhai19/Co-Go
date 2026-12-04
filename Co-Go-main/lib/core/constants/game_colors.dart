import 'package:flutter/material.dart';

class GameColors {
  // DTU Brand Colors
  static const Color dtuPrimary = Color(0xFFA71930); // DTU Crimson Red
  static const Color dtuPrimaryDark = Color(0xFF7A1223);
  static const Color dtuSecondary = Color(0xFFFFB800); // Gold / Amber
  static const Color dtuAccent = Color(0xFF00B4D8);

  // Surface & Dark Theme
  static const Color background = Color(0xFF0F172A);
  static const Color surface = Color(0xFF1E293B);
  static const Color surfaceLight = Color(0xFF334155);
  static const Color textPrimary = Color(0xFFF8FAFC);
  static const Color textSecondary = Color(0xFF94A3B8);

  // Rarity Colors
  static const Color rarityCommon = Color(0xFF10B981); // Green
  static const Color rarityRare = Color(0xFF3B82F6); // Blue
  static const Color rarityVeryRare = Color(0xFFA855F7); // Purple
  static const Color rarityBoss = Color(0xFFEF4444); // Fiery Red

  // Gameplay & Alerts
  static const Color radarPulse = Color(0xFF06B6D4);
  static const Color warningRed = Color(0xFFDC2626);
  static const Color successGreen = Color(0xFF22C55E);

  static Color getRarityColor(String? rarity) {
    switch (rarity?.toLowerCase()) {
      case 'rare':
        return rarityRare;
      case 'very_rare':
        return rarityVeryRare;
      case 'boss':
        return rarityBoss;
      case 'common':
      default:
        return rarityCommon;
    }
  }

  static String getRarityLabel(String? rarity) {
    switch (rarity?.toLowerCase()) {
      case 'rare':
        return 'HIẾM';
      case 'very_rare':
        return 'CỰC HIẾM';
      case 'boss':
        return 'TRÙM CUỐI (BOSS)';
      case 'common':
      default:
        return 'PHỔ BIẾN';
    }
  }
}
