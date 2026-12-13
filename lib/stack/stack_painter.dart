import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'stack_logic.dart';

/// 2D flat cartoon/vector-art painter for Stack / Crane Tower Rush,
/// reproducing the attached reference screenshots:
/// - Cyan/light-blue sky with subtle sunburst rays & clouds
/// - Blue city skyline silhouettes + side shops/buildings + construction barriers
/// - Grey road with white dashed lane markings & green ground strip
/// - Orange/yellow apartment tower with 6-pane windows, red ledges & double doors
/// - Yellow/black striped crane pulley block + metallic claw holding active floor
/// - Progressive chain-reaction building collapse with tilted/rotating sections
class StackCartoonPainter extends CustomPainter {
  final StackGame game;

  const StackCartoonPainter({required this.game});

  static const Color _outline = Color(0xFF2B1B12);

  static const List<Color> _floorColors = [
    Color(0xFFD93B18), // Ground floor deep orange-red
    Color(0xFFE84C1E), // Warm red-orange
    Color(0xFFF26419), // Bright orange
    Color(0xFFF6821F), // Golden orange
    Color(0xFFFA9F1B), // Warm yellow-orange
  ];

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;

    final roadH = (h * 0.085).clamp(44.0, 68.0);
    final grassH = (h * 0.032).clamp(16.0, 26.0);
    final groundY = h - grassH - roadH * 0.55;

    final towerSpaceW = w * 0.72;
    final towerLeftX = (w - towerSpaceW) * 0.5;
    final floorH = (h * 0.095).clamp(48.0, 66.0);
    final maxVisibleFloors = ((groundY - h * 0.30) / floorH).floor().clamp(3, 8);
    final cameraOffsetFloors = math.max(0, game.tower.length - maxVisibleFloors).toDouble();

    // 1. Cyan/light-blue sky + subtle sunburst rays + flat clouds
    _drawSkyAndSunburst(canvas, w, h);

    // 2. Blue city skyline silhouettes (parallax with tower height)
    _drawCitySkyline(canvas, w, groundY, cameraOffsetFloors);

    // 3. Side buildings, green shops, construction barriers & pipes
    _drawSideEnvironment(canvas, w, groundY, cameraOffsetFloors);

    // 4. Grey road with white dashed markings & green ground strip
    _drawRoadAndGrass(canvas, w, h, roadH, grassH);

    // 5. Central Apartment Tower (or progressive collapse!)
    if (!game.isOver || game.collapsedSections.isEmpty) {
      for (int i = 0; i < game.tower.length; i++) {
        final b = game.tower[i];
        final visLevel = i - cameraOffsetFloors;
        if (visLevel < -1.5) continue;

        final wobbleShift = i == 0 ? 0.0 : game.currentWobble * towerSpaceW * (i / math.max(1, game.tower.length));
        final rect = Rect.fromLTWH(
          towerLeftX + b.left * towerSpaceW + wobbleShift,
          groundY - (visLevel + 1) * floorH,
          b.width * towerSpaceW,
          floorH,
        );

        _drawApartmentSection(
          canvas: canvas,
          rect: rect,
          colorIndex: b.colorIndex,
          isGroundFloor: i == 0,
        );
      }
    } else {
      // Ground floor remains anchored
      final base = game.tower.first;
      final baseVis = -cameraOffsetFloors;
      if (baseVis >= -1.5) {
        final baseRect = Rect.fromLTWH(
          towerLeftX + base.left * towerSpaceW,
          groundY - (baseVis + 1) * floorH,
          base.width * towerSpaceW,
          floorH,
        );
        _drawApartmentSection(
          canvas: canvas,
          rect: baseRect,
          colorIndex: base.colorIndex,
          isGroundFloor: true,
        );
      }

      // Collapsed upper apartment sections tilting, rotating & piling up
      for (final cs in game.collapsedSections) {
        final visLevel = cs.level - cameraOffsetFloors - cs.dy;
        final rect = Rect.fromLTWH(
          towerLeftX + cs.left * towerSpaceW,
          groundY - (visLevel + 1) * floorH,
          cs.width * towerSpaceW,
          floorH,
        );

        // Motion-trail wind streaks while falling (from Image 2)
        if (!cs.settled && cs.delay <= 0) {
          _drawMotionStreaks(canvas, rect, cs.vx >= 0 ? -1.0 : 1.0);
        }

        canvas.save();
        canvas.translate(rect.center.dx, rect.center.dy);
        canvas.rotate(cs.angle);
        _drawApartmentSection(
          canvas: canvas,
          rect: Rect.fromCenter(center: Offset.zero, width: rect.width, height: rect.height),
          colorIndex: cs.colorIndex,
          isGroundFloor: false,
        );
        canvas.restore();
      }
    }

