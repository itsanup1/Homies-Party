import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../cornhole_config.dart';
import '../models/cornhole_models.dart';
import '../physics/cornhole_physics.dart';

/// Upgraded CustomPainter for Cornhole.
///
/// Features:
/// - Board occupies 80% of screen width (75%-85% specification) positioned in upper screen.
/// - Big tactile beanbags at 13.5% of screen width (12%-15% specification).
/// - Completely removed aim lines, dotted arcs, cones, and landing markers.
/// - Shows ONLY a small instinct direction arrow near the bag while dragging.
/// - Consistent non-flipping camera view for both players and AI.
/// - Height-scaling bag flight with separated dynamic ground shadows.
/// - Beautiful wooden board with grain, crisp bevels, and recessed shaded hole.
class CornholeBoardPainter extends CustomPainter {
  final CornholeMatchState matchState;
  final Offset? dragVector; // Current drag offset from touch origin
  final bool isAiming;
  final CornholePlayer activePlayer;

  // Board layout proportion constants
  static const double boardFrontWidthFactor = 0.80; // 80% of screen width
  static const double boardBackWidthFactor = 0.68;  // 68% for subtle perspective
  static const double bagWidthFactor = 0.135;        // 13.5% of screen width

  CornholeBoardPainter({
    required this.matchState,
    this.dragVector,
    this.isAiming = false,
    required this.activePlayer,
  });

  // --- Layout Helper Getters (deterministic for tests & responsive painting) ---
  static double getBoardWidth(Size size) => size.width * boardFrontWidthFactor;
  static double getBagSize(Size size) => size.width * bagWidthFactor;
  static double getBoardTop(Size size) =>
      math.max(size.height * 0.17, 122.0);
  static double getBoardBottom(Size size) =>
      getBoardTop(size) + size.height * 0.35;
  static Offset getThrowOrigin(Size size) =>
      Offset(size.width / 2.0, size.height * 0.80);

  static Offset getHoleCenter(Size size) {
    final top = getBoardTop(size);
    final bottom = getBoardBottom(size);
    return Offset(size.width / 2.0, top + (bottom - top) * 0.24);
  }

  static double getHoleRadiusX(Size size) => size.width * 0.082;
  static double getHoleRadiusY(Size size) => size.width * 0.082 * 0.65;

  /// Projects 3D court position into screen coordinates.
  /// Board lies from Y = 0 (front) to Y = boardLength (back).
  /// Throw origin is at Y = -throwDistance (bottom of screen).
  Offset project(Vector3 p, Size size) {
    final boardTop = getBoardTop(size);
    final boardBottom = getBoardBottom(size);
    final throwY = getThrowOrigin(size).dy;

    double screenY;
    double widthAtY;

    if (p.y >= 0) {
      // On or over the board (Y in 0..boardLength)
      final t = (p.y / CornholeConfig.boardLength).clamp(0.0, 1.4);
      // Perspective interpolation from front (bottom) to back (top)
      screenY = boardBottom - t * (boardBottom - boardTop);
      widthAtY = size.width *
          (boardFrontWidthFactor -
              t * (boardFrontWidthFactor - boardBackWidthFactor));
    } else {
      // Between throw line and board front (Y in -throwDistance..0)
      final t = (-p.y / CornholeConfig.throwDistance).clamp(0.0, 1.0);
      screenY = boardBottom + t * (throwY - boardBottom);
      widthAtY = size.width *
          (boardFrontWidthFactor + t * (1.0 - boardFrontWidthFactor));
    }

    // Lateral X projection: court X is in [-boardWidth/2, +boardWidth/2]
    final halfBoardW = CornholeConfig.boardWidth / 2.0;
    final screenX = (size.width / 2.0) + (p.x / halfBoardW) * (widthAtY / 2.0);

    // Elevation Z shifts visual position upward
    final visualY = screenY - (p.z * 1.35);

    return Offset(screenX, visualY);
  }

  @override
  void paint(Canvas canvas, Size size) {
    _drawBackyardLawn(canvas, size);
    _drawBoard(canvas, size);
    _drawSettledBags(canvas, size);
    _drawInstinctArrow(canvas, size);
    _drawActiveBags(canvas, size);
    _drawInHandBag(canvas, size);
  }

