import 'dart:math' as math;
import 'package:flutter/material.dart';

import '../models/bounce_models.dart';

/// CustomPainter rendering "Rollie" — the original, acrobatic amber-gold spherical
/// protagonist of Roll Quest.
/// Features dynamic squash & stretch, surface rolling rotation with dual athletic spiral
/// bands, glossy specular highlights, invulnerability aura, and an expressive, lively arcade
/// face that glances in the direction of velocity.
class BounceBallPainter {
  const BounceBallPainter();

  void paint(
    Canvas canvas,
    BallState ball, {
    bool isInvulnerable = false,
    double elapsedTime = 0.0,
  }) {
    canvas.save();

    // 1. Position at ball center
    canvas.translate(ball.position.x, ball.position.y);

    // 2. Invulnerability visual effect (pulsing alpha layer + radiant golden aura)
    if (isInvulnerable) {
      final blinkAlpha = math.sin(elapsedTime * 24.0) > 0 ? 0.45 : 0.95;
      final auraPulse = 3.5 + 2.5 * math.sin(elapsedTime * 16.0);
      final auraPaint = Paint()
        ..color = const Color(0xFFFFD166).withValues(alpha: 0.65)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.8;
      canvas.drawCircle(Offset.zero, ball.radius + auraPulse, auraPaint);

      // Secondary outer energy shimmer ring
      final shimmerPaint = Paint()
        ..color = const Color(0xFFFF9E00).withValues(alpha: 0.35)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.5;
      canvas.drawCircle(Offset.zero, ball.radius + auraPulse + 3.0, shimmerPaint);

      // Modulate ball transparency
      canvas.saveLayer(
        Rect.fromCircle(center: Offset.zero, radius: ball.radius + 14),
        Paint()..color = Colors.white.withValues(alpha: blinkAlpha),
      );
    }

    // 3. Apply dynamic squash and stretch around ball center
    canvas.scale(ball.squashX, ball.squashY);

    // 4. Draw ink shadow / border style
    final inkBorderPaint = Paint()
      ..color = const Color(0xFF140A2B)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.6;

    // 5. Draw warm sunlit-amber to flame-coral gradient body
    final rect = Rect.fromCircle(center: Offset.zero, radius: ball.radius);
    final bodyPaint = Paint()
      ..shader = const RadialGradient(
        center: Alignment(-0.35, -0.45),
        radius: 0.88,
        colors: [
          Color(0xFFFFD166), // Sunlit gold apex
          Color(0xFFFB8500), // Vibrant tangerine core
          Color(0xFFD00000), // Rich flame coral
          Color(0xFF5A000F), // Deep shaded crimson base
        ],
        stops: [0.0, 0.42, 0.82, 1.0],
      ).createShader(rect);

    canvas.drawCircle(Offset.zero, ball.radius, bodyPaint);

    // 6. Rolling surface ribbons / swirl texture rotating with ball.rotation
    canvas.save();
    // Clip pattern strictly to the sphere boundary
    final ballClip = Path()..addOval(rect);
    canvas.clipPath(ballClip);

    // Rotate around center by tracked rolling angle
    canvas.rotate(ball.rotation);

    // 6a. Main athletic acrobatic swirl ribbon (cream silk with gold edging)
    final ribbonPaint = Paint()
      ..color = const Color(0xFFFFFDF7).withValues(alpha: 0.45)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3.2
      ..strokeCap = StrokeCap.round;

    final ribbonPath = Path();
    ribbonPath.moveTo(-ball.radius * 0.1, -ball.radius);
    ribbonPath.cubicTo(
      ball.radius * 0.80, -ball.radius * 0.35,
      ball.radius * 0.60, ball.radius * 0.45,
      -ball.radius * 0.2, ball.radius,
    );
    canvas.drawPath(ribbonPath, ribbonPaint);

    // 6b. Secondary gold harmonic swirl stripe
    final goldStripePaint = Paint()
      ..color = const Color(0xFFFFD166).withValues(alpha: 0.35)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.8;

    final goldPath = Path();
    goldPath.moveTo(-ball.radius, -ball.radius * 0.2);
    goldPath.cubicTo(
      -ball.radius * 0.3, ball.radius * 0.5,
      ball.radius * 0.3, ball.radius * 0.5,
      ball.radius, -ball.radius * 0.2,
    );
    canvas.drawPath(goldPath, goldStripePaint);

    // 6c. Deep underside contour shading arc
    final underShadePaint = Paint()
      ..color = const Color(0xFF4A000A).withValues(alpha: 0.30)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.2;

    final underPath = Path();
    underPath.moveTo(-ball.radius * 0.7, ball.radius * 0.6);
    underPath.quadraticBezierTo(0, ball.radius * 0.95, ball.radius * 0.7, ball.radius * 0.6);
    canvas.drawPath(underPath, underShadePaint);

    canvas.restore(); // Restore clip and rotation for facial features & highlight

    // 7. Outer solid ink border outline
    canvas.drawCircle(Offset.zero, ball.radius, inkBorderPaint);

    // 8. Glossy specular highlights at top-left
    final highlightPaint = Paint()
      ..color = Colors.white.withValues(alpha: 0.75)
      ..style = PaintingStyle.fill;
    canvas.drawOval(
      Rect.fromCenter(
        center: Offset(-ball.radius * 0.35, -ball.radius * 0.35),
        width: ball.radius * 0.38,
        height: ball.radius * 0.26,
      ),
      highlightPaint,
    );
    // Micro highlight glint
    canvas.drawCircle(
      Offset(-ball.radius * 0.15, -ball.radius * 0.48),
      ball.radius * 0.08,
      Paint()..color = Colors.white.withValues(alpha: 0.85),
    );

    // 9. Expressive Arcade Mascot Facial Features
    // Calculate eye look-ahead shifts based on ball velocity
    final lookX = (ball.velocity.x / 200.0).clamp(-1.0, 1.0) * 3.2;
    final lookY = (ball.velocity.y / 400.0).clamp(-1.0, 1.0) * 2.2;
    final isJumping = ball.velocity.y < -120.0;
    final eyeHeightMod = isJumping ? 1.25 : 1.0;

    final eyeWhitePaint = Paint()..color = const Color(0xFFFFFDF7);
    final pupilPaint = Paint()..color = const Color(0xFF140A2B);
    final gleamPaint = Paint()..color = Colors.white;

    // Stylized eye dimensions
    final eyeWidth = ball.radius * 0.32;
    final eyeHeight = ball.radius * 0.42 * eyeHeightMod;
    final pupilRadius = eyeWidth * 0.45;

    final leftCenter = Offset(-ball.radius * 0.20 + lookX * 0.35, -ball.radius * 0.10 + lookY * 0.35);
    final rightCenter = Offset(ball.radius * 0.25 + lookX * 0.35, -ball.radius * 0.10 + lookY * 0.35);

    // Left Eye
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromCenter(center: leftCenter, width: eyeWidth, height: eyeHeight),
        Radius.circular(eyeWidth / 2.0),
      ),
      eyeWhitePaint,
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromCenter(center: leftCenter, width: eyeWidth, height: eyeHeight),
        Radius.circular(eyeWidth / 2.0),
      ),
      inkBorderPaint..strokeWidth = 1.2,
    );
    final leftPupilPos = leftCenter + Offset(lookX * 0.5, lookY * 0.5);
    canvas.drawCircle(leftPupilPos, pupilRadius, pupilPaint);
    canvas.drawCircle(leftPupilPos + const Offset(-1.2, -1.2), pupilRadius * 0.45, gleamPaint);

    // Right Eye
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromCenter(center: rightCenter, width: eyeWidth, height: eyeHeight),
        Radius.circular(eyeWidth / 2.0),
      ),
      eyeWhitePaint,
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromCenter(center: rightCenter, width: eyeWidth, height: eyeHeight),
        Radius.circular(eyeWidth / 2.0),
      ),
      inkBorderPaint..strokeWidth = 1.2,
    );
    final rightPupilPos = rightCenter + Offset(lookX * 0.5, lookY * 0.5);
    canvas.drawCircle(rightPupilPos, pupilRadius, pupilPaint);
    canvas.drawCircle(rightPupilPos + const Offset(-1.2, -1.2), pupilRadius * 0.45, gleamPaint);

    // Cute cheeks blush
    final blushPaint = Paint()
      ..color = const Color(0xFFFF0055).withValues(alpha: 0.35);
    canvas.drawOval(
      Rect.fromCenter(center: leftCenter + Offset(-2.0, eyeHeight * 0.65), width: 5.0, height: 3.0),
      blushPaint,
    );
    canvas.drawOval(
      Rect.fromCenter(center: rightCenter + Offset(2.0, eyeHeight * 0.65), width: 5.0, height: 3.0),
      blushPaint,
    );

    if (isInvulnerable) {
      canvas.restore(); // Restore invulnerability alpha layer
    }

    canvas.restore();
  }
}
