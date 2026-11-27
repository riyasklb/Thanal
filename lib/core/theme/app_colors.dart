import 'package:flutter/material.dart';

/// Thanal palette — aligned with gandhibhavan.org.
///
/// Website tokens: `--primary-color #c98a3d` (amber gold),
/// `--support-green #2f5d50`, deep green `#1e3d34`, sunny yellow `#f5d97a`
/// (Join Now), cream background `--bg-white #f7f3ea`, slate text
/// `#1e293b / #334155 / #475569`.
///
/// Green carries action, cream carries space, amber gold is the brand
/// accent. Never use [gold] for small text on light surfaces (2.6:1) — use
/// [goldDeep] (the site's `#9e5917`, 4.9:1) instead.
abstract final class AppColors {
  // Brand
  static const forest = Color(0xFF1E3D34); // deep green (site gradient start)
  static const primary = Color(0xFF2F5D50); // support green
  static const gold = Color(0xFFC98A3D); // amber gold — brand primary
  static const goldDeep = Color(0xFF9E5917); // amber for small text (4.9:1)
  static const goldLight = Color(0xFFD9C8AE); // --primary-light
  static const sun = Color(0xFFF5D97A); // sunny yellow (Join Now)

  /// Donate gradient used on the website's "Donate Now" button.
  static const donateGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [Color(0xFF1E1E1E), gold],
  );

  /// Green panel gradient (site: 135deg #1e3d34 → #2f5d50).
  static const greenGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [forest, primary],
  );

  // Surfaces
  static const ivory = Color(0xFFF7F3EA); // app background (--bg-white)
  static const card = Color(0xFFFCFAF5); // raised cards on cream
  static const cream = Color(0xFFEFE9DD); // soft fills, chips
  static const surface = Color(0xFFFFFFFF); // raised tiles
  static const hairline = Color(0xFFE5E3DE); // separators (--bg-offwhite)

  // Text (slate, as on the website)
  static const charcoal = Color(0xFF1E293B); // headings & primary text
  /// Icons, separators and decorative text only (4.3:1 on cream).
  static const muted = Color(0xFF64748B);

  /// Accessible secondary text (6.8:1 on cream).
  static const textSecondary = Color(0xFF475569);

  // Quiet semantic tones
  static const success = Color(0xFF2F7A5B);
  static const successSoft = Color(0xFFE1EDE6);
  static const warning = Color(0xFF9E5917);
  static const warningSoft = Color(0xFFF6EAD6);
  static const attention = Color(0xFFB0472F); // terracotta for "high"
  static const attentionSoft = Color(0xFFF6E2DA);
  static const info = Color(0xFF3F5E78);
  static const infoSoft = Color(0xFFE2E8EF);
  static const neutralSoft = Color(0xFFECE7DC);

  // Category tints for avatars & icons
  static const sage = Color(0xFFDDE8E2);
  static const sand = Color(0xFFF5E6CF);
  static const mist = Color(0xFFE1E8EF);
  static const blush = Color(0xFFF4E2DA);
}
