import 'package:flutter/material.dart';

/// Thanal brand palette — a calm, humanitarian identity.
///
/// Green carries action, ivory carries space, gold is reserved for
/// small premium accents. Never use gold for body text on light surfaces
/// (contrast 2.2:1) — use [goldDeep] instead.
abstract final class AppColors {
  // Brand
  static const forest = Color(0xFF173D32); // deep forest green
  static const primary = Color(0xFF285B48); // primary green
  static const gold = Color(0xFFC6A66B); // muted champagne gold
  static const goldDeep = Color(0xFF8A6D35); // gold for small text (4.5:1)

  // Surfaces
  static const ivory = Color(0xFFF8F7F2); // app background
  static const cream = Color(0xFFEFEEE6); // soft cream surfaces
  static const surface = Color(0xFFFFFFFF); // raised tiles
  static const hairline = Color(0xFFE4E2D8); // separators

  // Text
  static const charcoal = Color(0xFF252B27); // primary text
  /// Brand secondary grey (#858B84). 3.2:1 on ivory — use for icons,
  /// separators and decorative text only.
  static const muted = Color(0xFF858B84);

  /// Accessible secondary text (same hue, 5.1:1 on ivory, AA compliant).
  static const textSecondary = Color(0xFF656B64);

  // Quiet semantic tones (desaturated to sit with the palette)
  static const success = Color(0xFF3E7A5E);
  static const successSoft = Color(0xFFE3EDE6);
  static const warning = Color(0xFF9A7334);
  static const warningSoft = Color(0xFFF3EBDB);
  static const attention = Color(0xFFA65A43); // terracotta for "high"
  static const attentionSoft = Color(0xFFF4E4DD);
  static const info = Color(0xFF4A6A7C);
  static const infoSoft = Color(0xFFE2E9EC);
  static const neutralSoft = Color(0xFFEAE9E2);

  // Category tints for avatars & icons
  static const sage = Color(0xFFDDE7DF);
  static const sand = Color(0xFFF1E8D6);
  static const mist = Color(0xFFE1E8EA);
  static const blush = Color(0xFFF2E3DC);
}
