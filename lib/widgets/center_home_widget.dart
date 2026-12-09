import 'package:flutter/material.dart';
import '../models/player_color.dart';
import '../theme/ludo_theme.dart';

class CenterHomeWidget extends StatelessWidget {
  final double size;

  const CenterHomeWidget({
    super.key,
    required this.size,
  });

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: size,
      height: size,
      child: CustomPaint(
        painter: _CenterHomePainter(),
        child: Center(
          child: Container(
            width: size * 0.28,
            height: size * 0.28,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              gradient: const RadialGradient(
                center: Alignment(-0.25, -0.25),
                colors: [Color(0xFFFFFBEB), Color(0xFFFEF3C7)],
              ),
              border: Border.all(
                color: const Color(0xFFF59E0B),
                width: 1.8,
              ),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.28),
                  blurRadius: 5,
                  offset: const Offset(0, 2),
                ),
              ],
            ),
            child: Center(
              child: Icon(
                Icons.emoji_events_rounded,
                color: const Color(0xFFD97706),
                size: (size * 0.16).clamp(11.0, 22.0),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _CenterHomePainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);

    Paint triPaint(PlayerColor c, Offset start) {
      return Paint()
        ..shader = LinearGradient(
          begin: Alignment.center,
          end: Alignment.topLeft,
          colors: [
            LudoTheme.getPrimary(c),
            Color.lerp(LudoTheme.getPrimary(c), LudoTheme.getDark(c), 0.35)!,
          ],
        ).createShader(Rect.fromPoints(start, center))
        ..style = PaintingStyle.fill;
    }

    // Top Triangle (Green)
    final pathGreen = Path()
      ..moveTo(0, 0)
      ..lineTo(size.width, 0)
      ..lineTo(center.dx, center.dy)
      ..close();
    canvas.drawPath(pathGreen, triPaint(PlayerColor.green, Offset(size.width * 0.5, 0)));

    // Right Triangle (Yellow)
    final pathYellow = Path()
      ..moveTo(size.width, 0)
      ..lineTo(size.width, size.height)
      ..lineTo(center.dx, center.dy)
      ..close();
    canvas.drawPath(pathYellow, triPaint(PlayerColor.yellow, Offset(size.width, size.height * 0.5)));

    // Bottom Triangle (Blue)
    final pathBlue = Path()
      ..moveTo(size.width, size.height)
      ..lineTo(0, size.height)
      ..lineTo(center.dx, center.dy)
      ..close();
    canvas.drawPath(pathBlue, triPaint(PlayerColor.blue, Offset(size.width * 0.5, size.height)));

    // Left Triangle (Red)
    final pathRed = Path()
      ..moveTo(0, size.height)
      ..lineTo(0, 0)
      ..lineTo(center.dx, center.dy)
      ..close();
    canvas.drawPath(pathRed, triPaint(PlayerColor.red, Offset(0, size.height * 0.5)));

    // Triangle dividing borders
    final borderPaint = Paint()
      ..color = Colors.white.withValues(alpha: 0.85)
      ..strokeWidth = 1.4
      ..style = PaintingStyle.stroke;

    canvas.drawLine(Offset.zero, Offset(size.width, size.height), borderPaint);
    canvas.drawLine(Offset(0, size.height), Offset(size.width, 0), borderPaint);
    canvas.drawRect(
      Offset.zero & size,
      Paint()
        ..color = const Color(0xFF475569)
        ..strokeWidth = 1.5
        ..style = PaintingStyle.stroke,
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
