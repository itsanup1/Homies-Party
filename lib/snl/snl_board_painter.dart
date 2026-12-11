import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'snl_colors.dart';
import 'snl_config.dart';

/// Converts a cell number (1–100) to a row,col on the 10×10 board.
/// Row 0 = top (cells 91–100), row 9 = bottom (cells 1–10).
/// Even board rows go left→right, odd board rows go right→left (zigzag).
Offset snlCellToOffset(int cell) {
  final zeroIdx = (cell - 1).clamp(0, 99);
  final boardRow = zeroIdx ~/ 10; // 0 = bottom row, 9 = top row
  final col = zeroIdx % 10;
  final displayRow = 9 - boardRow;
  final displayCol = boardRow.isEven ? col : 9 - col;
  return Offset(displayCol.toDouble(), displayRow.toDouble());
}

/// Center point of [cell] (1–100) in board pixel coordinates.
Offset snlCellCenter(int cell, double cellW, double cellH) {
  final pos = snlCellToOffset(cell);
  return Offset(
    pos.dx * cellW + cellW * 0.5,
    pos.dy * cellH + cellH * 0.5,
  );
}

/// Evaluates a point along the ladder from [bottom] to [top] at `t` ∈ [0, 1].
Offset snlLadderPoint(
  int bottom,
  int top,
  double t,
  double cellW,
  double cellH,
) {
  final b = snlCellCenter(bottom, cellW, cellH);
  final topCenter = snlCellCenter(top, cellW, cellH);
  return Offset.lerp(b, topCenter, t.clamp(0.0, 1.0))!;
}

/// Evaluates a point along the illustrated snake curve from [head] (t=0)
/// to [tail] (t=1) in pixel coordinates. Shared between [SnlBoardPainter]
/// and token slide animations so tokens glide along the exact snake body.
Offset snlSnakePoint(
  int head,
  int tail,
  double t,
  double cellW,
  double cellH,
) {
  final clampedT = t.clamp(0.0, 1.0);
  final h = snlCellCenter(head, cellW, cellH);
  final tailPt = snlCellCenter(tail, cellW, cellH);

  final dx = tailPt.dx - h.dx;
  final dy = tailPt.dy - h.dy;
  final len = math.sqrt(dx * dx + dy * dy);
  if (len < 1) return h;

  final perpX = -dy / len;
  final perpY = dx / len;

  // Deterministic snake geometry based on head cell so each snake has
  // distinct organic wave count, amplitude, and phase.
  final keys = SnlConfig.snakes.keys.toList();
  final idx = keys.indexOf(head);
  final sign = idx.isEven ? 1.0 : -1.0;
  final rowSpan = (len / cellH).clamp(1.0, 9.0);
  final cycles = rowSpan > 4.2 ? 2.5 : (rowSpan > 2.4 ? 2.0 : 1.5);
  final amp = math.min(cellW * 0.42, len * 0.13) * sign;

  // Smooth envelope fades wave amplitude near head and tail tip.
  final envelope = math.sin(clampedT * math.pi);
  final wave = math.sin(clampedT * math.pi * cycles) * amp * (0.35 + 0.65 * envelope);

  return Offset(
    h.dx + dx * clampedT + perpX * wave,
    h.dy + dy * clampedT + perpY * wave,
  );
}

/// CustomPainter that draws a handcrafted 10×10 Snakes & Ladders board
/// with warm alternating tiles, row-flow cues, wooden ladders, and
/// individually styled illustrated snakes.
class SnlBoardPainter extends CustomPainter {
  const SnlBoardPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final cellW = size.width / 10;
    final cellH = size.height / 10;

