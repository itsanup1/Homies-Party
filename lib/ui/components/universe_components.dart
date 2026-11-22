import 'package:flutter/material.dart';
import '../../theme/universe_tokens.dart';

enum UniverseButtonVariant { primary, wildcard, secondary, ghost, danger }

/// Tactile, responsive button adhering to the Universe design tokens.
class UniverseButton extends StatefulWidget {
  final String label;
  final VoidCallback? onPressed;
  final Widget? icon;
  final UniverseButtonVariant variant;
  final bool isFullWidth;
  final double height;

  const UniverseButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.icon,
    this.variant = UniverseButtonVariant.primary,
    this.isFullWidth = false,
    this.height = 48.0,
  });

  @override
  State<UniverseButton> createState() => _UniverseButtonState();
}

class _UniverseButtonState extends State<UniverseButton> {
  bool _isPressed = false;

  @override
  Widget build(BuildContext context) {
    Color bg;
    Color fg;
    Border? border;

    switch (widget.variant) {
      case UniverseButtonVariant.wildcard:
        bg = UniverseTokens.accentWildcard;
        fg = const Color(0xFF0B0E14); // High contrast dark text on acid lime
        border = Border.all(color: const Color(0xFFE6FF80), width: 1);
        break;
      case UniverseButtonVariant.secondary:
        bg = UniverseTokens.surfaceNested;
        fg = UniverseTokens.textPrimary;
        border = Border.all(color: UniverseTokens.border, width: 1);
        break;
      case UniverseButtonVariant.ghost:
        bg = Colors.transparent;
        fg = UniverseTokens.textSecondary;
        border = Border.all(color: UniverseTokens.border, width: 1);
        break;
      case UniverseButtonVariant.danger:
        bg = UniverseTokens.errorRed.withAlpha(35);
        fg = UniverseTokens.errorRed;
        border = Border.all(color: UniverseTokens.errorRed.withAlpha(80), width: 1);
        break;
      case UniverseButtonVariant.primary:
        bg = UniverseTokens.accentPrimary;
        fg = Colors.white;
        border = null;
        break;
    }

    final buttonWidget = AnimatedContainer(
      duration: const Duration(milliseconds: 120),
      height: widget.height,
      padding: const EdgeInsets.symmetric(horizontal: 20),
      decoration: BoxDecoration(
        color: widget.onPressed == null ? bg.withAlpha(70) : bg,
        borderRadius: BorderRadius.circular(UniverseTokens.radiusMedium),
        border: border,
      ),
      child: Row(
        mainAxisSize: widget.isFullWidth ? MainAxisSize.max : MainAxisSize.min,
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          if (widget.icon != null) ...[
            widget.icon!,
            const SizedBox(width: 8),
          ],
          Flexible(
            child: Text(
              widget.label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: UniverseTokens.buttonLabel.copyWith(
                color: widget.onPressed == null ? fg.withAlpha(120) : fg,
              ),
            ),
          ),
        ],
      ),
    );

    return GestureDetector(
      onTapDown: widget.onPressed != null ? (_) => setState(() => _isPressed = true) : null,
      onTapUp: widget.onPressed != null ? (_) => setState(() => _isPressed = false) : null,
      onTapCancel: () => setState(() => _isPressed = false),
      onTap: widget.onPressed,
      child: Transform.scale(
        scale: _isPressed ? 0.97 : 1.0,
        child: buttonWidget,
      ),
    );
  }
}

/// Solid slate card with crisp border and consistent padding.
class UniverseCard extends StatelessWidget {
  final Widget child;
  final EdgeInsetsGeometry padding;
  final VoidCallback? onTap;
  final Color? backgroundColor;
  final Border? customBorder;

  const UniverseCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(16),
    this.onTap,
    this.backgroundColor,
    this.customBorder,
  });

  @override
  Widget build(BuildContext context) {
    final decoration = BoxDecoration(
      color: backgroundColor ?? UniverseTokens.surface,
      borderRadius: BorderRadius.circular(UniverseTokens.radiusMedium),
      border: customBorder ?? Border.all(color: UniverseTokens.border, width: 1),
    );

    if (onTap == null) {
      return Container(
        padding: padding,
        decoration: decoration,
        child: child,
      );
    }

    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(UniverseTokens.radiusMedium),
        splashColor: UniverseTokens.accentPrimary.withAlpha(30),
        highlightColor: UniverseTokens.surfaceNested,
        child: Container(
          padding: padding,
          decoration: decoration,
          child: child,
        ),
      ),
    );
  }
}

/// Category, player count, or online indicator pill badge.
class BadgePill extends StatelessWidget {
  final String text;
  final Color? color;
  final Color? textColor;
  final Widget? icon;

  const BadgePill({
    super.key,
    required this.text,
    this.color,
    this.textColor,
    this.icon,
  });

  @override
  Widget build(BuildContext context) {
    final bg = color ?? UniverseTokens.surfaceNested;
    final fg = textColor ?? UniverseTokens.textSecondary;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(UniverseTokens.radiusPill),
        border: Border.all(color: UniverseTokens.border, width: 0.5),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            icon!,
            const SizedBox(width: 4),
          ],
          Text(
            text.toUpperCase(),
            style: UniverseTokens.labelSmall.copyWith(
              color: fg,
              fontSize: 10,
            ),
          ),
        ],
      ),
    );
  }
}
