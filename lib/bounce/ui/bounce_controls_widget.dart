import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../physics/bounce_controller.dart';

/// On-screen mobile touch controls for the Bounce platformer.
/// Provides Left and Right hold-to-roll buttons and a dedicated Jump button.
class BounceControlsWidget extends StatefulWidget {
  final BounceController controller;

  const BounceControlsWidget({
    super.key,
    required this.controller,
  });

  @override
  State<BounceControlsWidget> createState() => _BounceControlsWidgetState();
}

class _BounceControlsWidgetState extends State<BounceControlsWidget> {
  bool _leftPressed = false;
  bool _rightPressed = false;
  bool _jumpPressed = false;

  void _updateInput() {
    double horizontal = 0.0;
    if (_leftPressed && !_rightPressed) {
      horizontal = -1.0;
    } else if (_rightPressed && !_leftPressed) {
      horizontal = 1.0;
    }
    widget.controller.setHorizontalInput(horizontal);
    widget.controller.setJumpPressed(_jumpPressed);
  }

  Widget _buildButton({
    required String assetPath,
    required IconData fallbackIcon,
    required bool isPressed,
    required ValueChanged<bool> onStateChange,
    required String keyName,
    required String semanticLabel,
    double size = 68.0,
  }) {
    return Semantics(
      button: true,
      label: semanticLabel,
      child: Listener(
        behavior: HitTestBehavior.opaque,
        key: Key(keyName),
        onPointerDown: (_) {
          HapticFeedback.lightImpact();
          onStateChange(true);
        },
        onPointerUp: (_) => onStateChange(false),
        onPointerCancel: (_) => onStateChange(false),
        child: AnimatedScale(
          scale: isPressed ? 0.90 : 1.0,
          duration: const Duration(milliseconds: 80),
          child: Opacity(
            opacity: isPressed ? 1.0 : 0.88,
            child: Image.asset(
              assetPath,
              width: size,
              height: size,
              fit: BoxFit.contain,
              errorBuilder: (_, _, _) => Container(
                width: size,
                height: size,
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.20),
                  shape: BoxShape.circle,
                  border: Border.all(color: Colors.white70, width: 2.5),
                ),
                child: Icon(fallbackIcon, color: Colors.white, size: size * 0.52),
              ),
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 24.0, vertical: 16.0),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            // Directional Buttons (Left & Right)
            Row(
              children: [
                _buildButton(
                  keyName: 'bounce_btn_left',
                  semanticLabel: 'Roll Left',
                  assetPath: 'assets/bounce/art/btn_hex_left.png',
                  fallbackIcon: Icons.chevron_left_rounded,
                  isPressed: _leftPressed,
                  onStateChange: (pressed) {
                    setState(() => _leftPressed = pressed);
                    _updateInput();
                  },
                ),
                const SizedBox(width: 14.0),
                _buildButton(
                  keyName: 'bounce_btn_right',
                  semanticLabel: 'Roll Right',
                  assetPath: 'assets/bounce/art/btn_hex_right.png',
                  fallbackIcon: Icons.chevron_right_rounded,
                  isPressed: _rightPressed,
                  onStateChange: (pressed) {
                    setState(() => _rightPressed = pressed);
                    _updateInput();
                  },
                ),
              ],
            ),

            // Jump Button
            _buildButton(
              keyName: 'bounce_btn_jump',
              semanticLabel: 'Jump',
              assetPath: 'assets/bounce/art/btn_hex_jump.png',
              fallbackIcon: Icons.keyboard_arrow_up_rounded,
              size: 74.0,
              isPressed: _jumpPressed,
              onStateChange: (pressed) {
                setState(() => _jumpPressed = pressed);
                _updateInput();
              },
            ),
          ],
        ),
      ),
    );
  }
}

