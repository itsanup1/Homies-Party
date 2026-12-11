import 'package:flutter/material.dart';
import '../models/player_color.dart';
import '../widgets/dice_widget.dart';
import 'snl_colors.dart';

/// Snakes & Ladders dice slot backed directly by Ludo's [DiceWidget], wrapped
/// in a fixed-size box so scale/bounce animations never shift adjacent UI.
class SnlDiceWidget extends StatelessWidget {
  final int? value;
  final bool isRolling;
  final bool canRoll;
  final PlayerColor? playerColor;
  final Color accentColor;
  final VoidCallback? onRoll;
  final double size;

  const SnlDiceWidget({
    super.key,
    required this.value,
    required this.isRolling,
    required this.canRoll,
    this.playerColor,
    this.accentColor = SnlColors.accent,
    this.onRoll,
    this.size = 54.0,
  });

  PlayerColor _resolveColor() {
    if (playerColor != null) return playerColor!;
    if (accentColor == SnlColors.green) return PlayerColor.green;
    if (accentColor == SnlColors.yellow) return PlayerColor.yellow;
    if (accentColor == SnlColors.blue) return PlayerColor.blue;
    return PlayerColor.red;
  }

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: size + 8,
      height: size + 8,
      child: Center(
        child: DiceWidget(
          value: value,
          isRolling: isRolling,
          canRoll: canRoll,
          playerColor: _resolveColor(),
          size: size,
          onRoll: onRoll,
        ),
      ),
    );
  }
}
