import 'dart:math' as math;

import 'package:flutter/material.dart';

/// Detailed 2D cartoon artwork helpers for the Ancient Jungle-Temple world
/// matching the two attached visual references:
/// - Carved sandstone brick platforms with Mayan glyph frieze & cracks
/// - Towering stone arches with moss caps & hanging jungle vines
/// - Carved green stone Tiki guardian statues
/// - Broken stone masonry & lush jungle foliage
/// - Detailed wooden crates, rotating wooden cross + rope, and feathered Tiki masks
class BounceTempleArt {
  BounceTempleArt._();

  static const Color ink = Color(0xFF1F1810);
  static const Color stoneLight = Color(0xFFCBB07E);
  static const Color stoneMid = Color(0xFFA88958);
  static const Color stoneDark = Color(0xFF7D623C);
  static const Color tikiLight = Color(0xFF819E72);
  static const Color tikiMid = Color(0xFF637E56);
  static const Color tikiDark = Color(0xFF475D3D);
  static const Color mossBright = Color(0xFF4CD93B);
  static const Color mossDark = Color(0xFF289624);
  static const Color woodLight = Color(0xFFB58254);
  static const Color woodDark = Color(0xFF7D522D);

  static Paint get _inkStroke => Paint()
    ..color = ink
    ..style = PaintingStyle.stroke
    ..strokeWidth = 2.2
    ..strokeJoin = StrokeJoin.round
    ..strokeCap = StrokeCap.round;

  /// Draws a detailed sandstone-brick platform with carved glyph frieze & cracks.
  static void drawTemplePlatform(Canvas canvas, Rect rect) {
    final rr = RRect.fromRectAndRadius(rect, const Radius.circular(4));
    canvas.save();
    canvas.clipRRect(rr);

    // Base sandstone fill
    canvas.drawRect(
      rect,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [stoneLight, stoneMid, stoneDark],
        ).createShader(rect),
    );

    // Top carved glyph frieze band (from Reference 1 & 2)
    if (rect.height >= 28) {
      final friezeH = 16.0;
      final friezeRect = Rect.fromLTWH(rect.left, rect.top + 8, rect.width, friezeH);
      canvas.drawRect(friezeRect, Paint()..color = const Color(0xFF997C50));
      canvas.drawLine(
        Offset(rect.left, friezeRect.top),
        Offset(rect.right, friezeRect.top),
        Paint()..color = ink..strokeWidth = 1.6,
      );
      canvas.drawLine(
        Offset(rect.left, friezeRect.bottom),
        Offset(rect.right, friezeRect.bottom),
        Paint()..color = ink..strokeWidth = 1.6,
      );

      // Carved geometric Mayan glyphs along the frieze
      final glyphPaint = Paint()
        ..color = const Color(0xFF4A3720)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.4;
      for (double gx = rect.left + 10; gx < rect.right - 10; gx += 18) {
        final cy = friezeRect.center.dy;
        canvas.drawRect(Rect.fromCenter(center: Offset(gx, cy), width: 8, height: 8), glyphPaint);
        canvas.drawCircle(Offset(gx, cy), 2.0, Paint()..color = const Color(0xFF4A3720));
      }
    }

    // Staggered stone brick mortar lines
    final mortar = Paint()
      ..color = ink.withValues(alpha: 0.72)
      ..strokeWidth = 1.5;
    final startRowY = rect.height >= 28 ? rect.top + 24 : rect.top;
    int rowIdx = 0;
    for (double y = startRowY + 18; y < rect.bottom; y += 18) {
      canvas.drawLine(Offset(rect.left, y), Offset(rect.right, y), mortar);
      final offset = (rowIdx.isEven ? 0.0 : 18.0);
      for (double x = rect.left + offset + 22; x < rect.right - 6; x += 36) {
        canvas.drawLine(Offset(x, y - 18), Offset(x, y), mortar);
      }
      rowIdx++;
    }

    // Top highlight rim
    canvas.drawRect(
      Rect.fromLTWH(rect.left, rect.top, rect.width, 4.0),
      Paint()..color = const Color(0xFFE5CE9E),
    );