    // 6. Falling overhanging slices / missed section
    for (final f in game.falling) {
      final visLevel = f.level - cameraOffsetFloors - f.dy;
      final rect = Rect.fromLTWH(
        towerLeftX + f.left * towerSpaceW,
        groundY - (visLevel + 1) * floorH,
        f.width * towerSpaceW,
        floorH,
      );
      _drawMotionStreaks(canvas, rect, f.vx >= 0 ? -1.0 : 1.0);
      canvas.save();
      canvas.translate(rect.center.dx, rect.center.dy);
      canvas.rotate(f.angle);
      _drawApartmentSection(
        canvas: canvas,
        rect: Rect.fromCenter(center: Offset.zero, width: rect.width, height: rect.height),
        colorIndex: f.colorIndex,
        isGroundFloor: false,
      );
      canvas.restore();
    }

    // 7. Landing dust & gold star particles
    for (final p in game.particles) {
      final visLevel = p.y - cameraOffsetFloors;
      final px = towerLeftX + p.x * towerSpaceW;
      final py = groundY - visLevel * floorH;
      canvas.drawCircle(
        Offset(px, py),
        p.size,
        Paint()
          ..color = (p.isGold ? const Color(0xFFFFD54F) : Colors.white)
              .withValues(alpha: p.life.clamp(0.0, 1.0)),
      );
    }

