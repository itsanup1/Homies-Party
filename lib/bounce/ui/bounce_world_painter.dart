import 'dart:math' as math;
import 'package:flutter/material.dart';

import '../../ui/app_palette.dart';
import '../bounce_vec2.dart';
import '../models/bounce_models.dart';
import '../models/bounce_particle.dart';
import '../models/bounce_theme.dart';
import '../models/level_data.dart';
import 'bounce_ball_painter.dart';
import 'bounce_temple_art.dart';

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
  final bool isDamaged;
  final bool isCelebrating;
  final bool isCollecting;

  BounceWorldPainter({
    required this.level,
    required this.ball,
    required this.cameraOffset,
    required this.elapsedTime,
    this.isInvulnerable = false,
    this.particles = const [],
    this.ballPainter = const BounceBallPainter(),
    this.isDamaged = false,
    this.isCelebrating = false,
    this.isCollecting = false,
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
    _drawWorldProps(canvas, visibleRect, theme);
    _drawPlatforms(canvas, visibleRect, theme);
    _drawMovingAndDynamicPlatforms(canvas, visibleRect, theme);
    _drawSeesawsAndSwings(canvas, visibleRect, theme);
    _drawSpinnersAndCrates(canvas, visibleRect);
    _drawCrushersAndFallingBlocks(canvas, visibleRect, theme);
    _drawHazards(canvas, visibleRect, theme);
    _drawEnemies(canvas, visibleRect);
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
      isDamaged: isDamaged,
      isCelebrating: isCelebrating,
      isCollecting: isCollecting,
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
    // Soft fluffy layered cartoon clouds (matching References 1 & 2)
    final cloudPaint = Paint()..color = Colors.white.withValues(alpha: 0.78);
    final cShift = (cameraOffset.x * 0.08) % (size.width + 240);
    for (var i = 0; i < 4; i++) {
      final cx = ((i * 210.0 - cShift) % (size.width + 240)) - 100;
      final cy = size.height * (0.20 + (i % 2) * 0.14);
      canvas.drawCircle(Offset(cx, cy), 34, cloudPaint);
      canvas.drawCircle(Offset(cx - 28, cy + 10), 24, cloudPaint);
      canvas.drawCircle(Offset(cx + 28, cy + 10), 26, cloudPaint);
      canvas.drawCircle(Offset(cx + 52, cy + 16), 18, cloudPaint);
    }

    // Distant soft cloud-bank horizon (from Reference 1 & 2)
    final distantPaint = Paint()..color = theme.distantHills.withValues(alpha: 0.72);
    final dX = (cameraOffset.x * 0.12) % size.width;
    for (double x = -size.width; x <= size.width * 2; x += 110) {
      final hx = x - dX;
      final hy = size.height * 0.66 + math.sin((x + 60) * 0.01) * 28;
      canvas.drawCircle(Offset(hx, hy), 52, distantPaint);
    }
  }

  void _drawPlatforms(Canvas canvas, Rect visibleRect, BounceLevelTheme theme) {
    final platformBorder = Paint()
      ..color = theme.platformBorder
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.5;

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
        // Detailed carved sandstone-brick temple platform (from References 1 & 2)
        BounceTempleArt.drawTemplePlatform(
          canvas,
          Rect.fromLTWH(p.left, p.top, p.width, p.height),
        );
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

      // Gold Coin or 5-point Star matching the 5 reference images
      if (item.type == CollectibleType.coin) {
        _drawGoldCoin(canvas, center, item.radius);
      } else {
        _drawGoldStar(canvas, center, item.radius);
      }
    }
  }

  void _drawGoldCoin(Canvas canvas, Offset center, double radius) {
    final outline = Paint()
      ..color = const Color(0xFF7A4B00)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.0;
    canvas.drawCircle(center, radius, Paint()..color = const Color(0xFFFFD426));
    canvas.drawCircle(center, radius * 0.74, Paint()..color = const Color(0xFFFFB703));
    canvas.drawCircle(center, radius, outline);
    // Cute smiley face inside coin (Reference 1)
    canvas.drawCircle(center + Offset(-radius * 0.25, -radius * 0.15), 1.6, Paint()..color = const Color(0xFF7A4B00));
    canvas.drawCircle(center + Offset(radius * 0.25, -radius * 0.15), 1.6, Paint()..color = const Color(0xFF7A4B00));
    final sm = Path()
      ..moveTo(center.dx - radius * 0.28, center.dy + radius * 0.12)
      ..quadraticBezierTo(center.dx, center.dy + radius * 0.42, center.dx + radius * 0.28, center.dy + radius * 0.12);
    canvas.drawPath(sm, outline..strokeWidth = 1.6);
  }

  void _drawGoldStar(Canvas canvas, Offset center, double radius) {
    final tilt = math.sin(elapsedTime * 2.5 + center.dx * 0.01) * 0.12;
    canvas.save();
    canvas.translate(center.dx, center.dy);
    canvas.rotate(tilt);

    final path = Path();
    const spikes = 5;
    final outerR = radius * 1.15;
    final innerR = radius * 0.52;
    for (int i = 0; i < spikes * 2; i++) {
      final r = i.isEven ? outerR : innerR;
      final a = -math.pi / 2 + (i * math.pi / spikes);
      final pt = Offset(math.cos(a) * r, math.sin(a) * r);
      if (i == 0) {
        path.moveTo(pt.dx, pt.dy);
      } else {
        path.lineTo(pt.dx, pt.dy);
      }
    }
    path.close();

    canvas.drawPath(
      path,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xFFFFF176), Color(0xFFFFB300)],
        ).createShader(path.getBounds()),
    );
    canvas.drawPath(
      path,
      Paint()
        ..color = const Color(0xFF8C5300)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.8,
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

  void _drawWorldProps(Canvas canvas, Rect visibleRect, BounceLevelTheme theme) {
    // Draw Ancient Stone Temple Arches with Tiki Statues + Broken Masonry on wide platforms
    int archIdx = 0;
    for (final p in level.platforms) {
      if (p.isOneWay || p.isSpringboard || p.height < 60) continue;
      if (p.right < visibleRect.left - 180 || p.left > visibleRect.right + 180) continue;

      if (p.width >= 260) {
        if (archIdx.isEven) {
          BounceTempleArt.drawStoneArchWithTikis(
            canvas,
            centerX: p.left + math.min(200.0, p.width * 0.45),
            groundY: p.top,
            archWidth: 195.0,
            archHeight: 235.0,
          );
          if (p.width >= 420) {
            BounceTempleArt.drawStoneArchWithTikis(
              canvas,
              centerX: p.left + 390.0,
              groundY: p.top,
              archWidth: 195.0,
              archHeight: 235.0,
            );
          }
        } else {
          BounceTempleArt.drawBrokenMasonryCluster(
            canvas,
            Offset(p.left + 24.0, p.top),
            1.15,
          );
        }
        archIdx++;
      }
    }

    // Waterfalls where specified
    if (level.hasWaterfalls) {
      for (final p in level.platforms) {
        if (p.right < visibleRect.left || p.left > visibleRect.right) continue;
        if (p.width >= 180) {
          final wx = p.right - 26;
          final wfRect = Rect.fromLTWH(wx, p.top + 8, 20, level.height - p.top);
          canvas.drawRect(
            wfRect,
            Paint()
              ..shader = LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [
                  const Color(0xFF64E1FF).withValues(alpha: 0.75),
                  const Color(0xFF2EB2FF).withValues(alpha: 0.45),
                ],
              ).createShader(wfRect),
          );
        }
      }
    }
  }

  void _drawMovingAndDynamicPlatforms(Canvas canvas, Rect visibleRect, BounceLevelTheme theme) {
    final border = Paint()
      ..color = theme.platformBorder
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.4;

    for (final mp in level.movingPlatforms) {
      final r = mp.rectAt(elapsedTime);
      if (r.right < visibleRect.left || r.left > visibleRect.right) continue;
      final rr = RRect.fromRectAndRadius(Rect.fromLTWH(r.left, r.top, r.width, r.height), const Radius.circular(6));
      canvas.drawRRect(rr, Paint()..color = const Color(0xFF8C5328));
      canvas.drawRRect(
        RRect.fromRectAndRadius(Rect.fromLTWH(r.left, r.top, r.width, 7), const Radius.circular(4)),
        Paint()..color = theme.platformTrim,
      );
      canvas.drawRRect(rr, border);
    }

    for (final cp in level.collapsingPlatforms) {
      final r = cp.rect;
      if (r.right < visibleRect.left || r.left > visibleRect.right) continue;
      final shake = (cp.triggered && cp.timer < 0.45) ? math.sin(elapsedTime * 45.0) * 3.0 : 0.0;
      final rr = RRect.fromRectAndRadius(Rect.fromLTWH(r.left + shake, r.top, r.width, r.height), const Radius.circular(4));
      canvas.drawRRect(rr, Paint()..color = const Color(0xFF9E8C76));
      canvas.drawRRect(rr, border);
      if (cp.triggered) {
        canvas.drawLine(
          Offset(r.left + r.width * 0.3 + shake, r.top),
          Offset(r.left + r.width * 0.55 + shake, r.bottom),
          border,
        );
      }
    }

    for (final fb in level.fallingBlocks) {
      final r = fb.rect;
      if (r.right < visibleRect.left || r.left > visibleRect.right) continue;
      final rr = RRect.fromRectAndRadius(Rect.fromLTWH(r.left, r.top, r.width, r.height), const Radius.circular(4));
      canvas.drawRRect(rr, Paint()..color = const Color(0xFF8C7A66));
      canvas.drawRRect(rr, border);
    }
  }

  void _drawSeesawsAndSwings(Canvas canvas, Rect visibleRect, BounceLevelTheme theme) {
    final outline = Paint()
      ..color = const Color(0xFF281810)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.2;

    for (final sw in level.seesaws) {
      if (sw.pivot.x + sw.halfLength < visibleRect.left || sw.pivot.x - sw.halfLength > visibleRect.right) continue;
      // Triangular fulcrum
      final tri = Path()
        ..moveTo(sw.pivot.x - 16, sw.pivot.y + 24)
        ..lineTo(sw.pivot.x, sw.pivot.y)
        ..lineTo(sw.pivot.x + 16, sw.pivot.y + 24)
        ..close();
      canvas.drawPath(tri, Paint()..color = const Color(0xFF6B4226));
      canvas.drawPath(tri, outline);

      // Tilting wooden plank
      canvas.save();
      canvas.translate(sw.pivot.x, sw.pivot.y);
      canvas.rotate(sw.angle);
      final plank = RRect.fromRectAndRadius(
        Rect.fromCenter(center: Offset.zero, width: sw.halfLength * 2, height: sw.thickness),
        const Radius.circular(5),
      );
      canvas.drawRRect(plank, Paint()..color = const Color(0xFFC47A3C));
      canvas.drawRRect(plank, outline);
      canvas.drawCircle(Offset.zero, 4.5, Paint()..color = const Color(0xFF474E5E));
      canvas.restore();
    }

    for (final sp in level.swingingPlatforms) {
      final c = sp.centerAt(elapsedTime);
      if (c.x + sp.width < visibleRect.left || c.x - sp.width > visibleRect.right) continue;
      final ropePaint = Paint()..color = const Color(0xFF7D5428)..strokeWidth = 3.0;
      canvas.drawLine(Offset(sp.anchor.x, sp.anchor.y), Offset(c.x - sp.width * 0.38, c.y), ropePaint);
      canvas.drawLine(Offset(sp.anchor.x, sp.anchor.y), Offset(c.x + sp.width * 0.38, c.y), ropePaint);
      canvas.drawCircle(Offset(sp.anchor.x, sp.anchor.y), 6.0, Paint()..color = const Color(0xFF5A6270));
      final plank = RRect.fromRectAndRadius(
        Rect.fromCenter(center: Offset(c.x, c.y), width: sp.width, height: sp.height),
        const Radius.circular(5),
      );
      canvas.drawRRect(plank, Paint()..color = const Color(0xFFC97B3A));
      canvas.drawRRect(plank, outline);
    }
  }

  void _drawSpinnersAndCrates(Canvas canvas, Rect visibleRect) {
    for (final sp in level.spinners) {
      if (sp.center.x + sp.armLength < visibleRect.left || sp.center.x - sp.armLength > visibleRect.right) continue;
      // Tension rope behind the rotating wooden cross (from Reference 2)
      canvas.drawLine(
        Offset(sp.center.x - sp.armLength * 2.2, sp.center.y + 32),
        Offset(sp.center.x + sp.armLength * 2.2, sp.center.y - 32),
        Paint()..color = const Color(0xFF7D5428)..strokeWidth = 4.5,
      );
      BounceTempleArt.drawRotatingCross(
        canvas,
        Offset(sp.center.x, sp.center.y),
        sp.armLength,
        sp.armThickness,
        sp.angleAt(elapsedTime),
      );
    }

    for (final cr in level.crates) {
      final r = cr.rect;
      if (r.right < visibleRect.left || r.left > visibleRect.right) continue;
      BounceTempleArt.drawWoodenCrate(canvas, Rect.fromLTWH(r.left, r.top, r.width, r.height));
    }
  }

  void _drawCrushersAndFallingBlocks(Canvas canvas, Rect visibleRect, BounceLevelTheme theme) {
    final outline = Paint()
      ..color = const Color(0xFF281810)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.2;

    for (final cr in level.crushers) {
      if (cr.x + cr.width < visibleRect.left || cr.x > visibleRect.right) continue;
      final ty = cr.headTopAt(elapsedTime);
      // Twin metallic piston rods
      final rodPaint = Paint()..color = const Color(0xFFD0D7E0);
      for (final rx in [cr.x + cr.width * 0.28, cr.x + cr.width * 0.62]) {
        final rod = Rect.fromLTWH(rx, 0, 10, ty + 4);
        canvas.drawRect(rod, rodPaint);
        canvas.drawRect(rod, outline);
      }
      // Wood & steel crusher head
      final head = RRect.fromRectAndRadius(
        Rect.fromLTWH(cr.x, ty, cr.width, cr.headHeight),
        const Radius.circular(4),
      );
      canvas.drawRRect(head, Paint()..color = const Color(0xFF8C4E24));
      canvas.drawRRect(head, outline);
      // Steel spikes underneath
      const count = 6;
      final sw = (cr.width - 8) / count;
      for (int i = 0; i < count; i++) {
        final sx = cr.x + 4 + i * sw;
        final sp = Path()
          ..moveTo(sx, ty + cr.headHeight)
          ..lineTo(sx + sw * 0.5, ty + cr.headHeight + 13)
          ..lineTo(sx + sw, ty + cr.headHeight)
          ..close();
        canvas.drawPath(sp, Paint()..color = const Color(0xFFDCE2E8));
        canvas.drawPath(sp, outline);
      }
    }
  }

  void _drawEnemies(Canvas canvas, Rect visibleRect) {
    final outline = Paint()
      ..color = const Color(0xFF281810)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.0;

    for (final en in level.enemies) {
      final c = en.centerAt(elapsedTime);
      if (c.x + en.size < visibleRect.left || c.x - en.size > visibleRect.right) continue;
      if (en.kind == BounceEnemyKind.angryCrate) {
        final rect = Rect.fromCenter(center: Offset(c.x, c.y), width: en.size, height: en.size);
        canvas.drawRect(rect, Paint()..color = const Color(0xFFD17A36));
        canvas.drawRect(rect, outline);
        // Angry glowing red eyes + jagged mouth
        canvas.drawCircle(Offset(c.x - 7, c.y - 4), 4.0, Paint()..color = const Color(0xFFFF2E2E));
        canvas.drawCircle(Offset(c.x + 7, c.y - 4), 4.0, Paint()..color = const Color(0xFFFF2E2E));
        canvas.drawRect(Rect.fromCenter(center: Offset(c.x, c.y + 8), width: 18, height: 6), Paint()..color = const Color(0xFF281810));
      } else if (en.kind == BounceEnemyKind.bee) {
        // Cartoon flying bee
        canvas.drawOval(Rect.fromCenter(center: Offset(c.x - 4, c.y - 12), width: 12, height: 10), Paint()..color = Colors.white.withValues(alpha: 0.85));
        canvas.drawOval(Rect.fromCenter(center: Offset(c.x + 4, c.y - 12), width: 12, height: 10), Paint()..color = Colors.white.withValues(alpha: 0.85));
        canvas.drawOval(Rect.fromCenter(center: Offset(c.x, c.y), width: en.size, height: en.size * 0.72), Paint()..color = const Color(0xFFFFD52E));
        canvas.drawOval(Rect.fromCenter(center: Offset(c.x, c.y), width: en.size, height: en.size * 0.72), outline);
        canvas.drawLine(Offset(c.x - 3, c.y - 9), Offset(c.x - 3, c.y + 9), outline);
        canvas.drawLine(Offset(c.x + 4, c.y - 9), Offset(c.x + 4, c.y + 9), outline);
      } else {
        // Feathered Ancient Tiki mask enemy (from Reference 1)
        BounceTempleArt.drawTikiEnemy(canvas, Offset(c.x, c.y), en.size);
      }
    }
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
