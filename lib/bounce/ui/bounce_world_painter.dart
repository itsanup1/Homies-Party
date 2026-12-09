import 'dart:math' as math;
import 'package:flutter/material.dart';

import '../../ui/app_palette.dart';
import '../bounce_vec2.dart';
import '../models/bounce_models.dart';
import '../models/bounce_particle.dart';
import '../models/bounce_theme.dart';
import '../models/level_data.dart';
import 'bounce_ball_painter.dart';

/// Master CustomPainter that renders the side-scrolling platformer world:
/// distinct environmental themes (meadow, heights, cavern, ruins, fortress),
/// dynamic parallax background, terrain platforms with biome trims, spike hazards
/// with glowing warning bases, moving patrols, collectibles, checkpoints, exit portal,
/// particle bursts, and the bouncing ball.
/// Incorporates 120px viewport bounding-box culling.
class BounceWorldPainter extends CustomPainter {
  final BounceLevelData level;
  final BallState ball;
  final BounceVec2 cameraOffset;
  final double elapsedTime;
  final bool isInvulnerable;
  final List<BounceParticle> particles;
  final BounceBallPainter ballPainter;

  BounceWorldPainter({
    required this.level,
    required this.ball,
    required this.cameraOffset,
    required this.elapsedTime,
    this.isInvulnerable = false,
    this.particles = const [],
    this.ballPainter = const BounceBallPainter(),
  });

  @override
  void paint(Canvas canvas, Size size) {
    final theme = BounceLevelTheme.forType(level.themeType);

    // 1. Draw multi-layer Parallax Background themed per level
    _drawParallaxBackground(canvas, size, theme);

    // 2. Visible world bounding box (camera viewport + 120px culling safety margin)
    final visibleRect = Rect.fromLTRB(
      cameraOffset.x - 120.0,
      cameraOffset.y - 120.0,
      cameraOffset.x + size.width + 120.0,
      cameraOffset.y + size.height + 120.0,
    );

    // 3. Apply Camera Transform (world coordinates -> screen coordinates)
    canvas.save();
    canvas.translate(-cameraOffset.x, -cameraOffset.y);

    // 4. Draw Level Elements (with viewport culling & biome styling)
    _drawPlatforms(canvas, visibleRect, theme);
    _drawHazards(canvas, visibleRect, theme);
    _drawCheckpoints(canvas, visibleRect, theme);
    _drawCollectibles(canvas, visibleRect);
    _drawExitPortal(canvas, visibleRect);

    // 5. Draw Dynamic Particle Effects
    _drawParticles(canvas, visibleRect);

    // 6. Draw Ball with rolling rotation and invulnerability effects
    ballPainter.paint(
      canvas,
      ball,
      isInvulnerable: isInvulnerable,
      elapsedTime: elapsedTime,
    );

    canvas.restore();
  }

  void _drawParallaxBackground(Canvas canvas, Size size, BounceLevelTheme theme) {
    // Sky gradient
    final skyPaint = Paint()
      ..shader = LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [theme.skyTop, theme.skyBottom],
      ).createShader(Rect.fromLTWH(0, 0, size.width, size.height));
    canvas.drawRect(Rect.fromLTWH(0, 0, size.width, size.height), skyPaint);

    // Atmospheric sun/moon bloom
    canvas.drawCircle(
      Offset(size.width * 0.78, size.height * 0.20),
      size.width * 0.22,
      Paint()
        ..shader = RadialGradient(
          colors: [
            Colors.white.withValues(alpha: 0.26),
            Colors.transparent,
          ],
        ).createShader(
          Rect.fromCircle(
            center: Offset(size.width * 0.78, size.height * 0.20),
            radius: size.width * 0.22,
          ),
        ),
    );
    // Soft parallax clouds
    final cloudPaint = Paint()..color = Colors.white.withValues(alpha: 0.12);
    final cShift = (cameraOffset.x * 0.08) % (size.width + 160);
    for (var i = 0; i < 3; i++) {
      final cx = ((i * 190.0 - cShift) % (size.width + 160)) - 80;
      final cy = size.height * (0.14 + (i % 2) * 0.09);
      canvas.drawRRect(
        RRect.fromRectAndRadius(Rect.fromCenter(center: Offset(cx, cy), width: 78, height: 22), const Radius.circular(11)),
        cloudPaint,
      );
    }

