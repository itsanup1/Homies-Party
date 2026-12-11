import 'package:flutter/material.dart';
import '../models/player_color.dart';
import '../ui/app_palette.dart';

/// Color palette for Snakes & Ladders, aligned with Homies: Party's
/// tactile sticker & tabletop craft aesthetic.
class SnlColors {
  SnlColors._();

  // App background (Homies: Party violet night sky)
  static const Color backgroundTop = AppPalette.backgroundTop;
  static const Color backgroundBottom = AppPalette.backgroundBottom;

  // Crafted wooden frame & warm parchment board
  static const Color woodFrameOuter = Color(0xFF5A3118);
  static const Color woodFrameInner = Color(0xFF8C4E27);
  static const Color woodTrim = Color(0xFFD9A66C);
  static const Color boardLight = Color(0xFFFFF8E8);
  static const Color boardDark = Color(0xFFF3E1BC);
  static const Color boardGridLine = Color(0xFFD6BE8F);
  static const Color boardBorder = AppPalette.ink;

  // Special tile accents
  static const Color startTileTint = Color(0xFFD1FAE5);
  static const Color startTileAccent = Color(0xFF059669);
  static const Color finishTileTint = Color(0xFFFEF08A);
  static const Color finishTileAccent = Color(0xFFD97706);

  // Snake colors (default / primary)
  static const Color snakeBody = Color(0xFF16A34A);
  static const Color snakeHead = Color(0xFF15803D);
  static const Color snakeAccent = Color(0xFF4ADE80);
  static const Color snakeGlow = Color(0xFFBBF7D0);

  // Wooden ladder colors
  static const Color ladderRung = Color(0xFFB46929);
  static const Color ladderSide = Color(0xFF7C3F12);
  static const Color ladderAccent = Color(0xFFF3C677);
  static const Color ladderGlow = Color(0xFFFEF9C3);

  // Cell number text
  static const Color cellNumberDark = Color(0xFF3E2D1D);
  static const Color cellNumberLight = Color(0xFF7B644C);

  // UI
  static const Color textPrimary = AppPalette.textPrimary;
  static const Color textSecondary = AppPalette.textSecondary;
  static const Color cardBackground = AppPalette.panel;
  static const Color cardBorder = AppPalette.ink;
  static const Color accent = AppPalette.snl;
  static const Color accentGlow = AppPalette.snlLight;

  // Player colors (kept distinct & consistent across board tokens and cards)
  static const Color red = Color(0xFFEF4444);
  static const Color redDark = Color(0xFFB91C1C);
  static const Color redGlow = Color(0xFFFCA5A5);

  static const Color green = Color(0xFF10B981);
  static const Color greenDark = Color(0xFF047857);
  static const Color greenGlow = Color(0xFF6EE7B7);

  static const Color yellow = Color(0xFFF59E0B);
  static const Color yellowDark = Color(0xFFB45309);
  static const Color yellowGlow = Color(0xFFFDE68A);

  static const Color blue = Color(0xFF3B82F6);
  static const Color blueDark = Color(0xFF1D4ED8);
  static const Color blueGlow = Color(0xFF93C5FD);

  /// Curated palette for each of the 8 snakes on the board so crossing snakes
  /// remain visually distinct and illustrated.
  static const List<SnlSnakePalette> snakePalettes = [
    SnlSnakePalette(
      body: Color(0xFF16A34A),
      outline: Color(0xFF14532D),
      pattern: Color(0xFF86EFAC),
      belly: Color(0xFFDCFCE7),
    ),
    SnlSnakePalette(
      body: Color(0xFFEF4444),
      outline: Color(0xFF7F1D1D),
      pattern: Color(0xFFFCA5A5),
      belly: Color(0xFFFEE2E2),
    ),
    SnlSnakePalette(
      body: Color(0xFF6366F1),
      outline: Color(0xFF312E81),
      pattern: Color(0xFFC7D2FE),
      belly: Color(0xFFE0E7FF),
    ),
    SnlSnakePalette(
      body: Color(0xFFD97706),
      outline: Color(0xFF78350F),
      pattern: Color(0xFFFDE68A),
      belly: Color(0xFFFEF3C7),
    ),
    SnlSnakePalette(
      body: Color(0xFFEC4899),
      outline: Color(0xFF831843),
      pattern: Color(0xFFFBCFE8),
      belly: Color(0xFFFCE7F3),
    ),
    SnlSnakePalette(
      body: Color(0xFF0D9488),
      outline: Color(0xFF134E4A),
      pattern: Color(0xFF99F6E4),
      belly: Color(0xFFCCFBF1),
    ),
    SnlSnakePalette(
      body: Color(0xFFDC2626),
      outline: Color(0xFF691212),
      pattern: Color(0xFFFCD34D),
      belly: Color(0xFFFEF3C7),
    ),
    SnlSnakePalette(
      body: Color(0xFF7C3AED),
      outline: Color(0xFF4C1D95),
      pattern: Color(0xFFDDD6FE),
      belly: Color(0xFFEDE9FE),
    ),
  ];

  /// Primary color for a player based on their PlayerColor enum.
  static Color playerPrimary(PlayerColor color) {
    switch (color) {
      case PlayerColor.red:
        return red;
      case PlayerColor.green:
        return green;
      case PlayerColor.yellow:
        return yellow;
      case PlayerColor.blue:
        return blue;
    }
  }

  /// Dark shade for token shading and depth.
  static Color playerDark(PlayerColor color) {
    switch (color) {
      case PlayerColor.red:
        return redDark;
      case PlayerColor.green:
        return greenDark;
      case PlayerColor.yellow:
        return yellowDark;
      case PlayerColor.blue:
        return blueDark;
    }
  }

  /// Glow color for active turn indicators and highlights.
  static Color playerGlow(PlayerColor color) {
    switch (color) {
      case PlayerColor.red:
        return redGlow;
      case PlayerColor.green:
        return greenGlow;
      case PlayerColor.yellow:
        return yellowGlow;
      case PlayerColor.blue:
        return blueGlow;
    }
  }
}

class SnlSnakePalette {
  final Color body;
  final Color outline;
  final Color pattern;
  final Color belly;

  const SnlSnakePalette({
    required this.body,
    required this.outline,
    required this.pattern,
    required this.belly,
  });
}
