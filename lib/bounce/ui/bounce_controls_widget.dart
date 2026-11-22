import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../ui/app_palette.dart';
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
    required IconData icon,
    required bool isPressed,
    required ValueChanged<bool> onStateChange,
    required String keyName,
    required String semanticLabel,
    double size = 64.0,
    Color color = AppPalette.panel,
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
          child: Container(
            width: size,
            height: size,
            decoration: BoxDecoration(
              color: isPressed ? color.withValues(alpha: 0.8) : color,
              borderRadius: BorderRadius.circular(size / 2.0),
              border: Border.all(color: AppPalette.ink, width: 3.0),
              boxShadow: isPressed
                  ? const []
                  : const [
                      BoxShadow(
                        color: AppPalette.ink,
                        offset: Offset(0, 4),
                      ),
                    ],
            ),
            child: Icon(
              icon,
              color: AppPalette.cream,
              size: size * 0.48,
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
                  icon: Icons.arrow_back_rounded,
                  isPressed: _leftPressed,
                  onStateChange: (pressed) {
                    setState(() => _leftPressed = pressed);
                    _updateInput();
                  },
                ),
                const SizedBox(width: 16.0),
                _buildButton(
                  keyName: 'bounce_btn_right',
                  semanticLabel: 'Roll Right',
                  icon: Icons.arrow_forward_rounded,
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
              icon: Icons.arrow_upward_rounded,
              size: 72.0,
              color: AppPalette.candy,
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