    // 8. Suspended Construction Crane + Active Apartment Section
    if (!game.isOver) {
      final trolleyX = towerLeftX + game.craneTrolleyX * towerSpaceW;
      final activeW = game.activeWidth * towerSpaceW;
      final activeLeftX = towerLeftX + game.activeLeft * towerSpaceW;
      final craneTopY = h * 0.195;
      final sectionTopY = h * 0.305;

      _drawConstructionCrane(
        canvas: canvas,
        w: w,
        trolleyX: trolleyX,
        craneTopY: craneTopY,
        sectionTopY: sectionTopY,
        sectionWidth: activeW,
      );

      final activeRect = Rect.fromLTWH(activeLeftX, sectionTopY, activeW, floorH);
      _drawApartmentSection(
        canvas: canvas,
        rect: activeRect,
        colorIndex: game.tower.length,
        isGroundFloor: false,
      );
    }
  }

  void _drawSkyAndSunburst(Canvas canvas, double w, double h) {
    final skyRect = Rect.fromLTWH(0, 0, w, h);
    canvas.drawRect(
      skyRect,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xFF59C8F5), Color(0xFF9BE4FA), Color(0xFFD2F5FF)],
        ).createShader(skyRect),
    );

    // Subtle sunburst rays (from Image 2)
    final rayCenter = Offset(w * 0.5, h * 0.42);
    final rayPaint = Paint()..color = Colors.white.withValues(alpha: 0.11);
    const rayCount = 14;
    for (int i = 0; i < rayCount; i++) {
      final a1 = (i / rayCount) * math.pi * 2;
      final a2 = a1 + (math.pi / rayCount) * 0.7;
      final r = math.max(w, h) * 1.1;
      final path = Path()
        ..moveTo(rayCenter.dx, rayCenter.dy)
        ..lineTo(rayCenter.dx + math.cos(a1) * r, rayCenter.dy + math.sin(a1) * r)
        ..lineTo(rayCenter.dx + math.cos(a2) * r, rayCenter.dy + math.sin(a2) * r)
        ..close();
      canvas.drawPath(path, rayPaint);
    }

    // Flat cartoon clouds
    final cloudPaint = Paint()..color = Colors.white.withValues(alpha: 0.85);
    _drawCloud(canvas, Offset(w * 0.18, h * 0.18), 32, cloudPaint);
    _drawCloud(canvas, Offset(w * 0.80, h * 0.24), 26, cloudPaint);
  }

  void _drawCloud(Canvas canvas, Offset c, double r, Paint paint) {
    canvas.drawCircle(c, r * 0.55, paint);
    canvas.drawCircle(c + Offset(-r * 0.45, r * 0.12), r * 0.42, paint);
    canvas.drawCircle(c + Offset(r * 0.48, r * 0.12), r * 0.44, paint);
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromCenter(center: c + Offset(0, r * 0.22), width: r * 1.4, height: r * 0.55),
        Radius.circular(r * 0.28),
      ),
      paint,
    );
  }

  void _drawCitySkyline(Canvas canvas, double w, double groundY, double camOffset) {
    final shiftY = (camOffset * 10.0).clamp(0.0, 90.0);
    final baseY = groundY + shiftY * 0.35;
    final silPaint = Paint()..color = const Color(0xFF53A3C9);
    final winPaint = Paint()..color = const Color(0xFF81C7E6);

    final buildings = [
      (0.02, 0.13, 130.0),
      (0.14, 0.12, 175.0),
      (0.28, 0.10, 110.0),
      (0.60, 0.11, 145.0),
      (0.73, 0.13, 190.0),
      (0.87, 0.12, 125.0),
    ];

    for (final (xf, wf, bh) in buildings) {
      final rect = Rect.fromLTWH(w * xf, baseY - bh, w * wf, bh + 40);
      canvas.drawRect(rect, silPaint);
      // Simple grid windows
      for (double wy = rect.top + 12; wy < baseY - 22; wy += 16) {
        for (double wx = rect.left + 6; wx < rect.right - 8; wx += 11) {
          canvas.drawRect(Rect.fromLTWH(wx, wy, 6, 9), winPaint);
        }
      }
    }
  }

  void _drawSideEnvironment(Canvas canvas, double w, double groundY, double camOffset) {
    if (camOffset > 3.5) return; // Scenery scrolls down out of view as tower grows sky-high
    final yOff = camOffset * 28.0;
    final y = groundY + yOff;

    // Left green shop & tree
    final shopL = Rect.fromLTWH(w * 0.02, y - 62, w * 0.18, 62);
    canvas.drawRect(shopL, Paint()..color = const Color(0xFF39A96B));
    canvas.drawRect(shopL, Paint()..color = _outline..style = PaintingStyle.stroke..strokeWidth = 2);
    // Striped shop awning
    canvas.drawRect(
      Rect.fromLTWH(shopL.left - 3, shopL.top + 16, shopL.width + 6, 10),
      Paint()..color = const Color(0xFFFFCA28),
    );

    // Right yellow-orange shop + stacked grey concrete pipes (from Image 1)
    final shopR = Rect.fromLTWH(w * 0.80, y - 68, w * 0.18, 68);
    canvas.drawRect(shopR, Paint()..color = const Color(0xFF47B875));
    canvas.drawRect(shopR, Paint()..color = _outline..style = PaintingStyle.stroke..strokeWidth = 2);
    canvas.drawRect(
      Rect.fromLTWH(shopR.left - 3, shopR.top + 18, shopR.width + 6, 10),
      Paint()..color = const Color(0xFFE53935),
    );

    // Yellow/black construction barriers on left and right edges
    for (final bx in [w * 0.03, w * 0.83]) {
      final bar = Rect.fromLTWH(bx, y - 16, w * 0.14, 9);
      canvas.drawRect(bar, Paint()..color = const Color(0xFFFFC107));
      canvas.drawRect(bar, Paint()..color = _outline..style = PaintingStyle.stroke..strokeWidth = 1.6);
    }
  }

  void _drawRoadAndGrass(Canvas canvas, double w, double h, double roadH, double grassH) {
    final grassTop = h - grassH;
    final roadTop = grassTop - roadH;

    // Grey asphalt road
    canvas.drawRect(
      Rect.fromLTWH(0, roadTop, w, roadH),
      Paint()..color = const Color(0xFF5D6470),
    );
    // Road curb border
    canvas.drawLine(
      Offset(0, roadTop),
      Offset(w, roadTop),
      Paint()..color = _outline..strokeWidth = 2.5,
    );
    // White dashed lane markings
    final dashPaint = Paint()..color = Colors.white.withValues(alpha: 0.92);
    final dashY = roadTop + roadH * 0.48;
    for (double x = 10; x < w; x += 38) {
      canvas.drawRRect(
        RRect.fromRectAndRadius(Rect.fromLTWH(x, dashY - 2.5, 22, 5), const Radius.circular(2)),
        dashPaint,
      );
    }

    // Green ground strip below the road
    canvas.drawRect(
      Rect.fromLTWH(0, grassTop, w, grassH),
      Paint()..color = const Color(0xFF3FB950),
    );
    canvas.drawLine(
      Offset(0, grassTop),
      Offset(w, grassTop),
      Paint()..color = const Color(0xFF227A30)..strokeWidth = 2.5,
    );
  }

  void _drawApartmentSection({
    required Canvas canvas,
    required Rect rect,
    required int colorIndex,
    required bool isGroundFloor,
  }) {
    final wallColor = _floorColors[colorIndex % _floorColors.length];
    final wallRRect = RRect.fromRectAndRadius(rect, const Radius.circular(2));

    // Main brick wall
    canvas.drawRRect(wallRRect, Paint()..color = wallColor);

    // Subtle flat brick accents
    final brickPaint = Paint()..color = Colors.black.withValues(alpha: 0.08);
    canvas.drawRect(Rect.fromLTWH(rect.left + 8, rect.top + 10, 14, 5), brickPaint);
    canvas.drawRect(Rect.fromLTWH(rect.right - 22, rect.bottom - 14, 14, 5), brickPaint);

    // Crisp white floor/roof trim border (top & bottom)
    final trimH = (rect.height * 0.11).clamp(4.0, 7.0);
    canvas.drawRect(
      Rect.fromLTWH(rect.left - 1.5, rect.top, rect.width + 3, trimH),
      Paint()..color = Colors.white,
    );
    canvas.drawRect(
      Rect.fromLTWH(rect.left - 1.5, rect.bottom - trimH, rect.width + 3, trimH),
      Paint()..color = const Color(0xFFE9EEF2),
    );

    // Dark cartoon outline
    canvas.drawRRect(
      wallRRect,
      Paint()
        ..color = _outline
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.0,
    );

    if (isGroundFloor) {
      // Ground-floor entrance with double red/brown doors + side windows
      final doorW = (rect.width * 0.28).clamp(24.0, 44.0);
      final doorH = rect.height * 0.68;
      final doorRect = Rect.fromLTWH(
        rect.center.dx - doorW * 0.5,
        rect.bottom - trimH - doorH,
        doorW,
        doorH,
      );
      canvas.drawRect(doorRect, Paint()..color = const Color(0xFF8C1D18));
      canvas.drawRect(
        doorRect,
        Paint()
          ..color = Colors.white
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.0,
      );
      // Center seam & doorknobs
      canvas.drawLine(
        Offset(doorRect.center.dx, doorRect.top),
        Offset(doorRect.center.dx, doorRect.bottom),
        Paint()..color = _outline..strokeWidth = 1.6,
      );
      canvas.drawCircle(Offset(doorRect.center.dx - 3.5, doorRect.center.dy + 2), 1.8, Paint()..color = const Color(0xFFFFD54F));
      canvas.drawCircle(Offset(doorRect.center.dx + 3.5, doorRect.center.dy + 2), 1.8, Paint()..color = const Color(0xFFFFD54F));
    } else if (rect.width >= 42) {
      // Two clearly visible 6-pane light-blue windows with red/tan ledges
      final winCount = rect.width >= 76 ? 2 : 1;
      final winW = (rect.width * (winCount == 2 ? 0.27 : 0.45)).clamp(16.0, 38.0);
      final winH = rect.height * 0.54;
      final winY = rect.center.dy - winH * 0.5;
      final xs = winCount == 2
          ? [rect.left + rect.width * 0.28 - winW * 0.5, rect.left + rect.width * 0.72 - winW * 0.5]
          : [rect.center.dx - winW * 0.5];

      for (final wx in xs) {
        final wRect = Rect.fromLTWH(wx, winY, winW, winH);
        // Light-blue glass
        canvas.drawRect(wRect, Paint()..color = const Color(0xFF7FD8FF));
        // Subtle interior curtain/room detail
        canvas.drawRect(
          Rect.fromLTWH(wRect.left, wRect.top, wRect.width * 0.28, wRect.height * 0.65),
          Paint()..color = const Color(0xFF3E9FD1).withValues(alpha: 0.45),
        );
        // Window frame & 6-pane crossbars
        final framePaint = Paint()
          ..color = Colors.white
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.8;
        canvas.drawRect(wRect, framePaint);
        canvas.drawLine(Offset(wRect.center.dx, wRect.top), Offset(wRect.center.dx, wRect.bottom), framePaint);
        canvas.drawLine(Offset(wRect.left, wRect.top + winH * 0.35), Offset(wRect.right, wRect.top + winH * 0.35), framePaint);
        canvas.drawLine(Offset(wRect.left, wRect.top + winH * 0.68), Offset(wRect.right, wRect.top + winH * 0.68), framePaint);

        // Red window ledge below window
        final ledge = RRect.fromRectAndRadius(
          Rect.fromLTWH(wx - 2.5, wRect.bottom, winW + 5, 4.5),
          const Radius.circular(1.5),
        );
        canvas.drawRRect(ledge, Paint()..color = const Color(0xFFB71C1C));
        canvas.drawRRect(
          ledge,
          Paint()
            ..color = _outline
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1.2,
        );
      }
    }
  }

  void _drawConstructionCrane({
    required Canvas canvas,
    required double w,
    required double trolleyX,
    required double craneTopY,
    required double sectionTopY,
    required double sectionWidth,
  }) {
    // Horizontal yellow-and-black striped crane beam in upper-right/top
    final beamH = 12.0;
    final beamRect = Rect.fromLTWH(w * 0.08, craneTopY - beamH, w * 0.92, beamH);
    canvas.drawRect(beamRect, Paint()..color = const Color(0xFFFFC107));
    final stripePaint = Paint()..color = const Color(0xFF212121);
    canvas.save();
    canvas.clipRect(beamRect);
    for (double x = beamRect.left - 12; x < beamRect.right + 12; x += 18) {
      final stripe = Path()
        ..moveTo(x, beamRect.top)
        ..lineTo(x + 8, beamRect.top)
        ..lineTo(x + 2, beamRect.bottom)
        ..lineTo(x - 6, beamRect.bottom)
        ..close();
      canvas.drawPath(stripe, stripePaint);
    }
    canvas.restore();
    canvas.drawRect(
      beamRect,
      Paint()
        ..color = _outline
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.0,
    );

    // Hanging cable from beam to pulley block
    final pulleyTopY = craneTopY + 18;
    canvas.drawLine(
      Offset(trolleyX, craneTopY),
      Offset(trolleyX, pulleyTopY),
      Paint()
        ..color = _outline
        ..strokeWidth = 3.5,
    );

    // Yellow & black striped pulley block with yellow circular center
    final pulleyRect = RRect.fromRectAndRadius(
      Rect.fromCenter(center: Offset(trolleyX, pulleyTopY + 12), width: 28, height: 24),
      const Radius.circular(5),
    );
    canvas.drawRRect(pulleyRect, Paint()..color = const Color(0xFFFFC107));
    canvas.drawRRect(
      pulleyRect,
      Paint()
        ..color = _outline
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.0,
    );
    canvas.drawCircle(Offset(trolleyX, pulleyTopY + 12), 6.5, Paint()..color = const Color(0xFF263238));
    canvas.drawCircle(Offset(trolleyX, pulleyTopY + 12), 3.0, Paint()..color = const Color(0xFFFFD54F));

    // Metallic 2-jaw claw/grabber gripping top corners of active apartment section
    final clawOrigin = Offset(trolleyX, pulleyTopY + 23);
    final leftGrab = Offset(trolleyX - math.min(26.0, sectionWidth * 0.42), sectionTopY + 2);
    final rightGrab = Offset(trolleyX + math.min(26.0, sectionWidth * 0.42), sectionTopY + 2);

    final clawOutline = Paint()
      ..color = _outline
      ..style = PaintingStyle.stroke
      ..strokeWidth = 7.0
      ..strokeCap = StrokeCap.round;
    final clawMetal = Paint()
      ..color = const Color(0xFFD0D7DE)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 4.2
      ..strokeCap = StrokeCap.round;

    for (final grab in [leftGrab, rightGrab]) {
      final mid = Offset((clawOrigin.dx + grab.dx) * 0.5 + (grab.dx < clawOrigin.dx ? -8 : 8), (clawOrigin.dy + grab.dy) * 0.5);
      final p = Path()
        ..moveTo(clawOrigin.dx, clawOrigin.dy)
        ..lineTo(mid.dx, mid.dy)
        ..lineTo(grab.dx, grab.dy);
      canvas.drawPath(p, clawOutline);
      canvas.drawPath(p, clawMetal);
    }
  }

  void _drawMotionStreaks(Canvas canvas, Rect rect, double dir) {
    final paint = Paint()
      ..color = Colors.white.withValues(alpha: 0.45)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3.0
      ..strokeCap = StrokeCap.round;
    for (int i = 0; i < 3; i++) {
      final y = rect.top + (i + 1) * (rect.height / 4);
      final startX = dir > 0 ? rect.right : rect.left;
      canvas.drawLine(Offset(startX, y), Offset(startX + dir * 28, y - 10), paint);
    }
  }

  @override
  bool shouldRepaint(covariant StackCartoonPainter oldDelegate) => true;
}
