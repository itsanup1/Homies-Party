import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../bowling_config.dart';
import '../models/bowling_models.dart';

/// 3D perspective projection and visual painter for the bowling lane, pins, ball, and alley.
class BowlingLanePainter extends CustomPainter {
  final BowlingBall ball;
  final List<BowlingPin> pins;
  final bool isAiming;
  final double aimAngle;
  final double spinHook;
  final double startX;

  BowlingLanePainter({
    required this.ball,
    required this.pins,
    required this.isAiming,
    required this.aimAngle,
    required this.spinHook,
    required this.startX,
  });

  @override
  void paint(Canvas canvas, Size size) {
    // 1. Draw atmospheric alley background
    _drawAlleyBackdrop(canvas, size);

    // 2. Setup 3D camera projection parameters
    final camera = _CameraProjection(size);

    // 3. Draw gutters (left and right)
    _drawGutters(canvas, camera);

    // 4. Draw polished wooden lane surface with planks, arrows, and foul line
    _drawWoodenLane(canvas, camera);

    // 5. Draw pin deck pit and lane-end masking
    _drawPinDeckPit(canvas, camera);

    // 6. Draw aim guide line if aiming
    if (isAiming) {
      _drawAimGuide(canvas, camera);
    }

    // 7. Sort pins and ball by depth (Y coordinate) so far objects draw first
    _drawPinsAndBallSorted(canvas, camera);
  }

  void _drawAlleyBackdrop(Canvas canvas, Size size) {
    // Deep neon arcade alley backdrop: midnight blue to deep violet gradient
    final bgPaint = Paint()
      ..shader = const LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [
          Color(0xFF0D111A),
          Color(0xFF131826),
          Color(0xFF1A1F30),
          Color(0xFF151928),
        ],
        stops: [0.0, 0.28, 0.55, 1.0],
      ).createShader(Rect.fromLTWH(0, 0, size.width, size.height));
    canvas.drawRect(Rect.fromLTWH(0, 0, size.width, size.height), bgPaint);

    // Subtle alley floor lighting glow + twin overhead lane spotlights
    final glowPaint = Paint()
      ..shader = RadialGradient(
        center: const Alignment(0.0, -0.45),
        radius: 0.75,
        colors: [
          const Color(0x454A90E2),
          const Color(0x203A4D80),
          Colors.transparent,
        ],
      ).createShader(Rect.fromLTWH(0, 0, size.width, size.height));
    canvas.drawRect(Rect.fromLTWH(0, 0, size.width, size.height), glowPaint);

