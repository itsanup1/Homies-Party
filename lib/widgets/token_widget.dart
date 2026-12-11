import 'package:flutter/material.dart';
import '../models/player_color.dart';
import '../theme/ludo_theme.dart';

class TokenWidget extends StatefulWidget {
  final PlayerColor color;
  final int tokenId;
  final double size;
  final bool isMovable;
  final bool isHome;
  final VoidCallback? onTap;

  const TokenWidget({
    super.key,
    required this.color,
    required this.tokenId,
    required this.size,
    this.isMovable = false,
    this.isHome = false,
    this.onTap,
  });

  @override
  State<TokenWidget> createState() => _TokenWidgetState();
}

class _TokenWidgetState extends State<TokenWidget>
    with SingleTickerProviderStateMixin {
  late AnimationController _animController;
  late Animation<double> _scaleAnimation;

  @override
  void initState() {
    super.initState();
    _animController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 600),
    );

    _scaleAnimation = Tween<double>(begin: 1.0, end: 1.18).animate(
      CurvedAnimation(
        parent: _animController,
        curve: Curves.easeInOut,
      ),
    );

    if (widget.isMovable) {
      _animController.repeat(reverse: true);
    }
  }

  @override
  void didUpdateWidget(covariant TokenWidget oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.isMovable != oldWidget.isMovable) {
      if (widget.isMovable) {
        _animController.repeat(reverse: true);
      } else {
        _animController.stop();
        _animController.reset();
      }
    }
  }

  @override
  void dispose() {
    _animController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final primary = LudoTheme.getPrimary(widget.color);
    final dark = LudoTheme.getDark(widget.color);
    final glow = LudoTheme.getGlow(widget.color);

    Widget tokenVisual = AnimatedBuilder(
      animation: _scaleAnimation,
      builder: (context, child) {
        final scale = widget.isMovable ? _scaleAnimation.value : 1.0;
        return Transform.scale(
          scale: scale,
          child: Container(
            width: widget.size,
            height: widget.size,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.35),
                  blurRadius: 4,
                  offset: const Offset(1, 2),
                ),
                if (widget.isMovable)
                  BoxShadow(
                    color: glow.withValues(alpha: 0.85),
                    blurRadius: 10,
                    spreadRadius: 2,
                  ),
              ],
            ),
            child: Stack(
              alignment: Alignment.center,
              children: [
                // Outer ring
                Container(
                  width: widget.size,
                  height: widget.size,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: widget.isHome
                          ? const Color(0xFFFDE68A)
                          : Colors.white,
                      width: widget.size * 0.1,
                    ),
                    gradient: RadialGradient(
                      center: const Alignment(-0.34, -0.34),
                      radius: 0.85,
                      colors: [
                        Color.lerp(primary, Colors.white, 0.30)!,
                        primary,
                        dark,
                      ],
                    ),
                  ),
                ),
                // Inner 3D jewel
                Container(
                  width: widget.size * 0.52,
                  height: widget.size * 0.52,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: Colors.white.withValues(alpha: 0.94),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withValues(alpha: 0.25),
                        blurRadius: 2,
                        offset: const Offset(0, 1),
                      ),
                    ],
                  ),
                  child: Center(
                    child: widget.isHome
                        ? Icon(
                            Icons.star_rounded,
                            size: widget.size * 0.36,
                            color: const Color(0xFFD97706),
                          )
                        : Container(
                            width: widget.size * 0.32,
                            height: widget.size * 0.32,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              gradient: RadialGradient(
                                center: const Alignment(-0.3, -0.3),
                                colors: [
                                  Color.lerp(primary, Colors.white, 0.25)!,
                                  dark,
                                ],
                              ),
                            ),
                          ),
                  ),
                ),
                // Gloss highlight
                Positioned(
                  top: widget.size * 0.12,
                  left: widget.size * 0.2,
                  child: Container(
                    width: widget.size * 0.3,
                    height: widget.size * 0.15,
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.45),
                      borderRadius: BorderRadius.all(
                        Radius.elliptical(widget.size * 0.3, widget.size * 0.15),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );

    if (widget.isMovable && widget.onTap != null) {
      return GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: widget.onTap,
        child: tokenVisual,
      );
    }

    return tokenVisual;
  }
}
