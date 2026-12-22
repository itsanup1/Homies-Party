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
    bool isDamaged = false,
    bool isCelebrating = false,
    bool isCollecting = false,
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

    // 4. Draw thick ink border style matching Reference 1 & 2
    final inkBorderPaint = Paint()
      ..color = const Color(0xFF14100A)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3.2;

    // 5. Draw glossy sky-blue to cobalt cartoon sphere matching reference images
    final rect = Rect.fromCircle(center: Offset.zero, radius: ball.radius);
    final bodyPaint = Paint()
      ..shader = const RadialGradient(
        center: Alignment(-0.35, -0.42),
        radius: 0.90,
        colors: [
          Color(0xFF56D4FF), // Bright sky-blue highlight
          Color(0xFF148DF5), // Vibrant cartoon blue core
          Color(0xFF0759C9), // Rich mid-cobalt
          Color(0xFF032D7A), // Deep shaded edge
        ],
        stops: [0.0, 0.45, 0.82, 1.0],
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

    // 6b. Secondary cyan harmonic swirl stripe
    final goldStripePaint = Paint()
      ..color = const Color(0xFF8BE4FF).withValues(alpha: 0.35)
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

    // Stylized big white cartoon eyes matching Reference 1 & 2
    final eyeWidth = ball.radius * 0.38;
    final eyeHeight = ball.radius * 0.50 * eyeHeightMod;
    final pupilRadius = eyeWidth * 0.42;

    final leftCenter = Offset(-ball.radius * 0.21 + lookX * 0.35, -ball.radius * 0.12 + lookY * 0.35);
    final rightCenter = Offset(ball.radius * 0.24 + lookX * 0.35, -ball.radius * 0.12 + lookY * 0.35);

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
      inkBorderPaint..strokeWidth = 1.8,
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
      inkBorderPaint..strokeWidth = 1.8,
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

    // 10. Expressive Eyebrows
    final browPaint = Paint()
      ..color = const Color(0xFF140A2B)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.0
      ..strokeCap = StrokeCap.round;
    final browY = -ball.radius * 0.42 + lookY * 0.25;
    if (isDamaged) {
      // Worried / hurt brows
      canvas.drawLine(
        Offset(leftCenter.dx - 4.0, browY + 1.5),
        Offset(leftCenter.dx + 3.5, browY - 1.5),
        browPaint,
      );
      canvas.drawLine(
        Offset(rightCenter.dx - 3.5, browY - 1.5),
        Offset(rightCenter.dx + 4.0, browY + 1.5),
        browPaint,
      );
    } else if (ball.velocity.x.abs() > 140.0 && !isCelebrating) {
      // Determined rolling brows
      canvas.drawLine(
        Offset(leftCenter.dx - 4.0, browY - 1.0),
        Offset(leftCenter.dx + 3.5, browY + 1.2),
        browPaint,
      );
      canvas.drawLine(
        Offset(rightCenter.dx - 3.5, browY + 1.2),
        Offset(rightCenter.dx + 4.0, browY - 1.0),
        browPaint,
      );
    } else {
      // Raised / cheerful brows
      canvas.drawLine(
        Offset(leftCenter.dx - 3.5, browY),
        Offset(leftCenter.dx + 3.5, browY - 1.0),
        browPaint,
      );
      canvas.drawLine(
        Offset(rightCenter.dx - 3.5, browY - 1.0),
        Offset(rightCenter.dx + 3.5, browY),
        browPaint,
      );
    }

    // 11. Expressive Cartoon Mouth
    final mouthCenter = Offset(lookX * 0.35, ball.radius * 0.34 + lookY * 0.25);
    final mouthOutline = Paint()
      ..color = const Color(0xFF140A2B)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.9
      ..strokeCap = StrokeCap.round;
    if (isDamaged) {
      // Surprised / hurt open O-mouth
      canvas.drawOval(
        Rect.fromCenter(center: mouthCenter, width: ball.radius * 0.34, height: ball.radius * 0.36),
        Paint()..color = const Color(0xFF6B0F1A),
      );
      canvas.drawOval(
        Rect.fromCenter(center: mouthCenter, width: ball.radius * 0.34, height: ball.radius * 0.36),
        mouthOutline,
      );
    } else if (isCelebrating || isCollecting) {
      // Big joyful open grin
      final grin = Path()
        ..moveTo(mouthCenter.dx - ball.radius * 0.26, mouthCenter.dy - 1.5)
        ..quadraticBezierTo(mouthCenter.dx, mouthCenter.dy + ball.radius * 0.34, mouthCenter.dx + ball.radius * 0.26, mouthCenter.dy - 1.5)
        ..close();
      canvas.drawPath(grin, Paint()..color = const Color(0xFF6B0F1A));
      canvas.drawPath(grin, mouthOutline);
    } else if (ball.velocity.y.abs() > 190.0) {
      // Excited/surprised jump or fall mouth
      canvas.drawOval(
        Rect.fromCenter(center: mouthCenter, width: ball.radius * 0.24, height: ball.radius * 0.28),
        Paint()..color = const Color(0xFF6B0F1A),
      );
      canvas.drawOval(
        Rect.fromCenter(center: mouthCenter, width: ball.radius * 0.24, height: ball.radius * 0.28),
        mouthOutline,
      );
    } else {
      // Confident friendly cartoon smile
      final smile = Path()
        ..moveTo(mouthCenter.dx - ball.radius * 0.24, mouthCenter.dy - 1.0)
        ..quadraticBezierTo(mouthCenter.dx, mouthCenter.dy + ball.radius * 0.22, mouthCenter.dx + ball.radius * 0.24, mouthCenter.dy - 1.0);
      canvas.drawPath(smile, mouthOutline);
    }

    if (isInvulnerable) {
      canvas.restore(); // Restore invulnerability alpha layer
    }

    canvas.restore();
  }
}