    final spotPaint = Paint()..color = const Color(0xFFFBBF24).withValues(alpha: 0.18);
    canvas.drawCircle(Offset(size.width * 0.32, size.height * 0.14), 26, spotPaint);
    canvas.drawCircle(Offset(size.width * 0.68, size.height * 0.14), 26, spotPaint);
  }

  void _drawWoodenLane(Canvas canvas, _CameraProjection cam) {
    final halfW = BowlingConfig.laneHalfWidth;
    final laneY0 = 0.0;
    final laneY1 = BowlingConfig.laneLength + 80.0;

    // Lane corners
    final pFL = cam.project(Vector3(-halfW, laneY0, 0.0)); // Front Left
    final pFR = cam.project(Vector3(halfW, laneY0, 0.0)); // Front Right
    final pBL = cam.project(Vector3(-halfW, laneY1, 0.0)); // Back Left
    final pBR = cam.project(Vector3(halfW, laneY1, 0.0)); // Back Right

    final lanePath = Path()
      ..moveTo(pFL.dx, pFL.dy)
      ..lineTo(pFR.dx, pFR.dy)
      ..lineTo(pBR.dx, pBR.dy)
      ..lineTo(pBL.dx, pBL.dy)
      ..close();

    // Polished blonde maple wood gradient
    final lanePaint = Paint()
      ..shader = LinearGradient(
        begin: Alignment.bottomCenter,
        end: Alignment.topCenter,
        colors: const [
          Color(0xFFE8BE88), // Warm maple front
          Color(0xFFDEAF74),
          Color(0xFFCE9B5C),
          Color(0xFFB57F43), // Slightly darker perspective back
        ],
      ).createShader(Rect.fromLTWH(0, 0, cam.size.width, cam.size.height));
    canvas.drawPath(lanePath, lanePaint);

    // Clip to lane to draw longitudinal maple planks & target markers
    canvas.save();
    canvas.clipPath(lanePath);

    // Draw maple planks (7 planks across lane width)
    const int plankCount = 7;
    final plankWidth = BowlingConfig.laneWidth / plankCount;
    final plankLinePaint = Paint()
      ..color = const Color(0x35784C1C)
      ..strokeWidth = 1.0
      ..style = PaintingStyle.stroke;

    for (int i = 1; i < plankCount; i++) {
      final px = -halfW + i * plankWidth;
      final start = cam.project(Vector3(px, laneY0, 0.0));
      final end = cam.project(Vector3(px, laneY1, 0.0));
      canvas.drawLine(start, end, plankLinePaint);
    }

    // Polished oil-pattern center sheen along the maple lane
    final sheenFL = cam.project(Vector3(-halfW * 0.45, laneY0, 0.0));
    final sheenFR = cam.project(Vector3(halfW * 0.45, laneY0, 0.0));
    final sheenBL = cam.project(Vector3(-halfW * 0.45, laneY1, 0.0));
    final sheenBR = cam.project(Vector3(halfW * 0.45, laneY1, 0.0));
    final sheenPath = Path()
      ..moveTo(sheenFL.dx, sheenFL.dy)
      ..lineTo(sheenFR.dx, sheenFR.dy)
      ..lineTo(sheenBR.dx, sheenBR.dy)
      ..lineTo(sheenBL.dx, sheenBL.dy)
      ..close();
    canvas.drawPath(
      sheenPath,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.bottomCenter,
          end: Alignment.topCenter,
          colors: [
            Colors.white.withValues(alpha: 0.14),
            Colors.white.withValues(alpha: 0.02),
          ],
        ).createShader(Rect.fromLTWH(0, 0, cam.size.width, cam.size.height)),
    );

    // Target Range Finder Arrows (inverted chevrons at Y = 450 cm)
    _drawTargetArrows(canvas, cam, 460.0);

    // Target dots at Y = 280 cm
    _drawTargetDots(canvas, cam, 280.0);

    // Foul line (thick dark mahogany stripe at Y = 60 cm)
    final fLeft = cam.project(Vector3(-halfW, 60.0, 0.0));
    final fRight = cam.project(Vector3(halfW, 60.0, 0.0));
    final foulPaint = Paint()
      ..color = const Color(0xFF2C1810)
      ..strokeWidth = 3.5
      ..strokeCap = StrokeCap.square;
    canvas.drawLine(fLeft, fRight, foulPaint);

    canvas.restore();
  }

  void _drawTargetArrows(Canvas canvas, _CameraProjection cam, double y) {
    const arrowX = [-30.0, -20.0, -10.0, 0.0, 10.0, 20.0, 30.0];
    final arrowPaint = Paint()
      ..color = const Color(0x954A2810)
      ..style = PaintingStyle.fill;

    for (final x in arrowX) {
      final tip = cam.project(Vector3(x, y + 40.0, 0.0));
      final left = cam.project(Vector3(x - 3.2, y, 0.0));
      final right = cam.project(Vector3(x + 3.2, y, 0.0));
      final notch = cam.project(Vector3(x, y + 14.0, 0.0));

      final p = Path()
        ..moveTo(tip.dx, tip.dy)
        ..lineTo(right.dx, right.dy)
        ..lineTo(notch.dx, notch.dy)
        ..lineTo(left.dx, left.dy)
        ..close();
      canvas.drawPath(p, arrowPaint);
    }
  }

  void _drawTargetDots(Canvas canvas, _CameraProjection cam, double y) {
    const dotX = [-36.0, -24.0, -12.0, 0.0, 12.0, 24.0, 36.0];
    final dotPaint = Paint()
      ..color = const Color(0x754A2810)
      ..style = PaintingStyle.fill;

    for (final x in dotX) {
      final pos = cam.project(Vector3(x, y, 0.0));
      canvas.drawCircle(pos, 2.4, dotPaint);
    }
  }

  void _drawGutters(Canvas canvas, _CameraProjection cam) {
    final halfW = BowlingConfig.laneHalfWidth;
    final gw = BowlingConfig.gutterWidth;
    final laneY0 = 0.0;
    final laneY1 = BowlingConfig.laneLength + 80.0;

    // Left Gutter
    final gL1 = cam.project(Vector3(-halfW - gw, laneY0, 0.0));
    final gL2 = cam.project(Vector3(-halfW, laneY0, 0.0));
    final gL3 = cam.project(Vector3(-halfW, laneY1, 0.0));
    final gL4 = cam.project(Vector3(-halfW - gw, laneY1, 0.0));

    final leftGutter = Path()
      ..moveTo(gL1.dx, gL1.dy)
      ..lineTo(gL2.dx, gL2.dy)
      ..lineTo(gL3.dx, gL3.dy)
      ..lineTo(gL4.dx, gL4.dy)
      ..close();

    final gutterPaintL = Paint()
      ..shader = LinearGradient(
        begin: Alignment.centerLeft,
        end: Alignment.centerRight,
        colors: const [
          Color(0xFF181C24),
          Color(0xFF282F3E),
          Color(0xFF141720),
        ],
      ).createShader(Rect.fromLTWH(0, 0, cam.size.width, cam.size.height));
    canvas.drawPath(leftGutter, gutterPaintL);

    // Right Gutter
    final gR1 = cam.project(Vector3(halfW, laneY0, 0.0));
    final gR2 = cam.project(Vector3(halfW + gw, laneY0, 0.0));
    final gR3 = cam.project(Vector3(halfW + gw, laneY1, 0.0));
    final gR4 = cam.project(Vector3(halfW, laneY1, 0.0));

    final rightGutter = Path()
      ..moveTo(gR1.dx, gR1.dy)
      ..lineTo(gR2.dx, gR2.dy)
      ..lineTo(gR3.dx, gR3.dy)
      ..lineTo(gR4.dx, gR4.dy)
      ..close();

    final gutterPaintR = Paint()
      ..shader = LinearGradient(
        begin: Alignment.centerLeft,
        end: Alignment.centerRight,
        colors: const [
          Color(0xFF141720),
          Color(0xFF282F3E),
          Color(0xFF181C24),
        ],
      ).createShader(Rect.fromLTWH(0, 0, cam.size.width, cam.size.height));
    canvas.drawPath(rightGutter, gutterPaintR);

    // Metallic gutter guard rail highlight
    final railPaint = Paint()
      ..color = const Color(0x35FFFFFF)
      ..strokeWidth = 1.0
      ..style = PaintingStyle.stroke;
    canvas.drawLine(gL2, gL3, railPaint);
    canvas.drawLine(gR1, gR4, railPaint);
  }

  void _drawPinDeckPit(Canvas canvas, _CameraProjection cam) {
    final halfW = BowlingConfig.laneHalfWidth + BowlingConfig.gutterWidth;
    final yStart = BowlingConfig.laneLength + 70.0;
    final yEnd = BowlingConfig.laneLength + BowlingConfig.pitLength;

    final p1 = cam.project(Vector3(-halfW, yStart, 0.0));
    final p2 = cam.project(Vector3(halfW, yStart, 0.0));
    final p3 = cam.project(Vector3(halfW, yEnd, 0.0));
    final p4 = cam.project(Vector3(-halfW, yEnd, 0.0));

    // Dark pit cavity
    final pitPath = Path()
      ..moveTo(p1.dx, p1.dy)
      ..lineTo(p2.dx, p2.dy)
      ..lineTo(p3.dx, p3.dy)
      ..lineTo(p4.dx, p4.dy)
      ..close();
    canvas.drawPath(pitPath, Paint()..color = const Color(0xFF0A0D14));

    // Pinsetter canopy backdrop arch
    final canopyTop = cam.project(Vector3(0.0, yEnd, 120.0));
    final canopyLeft = cam.project(Vector3(-halfW * 1.15, yEnd, 0.0));
    final canopyRight = cam.project(Vector3(halfW * 1.15, yEnd, 0.0));

    final canopyPath = Path()
      ..moveTo(canopyLeft.dx, canopyLeft.dy)
      ..lineTo(canopyLeft.dx, canopyTop.dy)
      ..lineTo(canopyRight.dx, canopyTop.dy)
      ..lineTo(canopyRight.dx, canopyRight.dy)
      ..close();

    final canopyPaint = Paint()
      ..shader = const LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [
          Color(0xFF1E2638),
          Color(0xFF141926),
          Color(0xFF0C0F17),
        ],
      ).createShader(Rect.fromLTWH(0, 0, cam.size.width, cam.size.height));
    canvas.drawPath(canopyPath, canopyPaint);

    // Neon pinsetter rim glow
    final neonPaint = Paint()
      ..color = const Color(0xFF4AC2E2)
      ..strokeWidth = 2.5
      ..style = PaintingStyle.stroke;
    canvas.drawLine(
      Offset(canopyLeft.dx, canopyTop.dy),
      Offset(canopyRight.dx, canopyTop.dy),
      neonPaint,
    );
  }

  void _drawAimGuide(Canvas canvas, _CameraProjection cam) {
    // Project parabolic/hooked aim trajectory points up the lane
    final points = <Offset>[];
    const steps = 18;
    final totalY = BowlingConfig.laneLength * 0.95;

    for (int i = 0; i <= steps; i++) {
      final t = i / steps;
      final y = BowlingConfig.ballStartZ + t * (totalY - BowlingConfig.ballStartZ);

      // Trajectory accounts for aim angle and projected hook curve
      final laneProgress = (y / BowlingConfig.laneLength).clamp(0.0, 1.0);
      final curveDrift = spinHook * 28.0 * (laneProgress * laneProgress);
      final straightX = startX + math.tan(aimAngle) * (y - BowlingConfig.ballStartZ);
      final x = (straightX + curveDrift)
          .clamp(-BowlingConfig.laneHalfWidth + 6.0, BowlingConfig.laneHalfWidth - 6.0);

      points.add(cam.project(Vector3(x, y, 0.0)));
    }

    if (points.length < 2) return;

    // Glowing dashed aim arc
    final guidePaint = Paint()
      ..shader = LinearGradient(
        begin: Alignment.bottomCenter,
        end: Alignment.topCenter,
        colors: const [
          Color(0xE0FFD54F), // Amber gold near ball
          Color(0x90FFD54F),
          Color(0x40FFD54F),
        ],
      ).createShader(Rect.fromLTWH(0, 0, cam.size.width, cam.size.height))
      ..strokeWidth = 3.0
      ..strokeCap = StrokeCap.round
      ..style = PaintingStyle.stroke;

    final path = Path()..moveTo(points.first.dx, points.first.dy);
    for (int i = 1; i < points.length; i++) {
      path.lineTo(points[i].dx, points[i].dy);
    }
    canvas.drawPath(path, guidePaint);

    // Target reticle / arrow at end of guide
    final endPoint = points.last;
    final reticlePaint = Paint()
      ..color = const Color(0xFFFFD54F)
      ..style = PaintingStyle.fill;
    canvas.drawCircle(endPoint, 4.5, reticlePaint);
  }

  void _drawPinsAndBallSorted(Canvas canvas, _CameraProjection cam) {
    // Group all renderable 3D entities
    final entities = <_RenderEntity>[];

    for (final pin in pins) {
      if (!pin.isCleared) {
        entities.add(_RenderEntity(
          y: pin.position.y,
          draw: (c) => _drawPin(c, cam, pin),
        ));
      }
    }

    // Add ball if active or on lane
    entities.add(_RenderEntity(
      y: ball.position.y,
      draw: (c) => _drawBall(c, cam, ball),
    ));

    // Sort far-to-near (highest Y to lowest Y in lane space)
    entities.sort((a, b) => b.y.compareTo(a.y));

    for (final entity in entities) {
      entity.draw(canvas);
    }
  }

  void _drawPin(Canvas canvas, _CameraProjection cam, BowlingPin pin) {
    final basePos = cam.project(pin.position);
    final scale = math.max(0.48, cam.getScale(pin.position.y));

    final pinW = 18.0 * scale;
    final pinH = 50.0 * scale;

    canvas.save();
    canvas.translate(basePos.dx, basePos.dy);

    // Drop shadow
    final shadowPaint = Paint()
      ..color = const Color(0x60000000)
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 2.5);
    canvas.drawOval(
      Rect.fromCenter(
        center: Offset(0, 2.0 * scale),
        width: pinW * 1.6,
        height: pinW * 0.75,
      ),
      shadowPaint,
    );

    // Apply tilt/tumble rotation if knocked
    if (pin.tiltAngle > 0.05) {
      final tiltSign = pin.velocity.x >= 0 ? 1.0 : -1.0;
      canvas.rotate(pin.tiltAngle * tiltSign);
    }

    // Classic Bowling Pin Silhouette Path
    final path = Path();
    path.moveTo(-pinW * 0.35, 0); // Base left
    path.lineTo(pinW * 0.35, 0); // Base right
    // Belly bulge
    path.cubicTo(
      pinW * 0.58, -pinH * 0.25,
      pinW * 0.52, -pinH * 0.45,
      pinW * 0.22, -pinH * 0.65, // Neck right
    );
    // Head bulge
    path.cubicTo(
      pinW * 0.32, -pinH * 0.80,
      pinW * 0.26, -pinH * 0.98,
      0, -pinH, // Crown tip
    );
    path.cubicTo(
      -pinW * 0.26, -pinH * 0.98,
      -pinW * 0.32, -pinH * 0.80,
      -pinW * 0.22, -pinH * 0.65, // Neck left
    );
    path.cubicTo(
      -pinW * 0.52, -pinH * 0.45,
      -pinW * 0.58, -pinH * 0.25,
      -pinW * 0.35, 0, // Base left
    );
    path.close();

    // Glossy White Plastic/Wood Shader
    final bodyPaint = Paint()
      ..shader = LinearGradient(
        begin: Alignment.centerLeft,
        end: Alignment.centerRight,
        colors: const [
          Color(0xFFE2E4E8),
          Color(0xFFFFFFFF),
          Color(0xFFF0F2F5),
          Color(0xFFBAC0CB),
        ],
        stops: const [0.0, 0.35, 0.70, 1.0],
      ).createShader(Rect.fromLTWH(-pinW, -pinH, pinW * 2, pinH));
    canvas.drawPath(path, bodyPaint);

    // Outer subtle outline
    final strokePaint = Paint()
      ..color = const Color(0x50606875)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 0.9 * scale;
    canvas.drawPath(path, strokePaint);

    // Red Neck Stripes (Signature double stripes)
    final clipPath = Path.from(path);
    canvas.save();
    canvas.clipPath(clipPath);

    final stripePaint = Paint()
      ..color = const Color(0xFFDC2626)
      ..style = PaintingStyle.fill;

    // Stripe 1
    canvas.drawRect(
      Rect.fromLTWH(-pinW, -pinH * 0.73, pinW * 2, pinH * 0.055),
      stripePaint,
    );
    // Stripe 2
    canvas.drawRect(
      Rect.fromLTWH(-pinW, -pinH * 0.64, pinW * 2, pinH * 0.055),
      stripePaint,
    );

    canvas.restore();
    canvas.restore();
  }

  void _drawBall(Canvas canvas, _CameraProjection cam, BowlingBall ball) {
    final pos = cam.project(ball.position);
    final scale = math.max(0.48, cam.getScale(ball.position.y));
    final radius = (BowlingConfig.ballRadius * 1.55 * scale).clamp(11.0, 36.0);

    canvas.save();
    canvas.translate(pos.dx, pos.dy);

    // Ball Ground Shadow
    final shadowPaint = Paint()
      ..color = const Color(0x65000000)
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 4.0);
    canvas.drawOval(
      Rect.fromCenter(
        center: Offset(0, radius * 0.75),
        width: radius * 1.7,
        height: radius * 0.65,
      ),
      shadowPaint,
    );

    // Deep Cosmic Marble Ball Body Gradient
    final ballPaint = Paint()
      ..shader = RadialGradient(
        center: const Alignment(-0.35, -0.40),
        radius: 0.85,
        colors: const [
          Color(0xFF42A5F5), // Electric blue highlight
          Color(0xFF1E3A8A), // Rich cobalt core
          Color(0xFF0F172A), // Deep navy shadow
          Color(0xFF020617),
        ],
        stops: const [0.0, 0.45, 0.85, 1.0],
      ).createShader(Rect.fromCircle(center: Offset.zero, radius: radius));
    canvas.drawCircle(Offset.zero, radius, ballPaint);

    // Specular Highlight Spot
    final specPaint = Paint()
      ..color = const Color(0xAAFFFFFF)
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 1.5);
    canvas.drawCircle(
      Offset(-radius * 0.32, -radius * 0.36),
      radius * 0.22,
      specPaint,
    );

    // Three Finger Holes
    final holePaint = Paint()..color = const Color(0xFF0B1120);
    final holeBorder = Paint()
      ..color = const Color(0x40FFFFFF)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 0.8;

    final holeR = radius * 0.12;
    final h1 = Offset(-radius * 0.12, radius * 0.05);
    final h2 = Offset(radius * 0.15, radius * 0.02);
    final h3 = Offset(0.0, -radius * 0.18);

    for (final h in [h1, h2, h3]) {
      canvas.drawCircle(h, holeR, holePaint);
      canvas.drawCircle(h, holeR, holeBorder);
    }

    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant BowlingLanePainter oldDelegate) => true;
}

class _RenderEntity {
  final double y;
  final void Function(Canvas) draw;

  _RenderEntity({required this.y, required this.draw});
}

/// Dynamic 3D Camera Projection calculator mapped to mobile viewport dimensions.
class _CameraProjection {
  final Size size;
  final double eyeX;
  final double eyeY;
  final double eyeZ;
  final double focalLength;
  final double horizonY;
  final double centerX;

  _CameraProjection(this.size)
      : eyeX = 0.0,
        eyeY = -120.0,
        eyeZ = 110.0,
        focalLength = size.height * 0.70,
        horizonY = size.height * 0.15,
        centerX = size.width / 2.0;

  Offset project(Vector3 p) {
    final dy = math.max(20.0, p.y - eyeY);
    final k = focalLength / dy;
    final sx = centerX + (p.x - eyeX) * k * 0.94;
    final sy = horizonY + (eyeZ - p.z) * k * 0.94;
    return Offset(sx, sy);
  }

  double getScale(double y) {
    final dy = math.max(20.0, y - eyeY);
    return focalLength / dy;
  }
}