  void _drawBackyardLawn(Canvas canvas, Size size) {
    final lawnRect = Rect.fromLTWH(0, 0, size.width, size.height);

    // Rich backyard green lawn gradient
    final lawnPaint = Paint()
      ..shader = const LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [
          Color(0xFF1B4D20), // Rich forest lawn deep
          Color(0xFF2E7D32), // Vibrant grass green
          Color(0xFF388E3C), // Summer lawn near
        ],
      ).createShader(lawnRect);
    canvas.drawRect(lawnRect, lawnPaint);

    // Subtle mowing stripe texture
    final stripePaint = Paint()
      ..color = Colors.white.withValues(alpha: 0.032)
      ..style = PaintingStyle.fill;

    for (double y = 0; y < size.height; y += 40.0) {
      canvas.drawRect(Rect.fromLTWH(0, y, size.width, 20.0), stripePaint);
    }
    // Crisp lawn court boundary accent
    final courtDot = Paint()..color = Colors.white.withValues(alpha: 0.18);
    for (double y = 24; y < size.height - 24; y += 28) {
      canvas.drawCircle(Offset(14, y), 1.4, courtDot);
      canvas.drawCircle(Offset(size.width - 14, y), 1.4, courtDot);
    }

    // Soft perimeter vignette + warm afternoon sunbeam
    final sunPaint = Paint()
      ..shader = RadialGradient(
        center: const Alignment(-0.4, -0.5),
        radius: 0.9,
        colors: [
          const Color(0xFFFDE047).withValues(alpha: 0.14),
          Colors.transparent,
        ],
      ).createShader(lawnRect);
    canvas.drawRect(lawnRect, sunPaint);

