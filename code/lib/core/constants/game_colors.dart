import 'package:flutter/material.dart';

/// Design System "Cò Go DTU" – Light theme (crimson / coral / sunny yellow).
///
/// Legacy token names (dtuPrimary, surface, background, ...) are kept so that
/// existing widgets keep compiling, but their values now map to the new light
/// palette from the UI mockup.
class GameColors {
  // ── Brand ──────────────────────────────────────────────────────────────
  static const Color primary = Color(0xFFE53945); // Primary red
  static const Color primaryDark = Color(0xFFC62833);
  static const Color secondary = Color(0xFFFF6B6B); // Coral
  static const Color accent = Color(0xFFFFC94A); // Sunny yellow
  static const Color info = Color(0xFF3B82F6);

  // ── Neutrals ───────────────────────────────────────────────────────────
  static const Color bg = Color(0xFFF5F7FB);
  static const Color card = Colors.white;
  static const Color cardMuted = Color(0xFFF1F3F8);
  static const Color border = Color(0xFFE6E9F0);
  static const Color text = Color(0xFF1F2433);
  static const Color textMuted = Color(0xFF7A8194);
  static const Color textHint = Color(0xFFB3B8C6);

  // ── Status ─────────────────────────────────────────────────────────────
  static const Color success = Color(0xFF22C55E);
  static const Color warning = Color(0xFFF59E0B);

  // ── Legacy aliases (mapped to the light palette) ───────────────────────
  static const Color dtuPrimary = primary;
  static const Color dtuPrimaryDark = primaryDark;
  static const Color dtuSecondary = accent;
  static const Color dtuAccent = info;

  static const Color background = bg;
  static const Color surface = card;
  static const Color surfaceLight = cardMuted;
  static const Color textPrimary = text;
  static const Color textSecondary = textMuted;

  // ── Rarity ─────────────────────────────────────────────────────────────
  static const Color rarityCommon = Color(0xFF22C55E); // Thường
  static const Color rarityRare = Color(0xFFF59E0B); // Hiếm
  static const Color rarityVeryRare = Color(0xFF8B5CF6); // Rất hiếm
  static const Color rarityBoss = Color(0xFFE53945); // Sử thi

  // ── Gameplay & alerts ──────────────────────────────────────────────────
  static const Color radarPulse = Color(0xFFFF6B6B);
  static const Color warningRed = Color(0xFFDC2626);
  static const Color successGreen = success;

  // ── Gradients ──────────────────────────────────────────────────────────
  static const LinearGradient primaryGradient = LinearGradient(
    colors: [Color(0xFFFF5A5F), primary],
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
  );

  static List<BoxShadow> softShadow([double opacity = 0.06]) => [
        BoxShadow(
          color: const Color(0xFF1F2433).withOpacity(opacity),
          blurRadius: 18,
          offset: const Offset(0, 6),
        ),
      ];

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

  /// Soft pastel tile background for a rarity (used behind Cò sprites).
  static Color getRarityTint(String? rarity) {
    switch (rarity?.toLowerCase()) {
      case 'rare':
        return const Color(0xFFFFF4DC);
      case 'very_rare':
        return const Color(0xFFEFE8FF);
      case 'boss':
        return const Color(0xFFFFE6E8);
      case 'common':
      default:
        return const Color(0xFFE6F7EC);
    }
  }

  static String getRarityLabel(String? rarity) {
    switch (rarity?.toLowerCase()) {
      case 'rare':
        return 'Hiếm';
      case 'very_rare':
        return 'Rất hiếm';
      case 'boss':
        return 'Sử thi';
      case 'common':
      default:
        return 'Thường';
    }
  }
}
