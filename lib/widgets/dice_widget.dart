import 'dart:math';
import 'package:flutter/material.dart';
import '../models/player_color.dart';
import '../theme/ludo_theme.dart';

class DiceWidget extends StatefulWidget {
  final int? value;
  final bool isRolling;
  final bool canRoll;
  final PlayerColor playerColor;
  final VoidCallback? onRoll;
  final double size;

  const DiceWidget({
    super.key,
    required this.value,
    required this.isRolling,
    required this.canRoll,
    required this.playerColor,
    this.onRoll,
    this.size = 64.0,
  });

  @override
  State<DiceWidget> createState() => _DiceWidgetState();
}

class _DiceWidgetState extends State<DiceWidget>
    with TickerProviderStateMixin {
  late AnimationController _animController;
  late AnimationController _bounceController;
  late Animation<double> _bounceAnim;
  int _displayValue = 1;
  final Random _random = Random();

  @override
  void initState() {
    super.initState();
    _displayValue = widget.value ?? 1;

    _animController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 350),
    );
    _bounceController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 260),
    );
    _bounceAnim = CurvedAnimation(
      parent: _bounceController,
      curve: Curves.elasticOut,
    );

    _animController.addListener(() {
      if (widget.isRolling) {
        setState(() {
          _displayValue = _random.nextInt(6) + 1;
        });
      }
    });

    if (widget.isRolling) {
      _animController.repeat();
    }
  }

  @override
  void didUpdateWidget(covariant DiceWidget oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.isRolling != oldWidget.isRolling) {
      if (widget.isRolling) {
        _bounceController.stop();
        _animController.repeat();
      } else {
        _animController.stop();
        _animController.reset();
        _displayValue = widget.value ?? 1;
        _bounceController.forward(from: 0.0);
      }
    } else if (!widget.isRolling && widget.value != null) {
      final changed = widget.value != oldWidget.value;
      _displayValue = widget.value!;
      if (changed) {
        _bounceController.forward(from: 0.0);
      }
    }
  }

  @override
  void dispose() {
    _animController.dispose();
    _bounceController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final activeColor = LudoTheme.getPrimary(widget.playerColor);
    final glowColor = LudoTheme.getGlow(widget.playerColor);

    return GestureDetector(
      onTap: widget.canRoll && !widget.isRolling ? widget.onRoll : null,
      child: AnimatedBuilder(
        animation: Listenable.merge([_animController, _bounceController]),
        builder: (context, child) {
          final rotationAngle = widget.isRolling
              ? _animController.value * 2 * pi
              : 0.0;
          final settleBoost = _bounceController.isAnimating
              ? (1.0 - _bounceAnim.value) * 0.14
              : 0.0;
          final scale = (widget.isRolling
                  ? 0.92
                  : (widget.canRoll ? 1.06 : 1.0)) +
              settleBoost;

          return Transform.scale(
            scale: scale,
            child: Transform.rotate(
              angle: rotationAngle,
              child: Container(
                width: widget.size,
                height: widget.size,
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: widget.canRoll || widget.isRolling
                        ? const [Color(0xFFFFFFFF), Color(0xFFF1F5F9)]
                        : const [Color(0xFFF8FAFC), Color(0xFFE2E8F0)],
                  ),
                  borderRadius: BorderRadius.circular(widget.size * 0.24),
                  border: Border.all(
                    color: widget.canRoll
                        ? activeColor
                        : const Color(0xFF94A3B8),
                    width: widget.canRoll ? 2.8 : 1.5,
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.34),
                      blurRadius: 10,
                      offset: const Offset(2, 5),
                    ),
                    if (widget.canRoll)
                      BoxShadow(
                        color: glowColor.withValues(alpha: 0.65),
                        blurRadius: 18,
                        spreadRadius: 2.5,
                      ),
                  ],
                ),
                child: Container(
                  margin: EdgeInsets.all(widget.size * 0.05),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(widget.size * 0.18),
                    gradient: const LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      colors: [Color(0xFFFFFFFF), Color(0xFFE2E8F0)],
                    ),
                  ),
                  padding: EdgeInsets.all(widget.size * 0.12),
                  child: _buildDiceFace(_displayValue, activeColor),
                ),
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _buildDiceFace(int val, Color dotColor) {
    switch (val) {
      case 1:
        return Center(child: _buildDot(dotColor, isLarge: true));
      case 2:
        return Column(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Align(
              alignment: Alignment.topLeft,
              child: _buildDot(dotColor),
            ),
            Align(
              alignment: Alignment.bottomRight,
              child: _buildDot(dotColor),
            ),
          ],
        );
      case 3:
        return Stack(
          children: [
            Align(
              alignment: Alignment.topLeft,
              child: _buildDot(dotColor),
            ),
            Align(
              alignment: Alignment.center,
              child: _buildDot(dotColor),
            ),
            Align(
              alignment: Alignment.bottomRight,
              child: _buildDot(dotColor),
            ),
          ],
        );
      case 4:
        return Column(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [_buildDot(dotColor), _buildDot(dotColor)],
            ),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [_buildDot(dotColor), _buildDot(dotColor)],
            ),
          ],
        );
      case 5:
        return Stack(
          children: [
            Column(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [_buildDot(dotColor), _buildDot(dotColor)],
                ),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [_buildDot(dotColor), _buildDot(dotColor)],
                ),
              ],
            ),
            Align(
              alignment: Alignment.center,
              child: _buildDot(dotColor),
            ),
          ],
        );
      case 6:
      default:
        return Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Column(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                _buildDot(dotColor),
                _buildDot(dotColor),
                _buildDot(dotColor),
              ],
            ),
            Column(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                _buildDot(dotColor),
                _buildDot(dotColor),
                _buildDot(dotColor),
              ],
            ),
          ],
        );
    }
  }

  Widget _buildDot(Color color, {bool isLarge = false}) {
    final dotSize = isLarge ? widget.size * 0.22 : widget.size * 0.16;
    return Container(
      width: dotSize,
      height: dotSize,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        gradient: RadialGradient(
          center: const Alignment(0.25, 0.25),
          radius: 0.9,
          colors: [
            color,
            Color.lerp(color, Colors.black, 0.28)!,
          ],
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.28),
            blurRadius: 1.5,
            offset: const Offset(0, 1),
          ),
        ],
      ),
    );
  }
}