    final vignettePaint = Paint()
      ..shader = RadialGradient(
        center: Alignment.center,
        radius: 0.95,
        colors: [
          Colors.transparent,
          Colors.black.withValues(alpha: 0.32),
        ],
      ).createShader(lawnRect);
    canvas.drawRect(lawnRect, vignettePaint);
  }

  void _drawBoard(Canvas canvas, Size size) {
    final boardTop = getBoardTop(size);
    final boardBottom = getBoardBottom(size);
    final frontHalfW = (size.width * boardFrontWidthFactor) / 2.0;
    final backHalfW = (size.width * boardBackWidthFactor) / 2.0;
    final cx = size.width / 2.0;
    const boardThickness = 18.0;

    // Corner coordinates
    final pFrontLeft = Offset(cx - frontHalfW, boardBottom);
    final pFrontRight = Offset(cx + frontHalfW, boardBottom);
    final pBackRight = Offset(cx + backHalfW, boardTop);
    final pBackLeft = Offset(cx - backHalfW, boardTop);

    // 1. Soft Ambient Drop Shadow under Board
    final shadowPath = Path()
      ..moveTo(pFrontLeft.dx - 4, pFrontLeft.dy + boardThickness + 4)
      ..lineTo(pFrontRight.dx + 4, pFrontRight.dy + boardThickness + 4)
      ..lineTo(pBackRight.dx + 14, pBackRight.dy + 8)
      ..lineTo(pBackLeft.dx + 8, pBackLeft.dy + 8)
      ..close();

    canvas.drawPath(
      shadowPath,
      Paint()
        ..color = Colors.black.withValues(alpha: 0.32)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 12.0),
    );

    // 2. Board Front Face (Thickness)
    final frontFacePath = Path()
      ..moveTo(pFrontLeft.dx, pFrontLeft.dy)
      ..lineTo(pFrontRight.dx, pFrontRight.dy)
      ..lineTo(pFrontRight.dx, pFrontRight.dy + boardThickness)
      ..lineTo(pFrontLeft.dx, pFrontLeft.dy + boardThickness)
      ..close();

    canvas.drawPath(
      frontFacePath,
      Paint()..color = const Color(0xFF6D4C41), // Rich dark oak rim
    );

    // Front edge highlight
    canvas.drawLine(
      Offset(pFrontLeft.dx, pFrontLeft.dy + 1),
      Offset(pFrontRight.dx, pFrontRight.dy + 1),
      Paint()
        ..color = Colors.white.withValues(alpha: 0.40)
        ..strokeWidth = 1.5,
    );

    // 3. Board Top Surface (Lacquered Maple / Birch Wood)
    final topSurfacePath = Path()
      ..moveTo(pFrontLeft.dx, pFrontLeft.dy)
      ..lineTo(pFrontRight.dx, pFrontRight.dy)
      ..lineTo(pBackRight.dx, pBackRight.dy)
      ..lineTo(pBackLeft.dx, pBackLeft.dy)
      ..close();

    final woodGradient = LinearGradient(
      begin: Alignment.bottomCenter,
      end: Alignment.topCenter,
      colors: const [
        Color(0xFFF3DFC1), // Warm honey maple near
        Color(0xFFE8CCAA),
        Color(0xFFDCB891), // Lacquered birch far
      ],
    ).createShader(Rect.fromPoints(pFrontLeft, pBackRight));

    canvas.drawPath(topSurfacePath, Paint()..shader = woodGradient);

    // 4. Subtle Wood Grain Plank Lines
    final grainPaint = Paint()
      ..color = const Color(0xFF8D6E63).withValues(alpha: 0.14)
      ..strokeWidth = 1.2;

    for (int i = 1; i < 4; i++) {
      final t = i / 4.0;
      final lx = pFrontLeft.dx + t * (pFrontRight.dx - pFrontLeft.dx);
      final rx = pBackLeft.dx + t * (pBackRight.dx - pBackLeft.dx);
      canvas.drawLine(Offset(lx, boardBottom), Offset(rx, boardTop), grainPaint);
    }

    // 5. Regulation White Inset Border Stripe
    const inset = 6.0;
    final borderPath = Path()
      ..moveTo(pFrontLeft.dx + inset, pFrontLeft.dy - inset * 0.8)
      ..lineTo(pFrontRight.dx - inset, pFrontRight.dy - inset * 0.8)
      ..lineTo(pBackRight.dx - inset, pBackRight.dy + inset * 0.8)
      ..lineTo(pBackLeft.dx + inset, pBackLeft.dy + inset * 0.8)
      ..close();

    canvas.drawPath(
      borderPath,
      Paint()
        ..color = Colors.white.withValues(alpha: 0.88)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.4,
    );

    // 6. Center Chevron Accent Pointing Toward Hole
    final chevronTip = Offset(cx, boardTop + (boardBottom - boardTop) * 0.52);
    final chevronLeft = Offset(cx - frontHalfW * 0.55, boardBottom - 18);
    final chevronRight = Offset(cx + frontHalfW * 0.55, boardBottom - 18);

    final chevronPath = Path()
      ..moveTo(chevronLeft.dx, chevronLeft.dy)
      ..lineTo(chevronTip.dx, chevronTip.dy)
      ..lineTo(chevronRight.dx, chevronRight.dy);

    canvas.drawPath(
      chevronPath,
      Paint()
        ..color = const Color(0xFFE53935).withValues(alpha: 0.28)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3.5,
    );

    // 7. Regulation Hole with Deep Cavity, Shading & Rim
    final holeCenter = getHoleCenter(size);
    final hrx = getHoleRadiusX(size);
    final hry = getHoleRadiusY(size);
    final holeRect = Rect.fromCenter(center: holeCenter, width: hrx * 2, height: hry * 2);

    // Dark cavity interior
    canvas.drawOval(
      holeRect,
      Paint()..color = const Color(0xFF140A28), // Deep ink cavity
    );

    // Inner bevel depth shadow
    final bevelPaint = Paint()
      ..shader = RadialGradient(
        center: const Alignment(0, -0.35),
        radius: 0.9,
        colors: [
          Colors.black.withValues(alpha: 0.85),
          Colors.black.withValues(alpha: 0.20),
        ],
      ).createShader(holeRect);
    canvas.drawOval(holeRect, bevelPaint);

    // Crisp regulation white rim
    canvas.drawOval(
      holeRect,
      Paint()
        ..color = Colors.white.withValues(alpha: 0.95)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.5,
    );
  }

  void _drawSettledBags(Canvas canvas, Size size) {
    for (final bag in matchState.activeBags) {
      if (bag.status == BagStatus.onBoard ||
          bag.status == BagStatus.offBoard ||
          bag.status == BagStatus.inHole) {
        _renderSingleBag(canvas, size, bag);
      }
    }
  }

  void _drawActiveBags(Canvas canvas, Size size) {
    for (final bag in matchState.activeBags) {
      if (bag.status == BagStatus.flying || bag.status == BagStatus.sliding) {
        _renderSingleBag(canvas, size, bag);
      }
    }
  }

  void _drawInHandBag(Canvas canvas, Size size) {
    // If all bags are settled, draw the ready bag at the throw origin
    if (CornholePhysics.areAllBagsSettled(matchState.activeBags) &&
        !matchState.isRoundComplete &&
        !matchState.isMatchOver) {
      final throwPos = getThrowOrigin(size);
      final bag = CornholeBag(
        id: -1,
        owner: activePlayer,
        position: const Vector3(0, -CornholeConfig.throwDistance, 0),
        status: BagStatus.inHand,
      );
      _renderBagAtScreen(canvas, size, throwPos, 0.0, bag, 1.0, 0.0);
    }
  }

  void _renderSingleBag(Canvas canvas, Size size, CornholeBag bag) {
    if (bag.status == BagStatus.inHole && bag.position.z < -18.0) return;

    final screenPos = project(bag.position, size);

    // Surface elevation Z for ground shadow
    final surfaceZ = bag.position.y >= 0 &&
            bag.position.y <= CornholeConfig.boardLength &&
            bag.position.x.abs() <= CornholeConfig.boardWidth / 2.0
        ? CornholeConfig.boardFrontHeight +
            (bag.position.y / CornholeConfig.boardLength) *
                (CornholeConfig.boardBackHeight -
                    CornholeConfig.boardFrontHeight)
        : 0.0;

    final heightAboveSurface = (bag.position.z - surfaceZ).clamp(0.0, 300.0);
    // Height visual scaling: rises up in flight, scales down on landing
    final flightScale = 1.0 + (heightAboveSurface / 90.0).clamp(0.0, 0.35);

    _renderBagAtScreen(
      canvas,
      size,
      screenPos,
      bag.rotation,
      bag,
      flightScale,
      heightAboveSurface,
    );
  }

  void _renderBagAtScreen(
    Canvas canvas,
    Size size,
    Offset screenPos,
    double rotation,
    CornholeBag bag,
    double scale,
    double heightAboveSurface,
  ) {
    final baseBagSize = getBagSize(size);
    final currentBagW = baseBagSize * scale;
    final currentBagH = baseBagSize * 0.90 * scale;

    // --- Dynamic Ground Shadow ---
    if (bag.status != BagStatus.inHole) {
      // Shadow drops down and separates as bag rises in height
      final shadowPos = screenPos.translate(0, heightAboveSurface * 1.1 + 4.0);
      final shadowSpread = 1.0 + (heightAboveSurface / 80.0);
      final shadowAlpha =
          (0.48 - (heightAboveSurface / 250.0)).clamp(0.12, 0.48);

      final shadowRect = Rect.fromCenter(
        center: shadowPos,
        width: currentBagW * 1.15 * shadowSpread,
        height: currentBagH * 0.65 * shadowSpread,
      );

      canvas.drawOval(
        shadowRect,
        Paint()
          ..color = Colors.black.withValues(alpha: shadowAlpha)
          ..maskFilter = MaskFilter.blur(
            BlurStyle.normal,
            (4.0 + heightAboveSurface * 0.12).clamp(2.0, 16.0),
          ),
      );
    }

    // --- Stitched Cloth Beanbag Cushion ---
    canvas.save();
    canvas.translate(screenPos.dx, screenPos.dy);
    canvas.rotate(rotation);

    final rRect = RRect.fromRectAndRadius(
      Rect.fromCenter(
        center: Offset.zero,
        width: currentBagW,
        height: currentBagH,
      ),
      Radius.circular(currentBagW * 0.25),
    );

    // Fabric Gradient (Cherry Red vs Royal Blue)
    final fabricGradient = LinearGradient(
      begin: Alignment.topLeft,
      end: Alignment.bottomRight,
      colors: [
        bag.owner.lightColor,
        bag.owner.color,
        bag.owner.darkColor,
      ],
    ).createShader(rRect.outerRect);

    // Bag base body
    canvas.drawRRect(rRect, Paint()..shader = fabricGradient);

    // Stitched perimeter seam (dashed regulation thread line)
    final seamRect = RRect.fromRectAndRadius(
      Rect.fromCenter(
        center: Offset.zero,
        width: currentBagW - 7.0,
        height: currentBagH - 6.0,
      ),
      Radius.circular(currentBagW * 0.18),
    );

    canvas.drawRRect(
      seamRect,
      Paint()
        ..color = Colors.white.withValues(alpha: 0.68)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.4,
    );

    // Corner fabric fold creases
    final foldPaint = Paint()
      ..color = Colors.black.withValues(alpha: 0.22)
      ..strokeWidth = 1.2;
    final hw = currentBagW / 2.0;
    final hh = currentBagH / 2.0;
    canvas.drawLine(Offset(-hw + 3, -hh + 3), Offset(-hw + 9, -hh + 9), foldPaint);
    canvas.drawLine(Offset(hw - 3, -hh + 3), Offset(hw - 9, -hh + 9), foldPaint);
    canvas.drawLine(Offset(-hw + 3, hh - 3), Offset(-hw + 9, hh - 9), foldPaint);
    canvas.drawLine(Offset(hw - 3, hh - 3), Offset(hw - 9, hh - 9), foldPaint);

    // Center beanbag tuft / weight button
    canvas.drawCircle(
      Offset.zero,
      currentBagW * 0.10,
      Paint()..color = Colors.white.withValues(alpha: 0.35),
    );

    canvas.restore();
  }

  /// Draws ONLY a small direction arrow near the bag while dragging.
  /// (Strictly NO aim lines, NO cones, NO dotted arcs, NO landing markers).
  void _drawInstinctArrow(Canvas canvas, Size size) {
    if (!isAiming || dragVector == null) return;

    final dist = dragVector!.distance;
    if (dist < CornholeConfig.minDragDistance) return;

    final bagCenter = getThrowOrigin(size);
    final bagSize = getBagSize(size);

    // Direction angle from touch drag (pointing in swipe direction)
    final angle = math.atan2(dragVector!.dy, dragVector!.dx);

    // Arrow length is approximately one bag length (~45-55px)
    final arrowLength = bagSize * 1.05;

    // Starts just at the edge of the bag
    final startOffset = Offset(
      bagCenter.dx + math.cos(angle) * (bagSize * 0.55),
      bagCenter.dy + math.sin(angle) * (bagSize * 0.55),
    );

    final endOffset = Offset(
      startOffset.dx + math.cos(angle) * arrowLength,
      startOffset.dy + math.sin(angle) * arrowLength,
    );

    // Sleek arrow shaft
    final arrowPaint = Paint()
      ..color = activePlayer.lightColor
      ..strokeWidth = 3.6
      ..strokeCap = StrokeCap.round
      ..style = PaintingStyle.stroke;

    canvas.drawLine(startOffset, endOffset, arrowPaint);

    // Arrow head (small wings)
    const headAngle = 0.45; // ~26 degrees
    const headLength = 11.0;

    final p1 = Offset(
      endOffset.dx - headLength * math.cos(angle - headAngle),
      endOffset.dy - headLength * math.sin(angle - headAngle),
    );
    final p2 = Offset(
      endOffset.dx - headLength * math.cos(angle + headAngle),
      endOffset.dy - headLength * math.sin(angle + headAngle),
    );

    final headPath = Path()
      ..moveTo(p1.dx, p1.dy)
      ..lineTo(endOffset.dx, endOffset.dy)
      ..lineTo(p2.dx, p2.dy);

    canvas.drawPath(
      headPath,
      Paint()
        ..color = activePlayer.lightColor
        ..strokeWidth = 3.6
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round
        ..style = PaintingStyle.stroke,
    );
  }

  @override
  bool shouldRepaint(covariant CornholeBoardPainter oldDelegate) => true;
}
