import 'package:flutter/material.dart';

/// Design tokens for the Social Gaming Universe.
/// A dark-first, tactile, editorial aesthetic designed for Gen-Z & young adults.
/// Eliminates generic AI gradients and blurry glassmorphism in favor of high-contrast
/// ink surfaces and restrained electric accents.
class UniverseTokens {
  UniverseTokens._();

  // --- Foundation Canvas & Surfaces ---
  /// Deep Ink Void - primary screen background
  static const Color canvas = Color(0xFF0B0E14);

  /// Elevated Slate Surface - primary card and sheet background
  static const Color surface = Color(0xFF141923);

  /// Nested Surface - search bars, input fields, pill backgrounds
  static const Color surfaceNested = Color(0xFF1D2333);

  /// Subtle Border - crisp structural separation
  static const Color border = Color(0xFF242D3F);

  /// Strong Border - active, focused or selected outlines
  static const Color borderStrong = Color(0xFF3A4763);

  // --- Restrained Vibrant Accents ---
  /// Electric Indigo - primary brand action color
  static const Color accentPrimary = Color(0xFF5856D6);

  /// Acid Lime - high-energy signature color for the Wildcard button
  static const Color accentWildcard = Color(0xFFC6FF00);

  /// Hyper Coral / Punch Orange - party, multiplayer notifications and alerts
  static const Color accentParty = Color(0xFFFF5C00);

  /// Retro Cyan - Rewind nostalgia arcade accent
  static const Color accentRetro = Color(0xFF00E5FF);

  /// Warm Amber - Arcade Passport stamps, coins, and achievements
  static const Color accentGold = Color(0xFFFFB300);

  /// Neon Mint - Success and online presence indicator
  static const Color onlineSuccess = Color(0xFF00E676);

  /// Signal Red - destructive actions and errors
  static const Color errorRed = Color(0xFFFF3B30);

  // --- Typography Color Tokens ---
  static const Color textPrimary = Color(0xFFF4F6FB);
  static const Color textSecondary = Color(0xFF8E99B0);
  static const Color textTertiary = Color(0xFF5C667A);

  // --- Radii & Geometry ---
  static const double radiusSmall = 8.0;
  static const double radiusMedium = 14.0;
  static const double radiusLarge = 20.0;
  static const double radiusPill = 999.0;

  // --- Typography Styles ---
  static const TextStyle displayHero = TextStyle(
    color: textPrimary,
    fontSize: 28,
    fontWeight: FontWeight.w800,
    letterSpacing: -0.6,
    height: 1.2,
  );

  static const TextStyle titleLarge = TextStyle(
    color: textPrimary,
    fontSize: 22,
    fontWeight: FontWeight.w700,
    letterSpacing: -0.4,
    height: 1.25,
  );

  static const TextStyle titleMedium = TextStyle(
    color: textPrimary,
    fontSize: 17,
    fontWeight: FontWeight.w600,
    letterSpacing: -0.2,
    height: 1.3,
  );

  static const TextStyle bodyRegular = TextStyle(
    color: textSecondary,
    fontSize: 14,
    fontWeight: FontWeight.w400,
    letterSpacing: 0.0,
    height: 1.4,
  );

  static const TextStyle bodyMedium = TextStyle(
    color: textPrimary,
    fontSize: 14,
    fontWeight: FontWeight.w500,
    letterSpacing: 0.0,
    height: 1.4,
  );

  static const TextStyle labelSmall = TextStyle(
    color: textTertiary,
    fontSize: 11,
    fontWeight: FontWeight.w700,
    letterSpacing: 0.6,
  );

  static const TextStyle buttonLabel = TextStyle(
    color: textPrimary,
    fontSize: 15,
    fontWeight: FontWeight.w700,
    letterSpacing: 0.2,
  );
}
