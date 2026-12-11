import 'package:flutter/material.dart';
import '../models/player_color.dart';
import '../theme/ludo_theme.dart';

class BaseQuadrantWidget extends StatelessWidget {
  final PlayerColor color;
  final double size;
  final bool isActive;
  final bool isCurrentTurn;

  const BaseQuadrantWidget({
    super.key,
    required this.color,
    required this.size,
    this.isActive = true,
    this.isCurrentTurn = false,
  });

  @override
  Widget build(BuildContext context) {
    final primary = LudoTheme.getPrimary(color);
    final dark = LudoTheme.getDark(color);
    final glow = LudoTheme.getGlow(color);

    return AnimatedContainer(
      duration: const Duration(milliseconds: 220),
      width: size,
      height: size,
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: isActive
              ? [Color.lerp(primary, Colors.white, 0.08)!, dark]
              : [
                  primary.withValues(alpha: 0.35),
                  dark.withValues(alpha: 0.35),
                ],
        ),
        border: Border.all(
          color: const Color(0xFF475569).withValues(alpha: 0.65),
          width: 1.2,
        ),
      ),
      child: Center(
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 220),
          width: size * 0.72,
          height: size * 0.72,
          decoration: BoxDecoration(
            gradient: const LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [Color(0xFFFFFFFF), Color(0xFFF1F5F9)],
            ),
            borderRadius: BorderRadius.circular(size * 0.13),
            border: Border.all(
              color: isCurrentTurn ? glow : const Color(0xFF94A3B8),
              width: isCurrentTurn ? 2.8 : 1.2,
            ),
            boxShadow: [
              BoxShadow(
                color: isCurrentTurn
                    ? glow.withValues(alpha: 0.55)
                    : Colors.black.withValues(alpha: 0.18),
                blurRadius: isCurrentTurn ? 12 : 6,
                spreadRadius: isCurrentTurn ? 1.5 : 0,
                offset: isCurrentTurn ? Offset.zero : const Offset(0, 2),
              ),
            ],
          ),
          child: Padding(
            padding: EdgeInsets.all(size * 0.08),
            child: GridView.count(
              crossAxisCount: 2,
              physics: const NeverScrollableScrollPhysics(),
              mainAxisSpacing: size * 0.08,
              crossAxisSpacing: size * 0.08,
              children: List.generate(4, (index) {
                return Container(
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: RadialGradient(
                      center: const Alignment(0.2, 0.2),
                      radius: 0.9,
                      colors: isActive
                          ? [
                              primary.withValues(alpha: 0.12),
                              primary.withValues(alpha: 0.28),
                            ]
                          : [
                              Colors.grey.withValues(alpha: 0.10),
                              Colors.grey.withValues(alpha: 0.22),
                            ],
                    ),
                    border: Border.all(
                      color: isActive ? primary : Colors.grey.shade400,
                      width: 2.0,
                    ),
                  ),
                );
              }),
            ),
          ),
        ),
      ),
    );
  }
}