    // Distant mountain silhouette 1 (moves at 0.15x camera speed)
    final distantPaint = Paint()..color = theme.distantHills.withValues(alpha: 0.85);
    final dX = (cameraOffset.x * 0.15) % size.width;

    final path1 = Path();
    path1.moveTo(0, size.height);
    for (double x = -size.width; x <= size.width * 2; x += 120) {
      final hillX = x - dX;
      final hillY = size.height * 0.65 + math.sin((x + 100) * 0.008) * 45;
      path1.lineTo(hillX, hillY);
    }
    path1.lineTo(size.width * 2, size.height);
    path1.close();
    canvas.drawPath(path1, distantPaint);

    // Mid hill silhouette 2 (moves at 0.35x camera speed)
    final midPaint = Paint()..color = theme.midHills.withValues(alpha: 0.9);
    final mX = (cameraOffset.x * 0.35) % size.width;

    final path2 = Path();
    path2.moveTo(0, size.height);
    for (double x = -size.width; x <= size.width * 2; x += 80) {
      final hillX = x - mX;
      final hillY = size.height * 0.78 + math.sin((x + 50) * 0.015) * 35;
      path2.lineTo(hillX, hillY);
    }
    path2.lineTo(size.width * 2, size.height);
    path2.close();
    canvas.drawPath(path2, midPaint);
  }

  void _drawPlatforms(Canvas canvas, Rect visibleRect, BounceLevelTheme theme) {
    final platformFill = Paint()..color = theme.platformFill;
    final platformBorder = Paint()
      ..color = theme.platformBorder
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.5;
    final topTrim = Paint()..color = theme.platformTrim;

    final springboardBase = Paint()..color = const Color(0xFF4A1525);
    final springboardTop = Paint()..color = AppPalette.candy;
    final oneWayFill = Paint()..color = theme.platformFill.withValues(alpha: 0.85);

    for (final p in level.platforms) {
      // Viewport culling check
      if (p.right < visibleRect.left ||
          p.left > visibleRect.right ||
          p.bottom < visibleRect.top ||
          p.top > visibleRect.bottom) {
        continue;
      }

      if (p.isSpringboard) {
        // Energetic Springboard / Trampoline design
        final rrect = RRect.fromRectAndRadius(
          Rect.fromLTWH(p.left, p.top, p.width, p.height),
          const Radius.circular(6.0),
        );
        canvas.drawRRect(rrect, springboardBase);
        canvas.drawRRect(rrect, platformBorder);

        // Bouncy top bumper pad
        final padRect = RRect.fromRectAndRadius(
          Rect.fromLTWH(p.left + 2, p.top + 2, p.width - 4, math.min(10.0, p.height - 4)),
          const Radius.circular(4.0),
        );
        canvas.drawRRect(padRect, springboardTop);

        // Chevron indicator pointing UP in center
        final midX = p.left + p.width / 2.0;
        final chevY = p.top + 6.0;
        final chevPath = Path()
          ..moveTo(midX - 6.0, chevY + 3.0)
          ..lineTo(midX, chevY - 2.0)
          ..lineTo(midX + 6.0, chevY + 3.0);
        final chevPaint = Paint()
          ..color = AppPalette.cream
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.0
          ..strokeCap = StrokeCap.round;
        canvas.drawPath(chevPath, chevPaint);
      } else if (p.isOneWay) {
        // Semi-translucent pass-through platform
        final rrect = RRect.fromRectAndRadius(
          Rect.fromLTWH(p.left, p.top, p.width, p.height),
          const Radius.circular(4.0),
        );
        canvas.drawRRect(rrect, oneWayFill);
        canvas.drawRRect(rrect, platformBorder);

        // Top surface accent bar
        final topBar = Rect.fromLTWH(p.left + 2, p.top + 1, p.width - 4, 3.5);
        canvas.drawRect(topBar, Paint()..color = theme.platformTrimAccent);
      } else {
        // Standard platform body with rounded corners
        final rrect = RRect.fromRectAndRadius(
          Rect.fromLTWH(p.left, p.top, p.width, p.height),
          const Radius.circular(8.0),
        );
        canvas.drawRRect(rrect, platformFill);
        canvas.drawRRect(rrect, platformBorder);

        // Top surface biome highlight strip (grass, crystals, sandstone gold, thorns)
        if (p.height >= 12.0) {
          final grassRect = RRect.fromRectAndCorners(
            Rect.fromLTWH(p.left + 2, p.top + 2, p.width - 4, 6.0),
            topLeft: const Radius.circular(6.0),
            topRight: const Radius.circular(6.0),
          );
          canvas.drawRRect(grassRect, topTrim);
        }
      }
    }
  }

  void _drawHazards(Canvas canvas, Rect visibleRect, BounceLevelTheme theme) {
    for (final hazard in level.hazards) {
      if (hazard.type == HazardType.spikes) {
        if (hazard.bounds.right < visibleRect.left ||
            hazard.bounds.left > visibleRect.right ||
            hazard.bounds.bottom < visibleRect.top ||
            hazard.bounds.top > visibleRect.bottom) {
          continue; // Cull off-screen spikes
        }
        _drawSpikeRow(canvas, hazard.bounds, theme);
      } else if (hazard.type == HazardType.movingSpike) {
        final center = hazard.getCurrentCenter(elapsedTime);
        final radius = hazard.bounds.width / 2.0;
        if (center.x + radius < visibleRect.left ||
            center.x - radius > visibleRect.right ||
            center.y + radius < visibleRect.top ||
            center.y - radius > visibleRect.bottom) {
          continue; // Cull off-screen moving hazard
        }
        _drawMovingHazardAtCenter(canvas, center, radius, theme);
      }
    }
  }

  void _drawSpikeRow(Canvas canvas, RectPlatform bounds, BounceLevelTheme theme) {
    // Subtle pulsating danger glow under the spike base
    final basePulse = 0.35 + 0.15 * math.sin(elapsedTime * 5.0);
    final glowPaint = Paint()
      ..color = theme.dangerCueColor.withValues(alpha: basePulse)
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 6.0);
    canvas.drawRect(
      Rect.fromLTWH(bounds.left, bounds.bottom - 4.0, bounds.width, 6.0),
      glowPaint,
    );

    final spikePaint = Paint()..color = theme.spikeColor;
    final borderPaint = Paint()
      ..color = theme.spikeBorder
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.0;

    const spikeWidth = 20.0;
    final count = (bounds.width / spikeWidth).floor();

    for (int i = 0; i < count; i++) {
      final leftX = bounds.left + (i * spikeWidth);
      final midX = leftX + (spikeWidth / 2.0);
      final rightX = leftX + spikeWidth;
      final baseY = bounds.bottom;
      final peakY = bounds.top;

      final path = Path()
        ..moveTo(leftX, baseY)
        ..lineTo(midX, peakY)
        ..lineTo(rightX, baseY)
        ..close();

      canvas.drawPath(path, spikePaint);
      canvas.drawPath(path, borderPaint);

      // Warning tip highlight
      final tipGlow = Paint()..color = Colors.white.withValues(alpha: 0.5);
      canvas.drawCircle(Offset(midX, peakY + 3.0), 1.5, tipGlow);
    }
  }

  void _drawMovingHazardAtCenter(
    Canvas canvas,
    BounceVec2 center,
    double radius,
    BounceLevelTheme theme,
  ) {
    // Original Enemy: Spike-Core Sentinel Dynamo (an autonomous rotating kinetic hazard)
    final sentryRadius = radius * 0.88;
    final centerOffset = Offset(center.x, center.y);

    // 1. Outer warning hazard aura
    final warningPulse = 0.25 + 0.15 * math.sin(elapsedTime * 8.0);
    final auraPaint = Paint()
      ..color = theme.dangerCueColor.withValues(alpha: warningPulse)
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 8.0);
    canvas.drawCircle(centerOffset, sentryRadius * 1.4, auraPaint);

    // 2. Rotating razor spines
    final spinePaint = Paint()..color = theme.spikeColor;
    final spineBorder = Paint()
      ..color = theme.platformBorder
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.5;

    final numSpikes = 6;
    for (int i = 0; i < numSpikes; i++) {
      final angle = (i * 2.0 * math.pi / numSpikes) + (elapsedTime * 3.2);
      final tipX = center.x + math.cos(angle) * (sentryRadius + 8.0);
      final tipY = center.y + math.sin(angle) * (sentryRadius + 8.0);

      final leftAngle = angle - 0.28;
      final rightAngle = angle + 0.28;
      final baseLeftX = center.x + math.cos(leftAngle) * (sentryRadius * 0.7);
      final baseLeftY = center.y + math.sin(leftAngle) * (sentryRadius * 0.7);
      final baseRightX = center.x + math.cos(rightAngle) * (sentryRadius * 0.7);
      final baseRightY = center.y + math.sin(rightAngle) * (sentryRadius * 0.7);

      final spinePath = Path()
        ..moveTo(baseLeftX, baseLeftY)
        ..lineTo(tipX, tipY)
        ..lineTo(baseRightX, baseRightY)
        ..close();

      canvas.drawPath(spinePath, spinePaint);
      canvas.drawPath(spinePath, spineBorder);
    }

    // 3. Central sentinel chassis (octagonal / diamond dark alloy housing)
    final chassisPaint = Paint()..color = const Color(0xFF260814);
    final chassisBorder = Paint()
      ..color = theme.platformBorder
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.2;

    canvas.drawCircle(centerOffset, sentryRadius, chassisPaint);
    canvas.drawCircle(centerOffset, sentryRadius, chassisBorder);

    // 4. Inner glowing ocular sensor / power core
    final corePulse = 0.8 + 0.2 * math.sin(elapsedTime * 12.0);
    final corePaint = Paint()
      ..color = theme.hazardAccent.withValues(alpha: corePulse)
      ..style = PaintingStyle.fill;
    canvas.drawCircle(centerOffset, sentryRadius * 0.42, corePaint);

    // Ocular slit / pupil
    final pupilPaint = Paint()..color = Colors.white;
    canvas.drawCircle(centerOffset, sentryRadius * 0.18, pupilPaint);
  }

  void _drawCheckpoints(Canvas canvas, Rect visibleRect, BounceLevelTheme theme) {
    for (final cp in level.checkpoints) {
      if (cp.position.x < visibleRect.left - 50.0 ||
          cp.position.x > visibleRect.right + 50.0 ||
          cp.position.y < visibleRect.top - 50.0 ||
          cp.position.y > visibleRect.bottom + 50.0) {
        continue;
      }

      final polePaint = Paint()..color = const Color(0xFF475569);
      final poleRect = Rect.fromLTWH(cp.position.x - 3.0, cp.position.y - 40.0, 6.0, 40.0);
      canvas.drawRect(poleRect, polePaint);

      final beaconPaint = Paint()
        ..color = cp.isActivated ? AppPalette.mint : const Color(0xFF94A3B8);
      canvas.drawCircle(Offset(cp.position.x, cp.position.y - 42.0), 9.0, beaconPaint);

      if (cp.isActivated) {
        final glowPaint = Paint()
          ..color = AppPalette.mint.withValues(alpha: 0.35 + 0.15 * math.sin(elapsedTime * 6.0))
          ..style = PaintingStyle.stroke
          ..strokeWidth = 3.5;
        canvas.drawCircle(Offset(cp.position.x, cp.position.y - 42.0), 16.0, glowPaint);
      }
    }
  }

  void _drawCollectibles(Canvas canvas, Rect visibleRect) {
    for (final item in level.collectibles) {
      if (item.isCollected) continue;
      if (item.position.x < visibleRect.left - 40.0 ||
          item.position.x > visibleRect.right + 40.0 ||
          item.position.y < visibleRect.top - 40.0 ||
          item.position.y > visibleRect.bottom + 40.0) {
        continue;
      }

      // Gentle floating sine-wave bobbing
      final bobY = item.position.y + math.sin(elapsedTime * 3.5 + item.position.x) * 4.0;
      final center = Offset(item.position.x, bobY);

      // Radiant glow halo
      final glowPaint = Paint()
        ..color = AppPalette.confetti.withValues(alpha: 0.38)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 10.0);
      canvas.drawCircle(center, item.radius * 1.4, glowPaint);

      // Original Crystal Relic Prism (octahedral faceted gem)
      _drawCrystalRelic(canvas, center, item.radius);
    }
  }

  void _drawCrystalRelic(Canvas canvas, Offset center, double radius) {
    final tilt = math.sin(elapsedTime * 2.5 + center.dx * 0.01) * 0.12;
    canvas.save();
    canvas.translate(center.dx, center.dy);
    canvas.rotate(tilt);

    final r = radius * 1.05;
    final w = r * 0.72;

    // Outer border paint
    final borderPaint = Paint()
      ..color = AppPalette.ink
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.0
      ..strokeJoin = StrokeJoin.round;

    final topPt = Offset(0, -r);
    final bottomPt = Offset(0, r);
    final leftPt = Offset(-w, 0);
    final rightPt = Offset(w, 0);
    final midLeftPt = Offset(-w * 0.45, -r * 0.15);
    final midRightPt = Offset(w * 0.45, -r * 0.15);

    // Facet 1: Top-Left (Bright sunlight face)
    final pathTL = Path()
      ..moveTo(topPt.dx, topPt.dy)
      ..lineTo(leftPt.dx, leftPt.dy)
      ..lineTo(midLeftPt.dx, midLeftPt.dy)
      ..close();
    canvas.drawPath(pathTL, Paint()..color = const Color(0xFFFFF6D6));
    canvas.drawPath(pathTL, borderPaint);

    // Facet 2: Top-Right (Golden sparkle face)
    final pathTR = Path()
      ..moveTo(topPt.dx, topPt.dy)
      ..lineTo(midRightPt.dx, midRightPt.dy)
      ..lineTo(rightPt.dx, rightPt.dy)
      ..close();
    canvas.drawPath(pathTR, Paint()..color = const Color(0xFFFFD166));
    canvas.drawPath(pathTR, borderPaint);

    // Facet 3: Center Upper Crest
    final pathCenterUpper = Path()
      ..moveTo(topPt.dx, topPt.dy)
      ..lineTo(midLeftPt.dx, midLeftPt.dy)
      ..lineTo(midRightPt.dx, midRightPt.dy)
      ..close();
    canvas.drawPath(pathCenterUpper, Paint()..color = const Color(0xFFFFE699));
    canvas.drawPath(pathCenterUpper, borderPaint);

    // Facet 4: Bottom-Left (Amber reflective face)
    final pathBL = Path()
      ..moveTo(leftPt.dx, leftPt.dy)
      ..lineTo(bottomPt.dx, bottomPt.dy)
      ..lineTo(midLeftPt.dx, midLeftPt.dy)
      ..close();
    canvas.drawPath(pathBL, Paint()..color = const Color(0xFFFF9F1C));
    canvas.drawPath(pathBL, borderPaint);

    // Facet 5: Bottom-Right (Deep shaded amber-coral face)
    final pathBR = Path()
      ..moveTo(rightPt.dx, rightPt.dy)
      ..lineTo(midRightPt.dx, midRightPt.dy)
      ..lineTo(bottomPt.dx, bottomPt.dy)
      ..close();
    canvas.drawPath(pathBR, Paint()..color = const Color(0xFFF77F00));
    canvas.drawPath(pathBR, borderPaint);

    // Facet 6: Center Core Diamond
    final pathCenterCore = Path()
      ..moveTo(midLeftPt.dx, midLeftPt.dy)
      ..lineTo(0, r * 0.40)
      ..lineTo(midRightPt.dx, midRightPt.dy)
      ..close();
    canvas.drawPath(pathCenterCore, Paint()..color = const Color(0xFFFFBA08));
    canvas.drawPath(pathCenterCore, borderPaint);

    // Specular gleam glint at upper left apex
    final glintPulse = 0.5 + 0.5 * math.sin(elapsedTime * 6.0);
    canvas.drawCircle(
      topPt + Offset(-w * 0.2, r * 0.3),
      1.8 * glintPulse,
      Paint()..color = Colors.white,
    );

    canvas.restore();
  }

  void _drawExitPortal(Canvas canvas, Rect visibleRect) {
    final center = Offset(level.exitPortal.position.x, level.exitPortal.position.y);
    if (center.dx < visibleRect.left - 70.0 ||
        center.dx > visibleRect.right + 70.0 ||
        center.dy < visibleRect.top - 70.0 ||
        center.dy > visibleRect.bottom + 70.0) {
      return;
    }

    final pulse = 1.0 + 0.08 * math.sin(elapsedTime * 4.5);

    // 1. Radiant mystic atmosphere behind gateway
    final auraPaint = Paint()
      ..color = AppPalette.mint.withValues(alpha: 0.28)
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 16.0);
    canvas.drawCircle(center, 38.0 * pulse, auraPaint);

    // 2. Gateway Aperture / Energy Veil (Vertical dimensional portal)
    final portalRect = Rect.fromCenter(
      center: center + const Offset(0, -2.0),
      width: 26.0 * pulse,
      height: 48.0,
    );
    final portalPaint = Paint()
      ..shader = LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [
          const Color(0xFF64FFDA).withValues(alpha: 0.85),
          AppPalette.mint.withValues(alpha: 0.70),
          AppPalette.confetti.withValues(alpha: 0.50),
        ],
      ).createShader(portalRect);

    canvas.drawRRect(
      RRect.fromRectAndRadius(portalRect, const Radius.circular(13.0)),
      portalPaint,
    );

    // Internal vertical energy spire
    final spirePaint = Paint()
      ..color = Colors.white.withValues(alpha: 0.65 + 0.25 * math.sin(elapsedTime * 8.0))
      ..strokeWidth = 2.5
      ..style = PaintingStyle.stroke;
    canvas.drawLine(
      Offset(center.dx, center.dy - 22.0),
      Offset(center.dx, center.dy + 18.0),
      spirePaint,
    );

    // 3. Architectural Stone / Alloy Pylons & Lintel
    final pylonFill = Paint()..color = const Color(0xFF281F4D);
    final pylonBorder = Paint()
      ..color = AppPalette.ink
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.2;
    final runePaint = Paint()
      ..color = AppPalette.confetti
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.5;

    // Stone Base Plinth
    final plinthRect = RRect.fromRectAndRadius(
      Rect.fromCenter(center: center + const Offset(0, 24.0), width: 56.0, height: 10.0),
      const Radius.circular(3.0),
    );
    canvas.drawRRect(plinthRect, pylonFill);
    canvas.drawRRect(plinthRect, pylonBorder);

    // Left Column Pillar
    final leftPillar = RRect.fromRectAndRadius(
      Rect.fromLTWH(center.dx - 24.0, center.dy - 26.0, 9.0, 48.0),
      const Radius.circular(2.5),
    );
    canvas.drawRRect(leftPillar, pylonFill);
    canvas.drawRRect(leftPillar, pylonBorder);
    // Left pillar rune notch
    canvas.drawLine(
      Offset(center.dx - 20.0, center.dy - 12.0),
      Offset(center.dx - 20.0, center.dy + 6.0),
      runePaint,
    );

    // Right Column Pillar
    final rightPillar = RRect.fromRectAndRadius(
      Rect.fromLTWH(center.dx + 15.0, center.dy - 26.0, 9.0, 48.0),
      const Radius.circular(2.5),
    );
    canvas.drawRRect(rightPillar, pylonFill);
    canvas.drawRRect(rightPillar, pylonBorder);
    // Right pillar rune notch
    canvas.drawLine(
      Offset(center.dx + 19.0, center.dy - 12.0),
      Offset(center.dx + 19.0, center.dy + 6.0),
      runePaint,
    );

    // Arch Lintel / Keystone Cap
    final lintelRect = RRect.fromRectAndRadius(
      Rect.fromCenter(center: center + const Offset(0, -28.0), width: 52.0, height: 9.0),
      const Radius.circular(3.0),
    );
    canvas.drawRRect(lintelRect, pylonFill);
    canvas.drawRRect(lintelRect, pylonBorder);

    // Keystone Jewel / Crest
    final keystoneRect = Rect.fromCenter(center: center + const Offset(0, -28.0), width: 8.0, height: 8.0);
    canvas.drawOval(keystoneRect, Paint()..color = AppPalette.confetti);
    canvas.drawOval(keystoneRect, pylonBorder..strokeWidth = 1.2);
  }

  void _drawParticles(Canvas canvas, Rect visibleRect) {
    for (final p in particles) {
      if (!p.isAlive) continue;
      if (p.position.x < visibleRect.left - 20.0 ||
          p.position.x > visibleRect.right + 20.0 ||
          p.position.y < visibleRect.top - 20.0 ||
          p.position.y > visibleRect.bottom + 20.0) {
        continue;
      }

      final pPaint = Paint()
        ..color = p.color.withValues(alpha: p.alpha)
        ..style = PaintingStyle.fill;
      canvas.drawCircle(
        Offset(p.position.x, p.position.y),
        p.currentRadius,
        pPaint,
      );
    }
  }

  @override
  bool shouldRepaint(covariant BounceWorldPainter oldDelegate) => true;
}