    canvas.restore();
    canvas.drawRRect(rr, _inkStroke);
  }

  /// Draws lush rounded jungle bushes behind temple pillars.
  static void drawJungleBush(Canvas canvas, Offset baseCenter, double width) {
    final fill = Paint()..color = const Color(0xFF43BA38);
    final hi = Paint()..color = const Color(0xFF6CE354);
    final r = width * 0.24;

    final path = Path()
      ..addOval(Rect.fromCircle(center: baseCenter + Offset(-width * 0.26, -r * 0.7), radius: r * 0.9))
      ..addOval(Rect.fromCircle(center: baseCenter + Offset(width * 0.26, -r * 0.7), radius: r * 0.9))
      ..addOval(Rect.fromCircle(center: baseCenter + Offset(0, -r * 1.1), radius: r * 1.15));
    canvas.drawPath(path, fill);
    canvas.drawCircle(baseCenter + Offset(-width * 0.08, -r * 1.35), r * 0.55, hi);
    canvas.drawPath(path, _inkStroke..strokeWidth = 2.0);
  }

  /// Draws a towering ancient stone arch with moss cap, hanging vines, and
  /// flanking carved green Tiki guardian statues (Reference 1).
  static void drawStoneArchWithTikis(
    Canvas canvas, {
    required double centerX,
    required double groundY,
    required double archWidth,
    required double archHeight,
  }) {
    final pillarW = 36.0;
    final leftX = centerX - archWidth * 0.5;
    final rightX = centerX + archWidth * 0.5 - pillarW;
    final archTopY = groundY - archHeight;

    // Jungle bushes behind the arch
    drawJungleBush(canvas, Offset(centerX, groundY), archWidth * 0.88);

    // Left & Right carved stone pillars (stacked stone blocks)
    for (final px in [leftX, rightX]) {
      final blockH = 26.0;
      for (double y = groundY - blockH; y > archTopY + 34; y -= blockH) {
        final bRect = RRect.fromRectAndRadius(
          Rect.fromLTWH(px, y, pillarW, blockH),
          const Radius.circular(3),
        );
        canvas.drawRRect(bRect, Paint()..color = stoneMid);
        canvas.drawRRect(
          RRect.fromRectAndRadius(Rect.fromLTWH(px + 2, y + 2, pillarW - 4, 5), const Radius.circular(2)),
          Paint()..color = stoneLight,
        );
        canvas.drawRRect(bRect, _inkStroke..strokeWidth = 1.9);
      }
    }

    // Curved stone arch keystone ring
    final archRect = Rect.fromLTWH(
      leftX + pillarW * 0.5,
      archTopY,
      archWidth - pillarW,
      110.0,
    );
    canvas.drawArc(
      archRect,
      math.pi,
      math.pi,
      false,
      Paint()
        ..color = stoneMid
        ..style = PaintingStyle.stroke
        ..strokeWidth = 30.0,
    );
    canvas.drawArc(
      archRect.deflate(-15),
      math.pi,
      math.pi,
      false,
      _inkStroke..strokeWidth = 2.2,
    );
    canvas.drawArc(
      archRect.deflate(15),
      math.pi,
      math.pi,
      false,
      _inkStroke..strokeWidth = 2.2,
    );

    // Hanging green jungle vines inside the arch
    final vinePaint = Paint()
      ..color = mossDark
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.4
      ..strokeCap = StrokeCap.round;
    final leafPaint = Paint()..color = mossBright;
    for (int i = -2; i <= 2; i++) {
      final vx = centerX + i * (archWidth * 0.14);
      final vTop = archTopY + 18 + (i.abs() * 12);
      final vLen = 58.0 + (2 - i.abs()) * 22.0;
      final vp = Path()
        ..moveTo(vx, vTop)
        ..quadraticBezierTo(vx + (i.isEven ? 8 : -8), vTop + vLen * 0.5, vx, vTop + vLen);
      canvas.drawPath(vp, vinePaint);
      for (double ly = vTop + 14; ly < vTop + vLen; ly += 16) {
        canvas.drawOval(Rect.fromCenter(center: Offset(vx + 4, ly), width: 7, height: 4), leafPaint);
      }
    }

    // Lush green moss/foliage cap over top of arch
    final mossCap = Path()
      ..addOval(Rect.fromCenter(center: Offset(centerX, archTopY - 8), width: archWidth * 0.72, height: 28))
      ..addOval(Rect.fromCenter(center: Offset(leftX + 18, archTopY + 12), width: 38, height: 28))
      ..addOval(Rect.fromCenter(center: Offset(rightX + 18, archTopY + 12), width: 38, height: 28));
    canvas.drawPath(mossCap, Paint()..color = mossBright);
    canvas.drawPath(mossCap, _inkStroke..strokeWidth = 2.0);

    // Flanking carved green stone Tiki guardian statues at pillar bases
    drawTikiStatue(canvas, Offset(leftX + pillarW * 0.5, groundY), 38, 74);
    drawTikiStatue(canvas, Offset(rightX + pillarW * 0.5, groundY), 38, 74);
  }

  /// Draws a carved green stone Tiki guardian statue (Reference 1).
  static void drawTikiStatue(Canvas canvas, Offset bottomCenter, double w, double h) {
    final rect = RRect.fromRectAndRadius(
      Rect.fromLTWH(bottomCenter.dx - w * 0.5, bottomCenter.dy - h, w, h),
      const Radius.circular(4),
    );
    canvas.drawRRect(
      rect,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [tikiLight, tikiMid, tikiDark],
        ).createShader(rect.outerRect),
    );
    canvas.drawRRect(rect, _inkStroke..strokeWidth = 2.0);

    final cx = bottomCenter.dx;
    final topY = bottomCenter.dy - h;
    final line = _inkStroke..strokeWidth = 1.6;

    // Furrowed carved brow
    canvas.drawLine(Offset(cx - w * 0.34, topY + h * 0.22), Offset(cx + w * 0.34, topY + h * 0.22), line);
    // Carved eyes
    for (final ex in [cx - w * 0.18, cx + w * 0.18]) {
      canvas.drawOval(Rect.fromCenter(center: Offset(ex, topY + h * 0.33), width: 9, height: 6), Paint()..color = tikiLight);
      canvas.drawOval(Rect.fromCenter(center: Offset(ex, topY + h * 0.33), width: 9, height: 6), line);
      canvas.drawCircle(Offset(ex, topY + h * 0.33), 1.6, Paint()..color = ink);
    }
    // Carved grimacing mouth
    final mouth = RRect.fromRectAndRadius(
      Rect.fromCenter(center: Offset(cx, topY + h * 0.52), width: w * 0.52, height: 9),
      const Radius.circular(2),
    );
    canvas.drawRRect(mouth, Paint()..color = tikiDark);
    canvas.drawRRect(mouth, line);
    // Carved arms/hands at lower half
    canvas.drawRect(Rect.fromLTWH(cx - w * 0.36, topY + h * 0.66, w * 0.72, h * 0.16), line);
  }

  /// Draws stepped broken stone masonry + moss tufts (Reference 2).
  static void drawBrokenMasonryCluster(Canvas canvas, Offset bottomLeft, double scale) {
    final blocks = [
      Rect.fromLTWH(0, -34, 48, 34),
      Rect.fromLTWH(46, -38, 44, 38),
      Rect.fromLTWH(88, -32, 42, 32),
      Rect.fromLTWH(22, -68, 46, 34),
      Rect.fromLTWH(66, -72, 44, 34),
      Rect.fromLTWH(50, -104, 40, 32),
    ];
    canvas.save();
    canvas.translate(bottomLeft.dx, bottomLeft.dy);
    canvas.scale(scale, scale);
    for (final b in blocks) {
      final rr = RRect.fromRectAndRadius(b, const Radius.circular(4));
      canvas.drawRRect(rr, Paint()..color = stoneDark);
      canvas.drawRRect(
        RRect.fromRectAndRadius(Rect.fromLTWH(b.left + 3, b.top + 3, b.width - 6, 6), const Radius.circular(2)),
        Paint()..color = stoneMid,
      );
      canvas.drawRRect(rr, _inkStroke..strokeWidth = 1.9);
    }
    // Green moss tuft on top-right edge
    canvas.drawOval(Rect.fromCenter(center: const Offset(115, -34), width: 28, height: 14), Paint()..color = mossBright);
    canvas.drawOval(Rect.fromCenter(center: const Offset(115, -34), width: 28, height: 14), _inkStroke..strokeWidth = 1.6);
    canvas.restore();
  }

  /// Draws a detailed wooden crate with plank seams & diagonal brace (Reference 1).
  static void drawWoodenCrate(Canvas canvas, Rect rect) {
    final rr = RRect.fromRectAndRadius(rect, const Radius.circular(3));
    canvas.drawRRect(rr, Paint()..color = woodLight);
    // Inner recessed panel
    final inner = rect.deflate(5);
    canvas.drawRect(inner, Paint()..color = woodDark);
    // Diagonal wooden brace
    canvas.drawLine(
      inner.bottomLeft,
      inner.topRight,
      Paint()
        ..color = woodLight
        ..strokeWidth = 5.5
        ..strokeCap = StrokeCap.butt,
    );
    canvas.drawRect(inner, _inkStroke..strokeWidth = 1.6);
    canvas.drawRRect(rr, _inkStroke..strokeWidth = 2.2);
  }

  /// Draws the rotating 4-arm wooden cross obstacle & tension rope (Reference 2).
  static void drawRotatingCross(Canvas canvas, Offset center, double armLength, double thickness, double angle) {
    canvas.save();
    canvas.translate(center.dx, center.dy);
    canvas.rotate(angle);
    for (int k = 0; k < 2; k++) {
      canvas.save();
      canvas.rotate(k * math.pi * 0.5);
      final arm = RRect.fromRectAndRadius(
        Rect.fromCenter(center: Offset.zero, width: armLength * 2, height: thickness),
        Radius.circular(thickness * 0.5),
      );
      canvas.drawRRect(
        arm,
        Paint()
          ..shader = const LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [woodLight, woodDark],
          ).createShader(arm.outerRect),
      );
      // Metal end caps
      canvas.drawCircle(Offset(-armLength + thickness * 0.45, 0), thickness * 0.36, Paint()..color = const Color(0xFF9EA7B3));
      canvas.drawCircle(Offset(armLength - thickness * 0.45, 0), thickness * 0.36, Paint()..color = const Color(0xFF9EA7B3));
      canvas.drawRRect(arm, _inkStroke..strokeWidth = 2.1);
      canvas.restore();
    }
    // Center star bolt
    canvas.drawCircle(Offset.zero, 6.5, Paint()..color = const Color(0xFF4A3720));
    canvas.drawCircle(Offset.zero, 6.5, _inkStroke..strokeWidth = 1.6);
    canvas.restore();
  }

  /// Draws a feathered Tiki mask enemy (Reference 1).
  static void drawTikiEnemy(Canvas canvas, Offset center, double size) {
    final outline = _inkStroke..strokeWidth = 2.0;
    // Feathers crown (yellow, orange, red)
    final featherColors = [const Color(0xFFFFCA28), const Color(0xFFFF7043), const Color(0xFFE53935)];
    for (int i = -2; i <= 2; i++) {
      canvas.save();
      canvas.translate(center.dx, center.dy - size * 0.2);
      canvas.rotate(i * 0.35);
      final f = RRect.fromRectAndRadius(
        Rect.fromCenter(center: Offset(0, -size * 0.44), width: 8, height: 18),
        const Radius.circular(4),
      );
      canvas.drawRRect(f, Paint()..color = featherColors[i.abs() % featherColors.length]);
      canvas.drawRRect(f, outline..strokeWidth = 1.4);
      canvas.restore();
    }
    // Carved wooden mask face
    final mask = RRect.fromRectAndRadius(
      Rect.fromCenter(center: center, width: size * 0.88, height: size),
      const Radius.circular(6),
    );
    canvas.drawRRect(mask, Paint()..color = const Color(0xFF7B502C));
    canvas.drawRRect(mask, outline);
    // Glowing angry eyes & frowning teeth
    canvas.drawCircle(center + Offset(-size * 0.18, -size * 0.10), 4.0, Paint()..color = const Color(0xFFFFEB3B));
    canvas.drawCircle(center + Offset(size * 0.18, -size * 0.10), 4.0, Paint()..color = const Color(0xFFFFEB3B));
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromCenter(center: center + Offset(0, size * 0.22), width: size * 0.52, height: 7),
        const Radius.circular(2),
      ),
      Paint()..color = const Color(0xFFE0C89A),
    );
  }
}
