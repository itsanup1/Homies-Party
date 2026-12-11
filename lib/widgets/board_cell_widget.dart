import 'package:flutter/material.dart';
import '../models/board_coordinate.dart';
import '../models/board_path.dart';
import '../models/player_color.dart';
import '../theme/ludo_colors.dart';
import '../theme/ludo_theme.dart';

class BoardCellWidget extends StatelessWidget {
  final BoardCoordinate coord;
  final double size;

  const BoardCellWidget({
    super.key,
    required this.coord,
    required this.size,
  });

  @override
  Widget build(BuildContext context) {
    // 1. Check if star safe cell
    final isStar = BoardPath.starCoordinates.contains(coord);

    // 2. Check if player start cell
    PlayerColor? startColor;
    if (coord == const BoardCoordinate(6, 1)) startColor = PlayerColor.red;
    if (coord == const BoardCoordinate(1, 8)) startColor = PlayerColor.green;
    if (coord == const BoardCoordinate(8, 13)) startColor = PlayerColor.yellow;
    if (coord == const BoardCoordinate(13, 6)) startColor = PlayerColor.blue;

    // 3. Check if home stretch cell
    PlayerColor? homeStretchColor;
    for (final entry in BoardPath.homeStretches.entries) {
      if (entry.value.contains(coord)) {
        homeStretchColor = entry.key;
        break;
      }
    }

    Color cellColor = LudoColors.cellDefault;
    Gradient? cellGradient;
    Color borderColor = LudoColors.cellBorder;
    double borderWidth = 1.0;
    bool hasInnerBevel = false;
    Widget? cellContent;

    if (startColor != null) {
      final primary = LudoTheme.getPrimary(startColor);
      final dark = LudoTheme.getDark(startColor);
      cellColor = primary;
      cellGradient = LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [primary, dark],
      );
      borderColor = const Color(0xFF0F172A).withValues(alpha: 0.42);
      borderWidth = 1.0;
      hasInnerBevel = true;
      cellContent = Icon(
        _getDirectionArrow(startColor),
        size: size * 0.65,
        color: Colors.white.withValues(alpha: 0.96),
      );
    } else if (isStar) {
      cellColor = const Color(0xFFFFF8DC);
      cellGradient = const LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [Color(0xFFFFFBEB), Color(0xFFFDE68A)],
      );
      borderColor = const Color(0xFFB45309).withValues(alpha: 0.45);
      borderWidth = 1.0;
      cellContent = Icon(
        Icons.star_rounded,
        size: size * 0.72,
        color: LudoColors.starDark,
      );
    } else if (homeStretchColor != null) {
      final primary = LudoTheme.getPrimary(homeStretchColor);
      final dark = LudoTheme.getDark(homeStretchColor);
      cellColor = primary;
      cellGradient = LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [
          Color.lerp(primary, Colors.white, 0.10)!,
          Color.lerp(primary, dark, 0.45)!,
        ],
      );
      borderColor = const Color(0xFF0F172A).withValues(alpha: 0.42);
      borderWidth = 1.0;
      hasInnerBevel = true;
      cellContent = Icon(
        _getDirectionArrow(homeStretchColor),
        size: size * 0.56,
        color: Colors.white.withValues(alpha: 0.92),
      );
    } else {
      cellGradient = const LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [Color(0xFFFFFFFF), Color(0xFFF1F5F9)],
      );
    }

    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: cellColor,
        gradient: cellGradient,
        border: Border.all(
          color: borderColor,
          width: borderWidth,
        ),
      ),
      foregroundDecoration: hasInnerBevel
          ? BoxDecoration(
              border: Border.all(
                color: Colors.white.withValues(alpha: 0.28),
                width: 0.75,
              ),
            )
          : null,
      child: cellContent != null ? Center(child: cellContent) : null,
    );
  }

  IconData _getDirectionArrow(PlayerColor color) {
    switch (color) {
      case PlayerColor.red:
        return Icons.arrow_forward_rounded;
      case PlayerColor.green:
        return Icons.arrow_downward_rounded;
      case PlayerColor.yellow:
        return Icons.arrow_back_rounded;
      case PlayerColor.blue:
        return Icons.arrow_upward_rounded;
    }
  }
}