    _drawCells(canvas, cellW, cellH);
    _drawLadders(canvas, cellW, cellH);
    _drawSnakes(canvas, cellW, cellH);
    _drawCellNumbers(canvas, cellW, cellH);
  }

  void _drawCells(Canvas canvas, double cellW, double cellH) {
    final lightPaint = Paint()..color = SnlColors.boardLight;
    final darkPaint = Paint()..color = SnlColors.boardDark;
    final topHighlightPaint = Paint()
      ..color = Colors.white.withValues(alpha: 0.45)
      ..strokeWidth = 1.0;
    final borderPaint = Paint()
      ..color = SnlColors.boardGridLine
      ..style = PaintingStyle.stroke
      ..strokeWidth = 0.7;

    for (int row = 0; row < 10; row++) {
      for (int col = 0; col < 10; col++) {
        final rect = Rect.fromLTWH(col * cellW, row * cellH, cellW, cellH);
        final isLight = (row + col).isEven;
        canvas.drawRect(rect, isLight ? lightPaint : darkPaint);

        final boardRow = 9 - row; // 0 = bottom
        final cellNum = boardRow.isEven
            ? boardRow * 10 + col + 1
            : boardRow * 10 + (9 - col) + 1;

        if (cellNum == 100) {
          canvas.drawRect(
            rect,
            Paint()..color = SnlColors.finishTileTint.withValues(alpha: 0.78),
          );
          _drawCrownEmblem(canvas, rect);
        } else if (cellNum == 1) {
          canvas.drawRect(
            rect,
            Paint()..color = SnlColors.startTileTint.withValues(alpha: 0.8),
          );
          _drawStartEmblem(canvas, rect);
        } else if (SnlConfig.isSnakeHead(cellNum)) {
          canvas.drawRect(
            rect,
            Paint()..color = const Color(0xFFFEE2E2).withValues(alpha: 0.45),
          );
        } else if (SnlConfig.isLadderBottom(cellNum)) {
          canvas.drawRect(
            rect,
            Paint()..color = const Color(0xFFD1FAE5).withValues(alpha: 0.45),
          );
        }

        // Subtle inner top bevel
        canvas.drawLine(rect.topLeft, rect.topRight, topHighlightPaint);
        canvas.drawRect(rect, borderPaint);

        // Subtle zigzag direction arrows on row turn cells (10, 20, ..., 90)
        // and row start cells (1, 11, 21, ..., 91)
        if (cellNum < 100 && cellNum % 10 == 0) {
          _drawTurnChevron(canvas, rect, isUp: true);
        } else if (cellNum > 1 && cellNum % 10 == 1) {
          _drawTurnChevron(
            canvas,
            rect,
            isUp: false,
            pointRight: boardRow.isEven,
          );
        }
      }
    }
  }

  void _drawTurnChevron(
    Canvas canvas,
    Rect rect, {
    required bool isUp,
    bool pointRight = true,
  }) {
    final paint = Paint()
      ..color = SnlColors.cellNumberLight.withValues(alpha: 0.35)
      ..style = PaintingStyle.stroke
      ..strokeWidth = rect.width * 0.055
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    final s = rect.width * 0.13;
    final path = Path();
    if (isUp) {
      final cx = rect.right - rect.width * 0.22;
      final cy = rect.top + rect.height * 0.22;
      path
        ..moveTo(cx - s * 0.65, cy + s * 0.35)
        ..lineTo(cx, cy - s * 0.35)
        ..lineTo(cx + s * 0.65, cy + s * 0.35);
    } else {
      final cx = rect.right - rect.width * 0.22;
      final cy = rect.bottom - rect.height * 0.22;
      final dir = pointRight ? 1.0 : -1.0;
      path
        ..moveTo(cx - dir * s * 0.35, cy - s * 0.55)
        ..lineTo(cx + dir * s * 0.35, cy)
        ..lineTo(cx - dir * s * 0.35, cy + s * 0.55);
    }
    canvas.drawPath(path, paint);
  }

  void _drawStartEmblem(Canvas canvas, Rect rect) {
    final tp = TextPainter(
      text: TextSpan(
        text: 'START',
        style: TextStyle(
          color: SnlColors.startTileAccent,
          fontSize: rect.width * 0.16,
          fontWeight: FontWeight.w900,
          letterSpacing: 0.4,
          height: 1,
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    tp.paint(
      canvas,
      Offset(
        rect.center.dx - tp.width / 2,
        rect.bottom - tp.height - rect.height * 0.12,
      ),
    );
  }

  void _drawCrownEmblem(Canvas canvas, Rect rect) {
    final cx = rect.center.dx;
    final cy = rect.center.dy + rect.height * 0.14;
    final w = rect.width * 0.50;
    final h = rect.height * 0.34;

    final path = Path()
      ..moveTo(cx - w * 0.46, cy + h * 0.4)
      ..lineTo(cx - w * 0.52, cy - h * 0.35)
      ..lineTo(cx - w * 0.20, cy + h * 0.05)
      ..lineTo(cx, cy - h * 0.48)
      ..lineTo(cx + w * 0.20, cy + h * 0.05)
      ..lineTo(cx + w * 0.52, cy - h * 0.35)
      ..lineTo(cx + w * 0.46, cy + h * 0.4)
      ..close();

    canvas.drawPath(
      path,
      Paint()..color = const Color(0xFFF59E0B),
    );
    canvas.drawPath(
      path,
      Paint()
        ..color = const Color(0xFF92400E)
        ..style = PaintingStyle.stroke
        ..strokeWidth = rect.width * 0.045
        ..strokeJoin = StrokeJoin.round,
    );
  }

  void _drawCellNumbers(Canvas canvas, double cellW, double cellH) {
    for (int row = 0; row < 10; row++) {
      for (int col = 0; col < 10; col++) {
        final rect = Rect.fromLTWH(col * cellW, row * cellH, cellW, cellH);
        final boardRow = 9 - row;
        final cellNum = boardRow.isEven
            ? boardRow * 10 + col + 1
            : boardRow * 10 + (9 - col) + 1;
        _drawCellNumber(canvas, cellNum, rect);
      }
    }
  }

  void _drawCellNumber(Canvas canvas, int num, Rect rect) {
    final isSnakeH = SnlConfig.isSnakeHead(num);
    final isLadderB = SnlConfig.isLadderBottom(num);
    final isSpecial = num == 1 || num == 100;

    final textColor = num == 100
        ? const Color(0xFF92400E)
        : num == 1
            ? SnlColors.startTileAccent
            : isSnakeH
                ? const Color(0xFFB91C1C)
                : isLadderB
                    ? const Color(0xFF047857)
                    : SnlColors.cellNumberDark;

    final fontSize = isSpecial ? rect.width * 0.24 : rect.width * 0.23;
    final weight =
        (isSnakeH || isLadderB || isSpecial) ? FontWeight.w800 : FontWeight.w600;

    final pos = Offset(
      rect.left + rect.width * 0.09,
      rect.top + rect.height * 0.07,
    );

    // Subtle warm halo behind number so numbers stay legible over snake/ladder art
    final haloTp = TextPainter(
      text: TextSpan(
        text: '$num',
        style: TextStyle(
          fontSize: fontSize,
          fontWeight: weight,
          height: 1,
          foreground: Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = rect.width * 0.07
            ..strokeJoin = StrokeJoin.round
            ..color = SnlColors.boardLight.withValues(alpha: 0.88),
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    haloTp.paint(canvas, pos);

    final tp = TextPainter(
      text: TextSpan(
        text: '$num',
        style: TextStyle(
          color: textColor,
          fontSize: fontSize,
          fontWeight: weight,
          height: 1,
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    tp.paint(canvas, pos);
  }

  void _drawLadders(Canvas canvas, double cellW, double cellH) {
    for (final entry in SnlConfig.ladders.entries) {
      _drawLadder(canvas, entry.key, entry.value, cellW, cellH);
    }
  }

  void _drawLadder(
    Canvas canvas,
    int bottom,
    int top,
    double cellW,
    double cellH,
  ) {
    final bCenter = snlCellCenter(bottom, cellW, cellH);
    final tCenter = snlCellCenter(top, cellW, cellH);

    final dx = tCenter.dx - bCenter.dx;
    final dy = tCenter.dy - bCenter.dy;
    final len = math.sqrt(dx * dx + dy * dy);
    if (len < 1) return;

    final perpX = -dy / len;
    final perpY = dx / len;
    final halfWidth = cellW * 0.16;

    final rail1Start =
        Offset(bCenter.dx + perpX * halfWidth, bCenter.dy + perpY * halfWidth);
    final rail1End =
        Offset(tCenter.dx + perpX * halfWidth, tCenter.dy + perpY * halfWidth);
    final rail2Start =
        Offset(bCenter.dx - perpX * halfWidth, bCenter.dy - perpY * halfWidth);
    final rail2End =
        Offset(tCenter.dx - perpX * halfWidth, tCenter.dy - perpY * halfWidth);

    // 1. Drop shadow
    final shadowOffset = Offset(cellW * 0.04, cellH * 0.06);
    final shadowPaint = Paint()
      ..color = Colors.black.withValues(alpha: 0.22)
      ..strokeWidth = cellW * 0.105
      ..strokeCap = StrokeCap.round
      ..style = PaintingStyle.stroke;

    // 2. Rungs proportional to ladder length
    final rungSpacing = cellW * 0.42;
    final rungCount = (len / rungSpacing).round().clamp(3, 14);

    for (int i = 1; i <= rungCount; i++) {
      final t = i / (rungCount + 1);
      final rx = bCenter.dx + dx * t;
      final ry = bCenter.dy + dy * t;
      final rA = Offset(rx + perpX * halfWidth, ry + perpY * halfWidth);
      final rB = Offset(rx - perpX * halfWidth, ry - perpY * halfWidth);
      canvas.drawLine(rA + shadowOffset, rB + shadowOffset, shadowPaint);
    }
    canvas.drawLine(rail1Start + shadowOffset, rail1End + shadowOffset, shadowPaint);
    canvas.drawLine(rail2Start + shadowOffset, rail2End + shadowOffset, shadowPaint);

    // Rungs (outline + wood fill + highlight)
    final rungOutline = Paint()
      ..color = const Color(0xFF4A2208)
      ..strokeWidth = cellW * 0.088
      ..strokeCap = StrokeCap.butt
      ..style = PaintingStyle.stroke;
    final rungFill = Paint()
      ..color = SnlColors.ladderRung
      ..strokeWidth = cellW * 0.058
      ..strokeCap = StrokeCap.butt
      ..style = PaintingStyle.stroke;
    final rungHighlight = Paint()
      ..color = SnlColors.ladderAccent.withValues(alpha: 0.65)
      ..strokeWidth = cellW * 0.02
      ..strokeCap = StrokeCap.butt
      ..style = PaintingStyle.stroke;

    for (int i = 1; i <= rungCount; i++) {
      final t = i / (rungCount + 1);
      final rx = bCenter.dx + dx * t;
      final ry = bCenter.dy + dy * t;
      final rA = Offset(rx + perpX * halfWidth, ry + perpY * halfWidth);
      final rB = Offset(rx - perpX * halfWidth, ry - perpY * halfWidth);
      canvas.drawLine(rA, rB, rungOutline);
      canvas.drawLine(rA, rB, rungFill);
      canvas.drawLine(
        rA.translate(0, -cellH * 0.012),
        rB.translate(0, -cellH * 0.012),
        rungHighlight,
      );
    }

    // Side rails (dark walnut border + warm teak fill + highlight)
    final railOutline = Paint()
      ..color = const Color(0xFF4A2208)
      ..strokeWidth = cellW * 0.105
      ..strokeCap = StrokeCap.round
      ..style = PaintingStyle.stroke;
    final railFill = Paint()
      ..color = SnlColors.ladderSide
      ..strokeWidth = cellW * 0.072
      ..strokeCap = StrokeCap.round
      ..style = PaintingStyle.stroke;
    final railHighlight = Paint()
      ..color = SnlColors.ladderAccent.withValues(alpha: 0.72)
      ..strokeWidth = cellW * 0.022
      ..strokeCap = StrokeCap.round
      ..style = PaintingStyle.stroke;

    for (final pair in [
      (rail1Start, rail1End),
      (rail2Start, rail2End),
    ]) {
      canvas.drawLine(pair.$1, pair.$2, railOutline);
      canvas.drawLine(pair.$1, pair.$2, railFill);
      canvas.drawLine(
        pair.$1.translate(-cellW * 0.012, -cellH * 0.012),
        pair.$2.translate(-cellW * 0.012, -cellH * 0.012),
        railHighlight,
      );
    }
  }

  void _drawSnakes(Canvas canvas, double cellW, double cellH) {
    final entries = SnlConfig.snakes.entries.toList();
    for (int i = 0; i < entries.length; i++) {
      final palette = SnlColors.snakePalettes[i % SnlColors.snakePalettes.length];
      _drawSnake(
        canvas,
        entries[i].key,
        entries[i].value,
        cellW,
        cellH,
        palette,
      );
    }
  }

  void _drawSnake(
    Canvas canvas,
    int head,
    int tail,
    double cellW,
    double cellH,
    SnlSnakePalette palette,
  ) {
    const steps = 28;
    final pts = <Offset>[
      for (int i = 0; i <= steps; i++)
        snlSnakePoint(head, tail, i / steps, cellW, cellH),
    ];
    if (pts.length < 2) return;

    // 1. Soft shadow under entire tapered snake
    final shadowShift = Offset(cellW * 0.04, cellH * 0.06);
    for (int i = 0; i < pts.length - 1; i++) {
      final t = i / steps;
      final r = _snakeRadius(t, cellW);
      canvas.drawLine(
        pts[i] + shadowShift,
        pts[i + 1] + shadowShift,
        Paint()
          ..color = Colors.black.withValues(alpha: 0.22)
          ..strokeWidth = r * 2.15
          ..strokeCap = StrokeCap.round,
      );
    }

    // 2. Dark outline pass
    for (int i = 0; i < pts.length - 1; i++) {
      final t = i / steps;
      final r = _snakeRadius(t, cellW);
      canvas.drawLine(
        pts[i],
        pts[i + 1],
        Paint()
          ..color = palette.outline
          ..strokeWidth = r * 2.2
          ..strokeCap = StrokeCap.round,
      );
    }

    // 3. Body fill pass
    for (int i = 0; i < pts.length - 1; i++) {
      final t = i / steps;
      final r = _snakeRadius(t, cellW);
      canvas.drawLine(
        pts[i],
        pts[i + 1],
        Paint()
          ..color = palette.body
          ..strokeWidth = r * 1.65
          ..strokeCap = StrokeCap.round,
      );
    }

    // 4. Dorsal pattern spots / bands along spine
    for (int i = 3; i < pts.length - 3; i += 3) {
      final t = i / steps;
      final r = _snakeRadius(t, cellW);
      canvas.drawCircle(
        pts[i],
        r * 0.45,
        Paint()..color = palette.pattern.withValues(alpha: 0.85),
      );
    }

    // 5. Directional viper head oriented away from neck
    final hCenter = pts.first;
    final neck = pts[1];
    final headAngle = math.atan2(hCenter.dy - neck.dy, hCenter.dx - neck.dx);

    canvas.save();
    canvas.translate(hCenter.dx, hCenter.dy);
    canvas.rotate(headAngle);

    final headLen = cellW * 0.25;
    final headW = cellW * 0.20;

    // Forked crimson tongue extending from snout (+x direction)
    final tonguePaint = Paint()
      ..color = const Color(0xFFDC2626)
      ..strokeWidth = cellW * 0.032
      ..strokeCap = StrokeCap.round
      ..style = PaintingStyle.stroke;
    final tonguePath = Path()
      ..moveTo(headLen * 0.72, 0)
      ..lineTo(headLen * 1.18, 0)
      ..lineTo(headLen * 1.36, -headW * 0.22)
      ..moveTo(headLen * 1.18, 0)
      ..lineTo(headLen * 1.36, headW * 0.22);
    canvas.drawPath(tonguePath, tonguePaint);

    // Head shadow
    final headRect = Rect.fromCenter(
      center: Offset(headLen * 0.12, 0),
      width: headLen * 1.75,
      height: headW * 1.65,
    );
    canvas.drawOval(
      headRect.shift(Offset(cellW * 0.03, cellH * 0.05)),
      Paint()..color = Colors.black.withValues(alpha: 0.25),
    );

    // Head fill + ink outline
    canvas.drawOval(headRect, Paint()..color = palette.body);
    canvas.drawOval(
      headRect,
      Paint()
        ..color = palette.outline
        ..style = PaintingStyle.stroke
        ..strokeWidth = cellW * 0.05,
    );

    // Subtle snout highlight
    canvas.drawOval(
      Rect.fromCenter(
        center: Offset(headLen * 0.28, -headW * 0.18),
        width: headLen * 0.65,
        height: headW * 0.35,
      ),
      Paint()..color = palette.belly.withValues(alpha: 0.4),
    );

    // Expressive eyes
    for (final side in [-1.0, 1.0]) {
      final eyeCenter = Offset(headLen * 0.24, side * headW * 0.38);
      canvas.drawCircle(
        eyeCenter,
        cellW * 0.055,
        Paint()..color = Colors.white,
      );
      canvas.drawCircle(
        Offset(eyeCenter.dx + cellW * 0.014, eyeCenter.dy),
        cellW * 0.028,
        Paint()..color = const Color(0xFF111827),
      );
    }

    canvas.restore();
  }

  double _snakeRadius(double t, double cellW) {
    // Smooth taper from thick neck (0.095) down to pointed tail tip (0.02)
    return cellW * (0.095 * (1.0 - 0.78 * t));
  }

  @override
  bool shouldRepaint(covariant SnlBoardPainter oldDelegate) => false;
}
