import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'tug_characters_painter.dart';
import 'tug_of_war_logic.dart';

/// Renders the wooden outdoor arena deck, railings, team crown banners,
/// thick braided rope with central knot, dust effects, and all 6 articulated
/// cartoon characters participating in the tug-of-war.
class TugArenaPainter extends CustomPainter {
  final double normalized; // [-1.0, 1.0]
  final int p1Taps;
  final int p2Taps;
  final bool p1Pressed;
  final bool p2Pressed;
  final bool p1PowerActive;
  final bool p2PowerActive;
  final TugPhase phase;
  final int winner;
  final double ambient; // [0.0, 1.0]
  final double ropeShake; // -1, 0, +1
  final bool p1Stumbling;
  final bool p2Stumbling;

  const TugArenaPainter({
    required this.normalized,
    required this.p1Taps,
    required this.p2Taps,
    required this.p1Pressed,
    required this.p2Pressed,
    required this.p1PowerActive,
    required this.p2PowerActive,
    required this.phase,
    required this.winner,
    required this.ambient,
    required this.ropeShake,
    required this.p1Stumbling,
    required this.p2Stumbling,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final deckTopY = h * 0.36;

    // 1. Arena wooden railings, posts & hanging team banners
    _drawRailingsAndBanners(canvas, w, deckTopY);

    // 2. Wooden plank deck with perspective, team zones & white center line
    _drawWoodenDeck(canvas, w, h, deckTopY);

    // 3. Formation geometry & responsive character scaling
    final charScale = math.min(w / 380.0, h / 270.0).clamp(0.62, 1.32);
    final shiftX = normalized * (w * 0.13);
    final groundY = deckTopY + (h - deckTopY) * 0.44;
    final ropeY = groundY - 38.0 * charScale + ropeShake * 2.2;
    final centerX = w * 0.5 + shiftX;

    // Character X positions (3 Red on left, 3 Blue on right)
    final spacing = 46.0 * charScale;
    final innerGap = 52.0 * charScale;

    final redFrontX = centerX - innerGap;
    final redMidX = redFrontX - spacing;
    final redBackX = redMidX - spacing;

    final blueFrontX = centerX + innerGap;
    final blueMidX = blueFrontX + spacing;
    final blueBackX = blueMidX + spacing;

    // 4. Determine moods & animation parameters
    final p1Mood = _moodFor(
      team: 1,
      pressed: p1Pressed,
      stumbling: p1Stumbling,
      power: p1PowerActive,
    );
    final p2Mood = _moodFor(
      team: 2,
      pressed: p2Pressed,
      stumbling: p2Stumbling,
      power: p2PowerActive,
    );

    final p1Lean = (0.35 + (p1Pressed ? 0.45 : 0.0) + (p1PowerActive ? 0.25 : 0.0) - normalized * 0.2).clamp(0.0, 1.0);
    final p2Lean = (0.35 + (p2Pressed ? 0.45 : 0.0) + (p2PowerActive ? 0.25 : 0.0) + normalized * 0.2).clamp(0.0, 1.0);

    final p1Stride = p1Taps * 0.9 + ambient * math.pi;
    final p2Stride = p2Taps * 0.9 + ambient * math.pi;

    final p1Bounce = phase == TugPhase.finished && winner == 1
        ? (math.sin(ambient * math.pi * 2).abs() * 14.0 * charScale)
        : (p1Pressed ? 2.5 * charScale : 0.0);
    final p2Bounce = phase == TugPhase.finished && winner == 2
        ? (math.sin(ambient * math.pi * 2).abs() * 14.0 * charScale)
        : (p2Pressed ? 2.5 * charScale : 0.0);

    // 5. Dust puffs near planted feet
    if (phase == TugPhase.playing) {
      if (p1Pressed || p1Stumbling) {
        _drawDustPuffs(canvas, [redBackX, redMidX, redFrontX], groundY, -1, charScale, ambient);
      }
      if (p2Pressed || p2Stumbling) {
        _drawDustPuffs(canvas, [blueFrontX, blueMidX, blueBackX], groundY, 1, charScale, ambient);
      }
    }

    // 6. Draw back-layer rope segments & characters
    // Draw the braided rope first so characters' front arms naturally wrap OVER it,
    // and back arms reach behind it.
    _drawBraidedRope(canvas, w, ropeY, centerX, charScale);

    // Red Team (back -> front)
    _drawScaledChar(canvas, TugCharacterId.redBack, redBackX, groundY, redBackX + 18 * charScale, ropeY, p1Lean, p1Stride, p1Mood, p1Bounce, charScale);
    _drawScaledChar(canvas, TugCharacterId.redMid, redMidX, groundY + 3 * charScale, redMidX + 16 * charScale, ropeY, p1Lean * 0.95, p1Stride + 0.8, p1Mood, p1Bounce, charScale);
    _drawScaledChar(canvas, TugCharacterId.redFront, redFrontX, groundY + 5 * charScale, redFrontX + 18 * charScale, ropeY, p1Lean * 1.05, p1Stride + 1.6, p1Mood, p1Bounce, charScale);

    // Blue Team (back -> front)
    _drawScaledChar(canvas, TugCharacterId.blueBack, blueBackX, groundY, blueBackX - 18 * charScale, ropeY, p2Lean, p2Stride, p2Mood, p2Bounce, charScale);
    _drawScaledChar(canvas, TugCharacterId.blueMid, blueMidX, groundY + 3 * charScale, blueMidX - 16 * charScale, ropeY, p2Lean * 0.95, p2Stride + 0.8, p2Mood, p2Bounce, charScale);
    _drawScaledChar(canvas, TugCharacterId.blueFront, blueFrontX, groundY + 5 * charScale, blueFrontX - 18 * charScale, ropeY, p2Lean * 1.05, p2Stride + 1.6, p2Mood, p2Bounce, charScale);

    // 7. Prominent center knot on top of rope
    _drawCenterKnot(canvas, centerX, ropeY, charScale);
  }

  void _drawScaledChar(
    Canvas canvas,
    TugCharacterId id,
    double footX,
    double groundY,
    double gripX,
    double ropeY,
    double lean,
    double stride,
    TugCharacterMood mood,
    double bounce,
    double scale,
  ) {
    canvas.save();
    canvas.translate(footX, groundY);
    canvas.scale(scale, scale);
    drawTugCharacter(
      canvas: canvas,
      id: id,
      footX: 0,
      groundY: 0,
      gripX: (gripX - footX) / scale,
      ropeY: (ropeY - groundY) / scale,
      leanFactor: lean,
      stridePhase: stride,
      mood: mood,
      bounceOffset: bounce / scale,
    );
    canvas.restore();
  }

  TugCharacterMood _moodFor({
    required int team,
    required bool pressed,
    required bool stumbling,
    required bool power,
  }) {
    if (phase == TugPhase.finished) {
      return winner == team ? TugCharacterMood.celebrating : TugCharacterMood.disappointed;
    }
    if (phase == TugPhase.countdown) {
      return TugCharacterMood.ready;
    }
    if (stumbling) return TugCharacterMood.stumble;
    if (power || pressed) return TugCharacterMood.straining;
    return TugCharacterMood.pulling;
  }

  void _drawRailingsAndBanners(Canvas canvas, double w, double deckTopY) {
    final postPaint = Paint()
      ..shader = const LinearGradient(
        begin: Alignment.centerLeft,
        end: Alignment.centerRight,
        colors: [Color(0xFF7D4822), Color(0xFFA86434), Color(0xFF633616)],
      ).createShader(Rect.fromLTWH(0, deckTopY - 90, w, 90));
    final outline = Paint()
      ..color = const Color(0xFF3A1D0B)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.0;

    // Left & right arena corner posts
    for (final px in [16.0, w - 28.0]) {
      final post = RRect.fromRectAndRadius(
        Rect.fromLTWH(px, deckTopY - 88, 14, 94),
        const Radius.circular(4),
      );
      canvas.drawRRect(post, postPaint);
      canvas.drawRRect(post, outline);
      // Post cap
      final cap = RRect.fromRectAndRadius(
        Rect.fromLTWH(px - 3, deckTopY - 92, 20, 8),
        const Radius.circular(3),
      );
      canvas.drawRRect(cap, postPaint);
      canvas.drawRRect(cap, outline);
    }

    // Diagonal decorative rope railings
    final railPaint = Paint()
      ..color = const Color(0xFFC48C46)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 5.0
      ..strokeCap = StrokeCap.round;
    canvas.drawLine(Offset(28, deckTopY - 70), Offset(w * 0.28, deckTopY - 92), railPaint);
    canvas.drawLine(Offset(w - 26, deckTopY - 70), Offset(w * 0.72, deckTopY - 92), railPaint);

    // Hanging Red & Blue Crown Banners
    _drawCrownBanner(canvas, Offset(w * 0.19, deckTopY - 82), const Color(0xFFE52832), const Color(0xFFB3121B));
    _drawCrownBanner(canvas, Offset(w * 0.81, deckTopY - 82), const Color(0xFF1F7AE8), const Color(0xFF0E4AB0));
  }

  void _drawCrownBanner(Canvas canvas, Offset topCenter, Color light, Color dark) {
    final bw = 34.0;
    final bh = 46.0;
    final path = Path()
      ..moveTo(topCenter.dx - bw / 2, topCenter.dy)
      ..lineTo(topCenter.dx + bw / 2, topCenter.dy)
      ..lineTo(topCenter.dx + bw / 2, topCenter.dy + bh)
      ..lineTo(topCenter.dx, topCenter.dy + bh - 10)
      ..lineTo(topCenter.dx - bw / 2, topCenter.dy + bh)
      ..close();
    canvas.drawPath(
      path,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [light, dark],
        ).createShader(path.getBounds()),
    );
    canvas.drawPath(
      path,
      Paint()
        ..color = Colors.white.withValues(alpha: 0.75)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.6,
    );

    // White crown silhouette inside banner
    final cx = topCenter.dx;
    final cy = topCenter.dy + 20;
    final crown = Path()
      ..moveTo(cx - 9, cy + 5)
      ..lineTo(cx - 10, cy - 4)
      ..lineTo(cx - 4, cy + 1)
      ..lineTo(cx, cy - 6)
      ..lineTo(cx + 4, cy + 1)
      ..lineTo(cx + 10, cy - 4)
      ..lineTo(cx + 9, cy + 5)
      ..close();
    canvas.drawPath(crown, Paint()..color = Colors.white.withValues(alpha: 0.92));
  }

  void _drawWoodenDeck(Canvas canvas, double w, double h, double deckTopY) {
    // Deck base gradient
    final deckRect = Rect.fromLTWH(0, deckTopY, w, h - deckTopY);
    canvas.drawRect(
      deckRect,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xFFC98042), Color(0xFFB1672E), Color(0xFF8C4C1E)],
        ).createShader(deckRect),
    );

    // Top deck wooden trim rail
    canvas.drawRect(
      Rect.fromLTWH(0, deckTopY, w, 7),
      Paint()..color = const Color(0xFF6B3915),
    );

    // Perspective plank lines converging slightly toward top-center
    final seamPaint = Paint()
      ..color = const Color(0xFF5D2F10).withValues(alpha: 0.42)
      ..strokeWidth = 1.6;
    const cols = 12;
    for (int i = 1; i < cols; i++) {
      final t = i / cols;
      final topX = w * 0.5 + (t - 0.5) * w * 0.78;
      final botX = t * w;
      canvas.drawLine(Offset(topX, deckTopY + 7), Offset(botX, h), seamPaint);
    }

    // Horizontal plank seams
    for (final frac in [0.28, 0.58, 0.85]) {
      final y = deckTopY + (h - deckTopY) * frac;
      canvas.drawLine(Offset(0, y), Offset(w, y), seamPaint);
    }

    // Painted Red (left) & Blue (right) team court markings
    final redZone = Path()
      ..moveTo(w * 0.08, deckTopY + 14)
      ..lineTo(w * 0.28, deckTopY + 14)
      ..lineTo(w * 0.22, h - 8)
      ..lineTo(w * 0.02, h - 8)
      ..close();
    canvas.drawPath(redZone, Paint()..color = const Color(0xFFE52832).withValues(alpha: 0.22));

    final blueZone = Path()
      ..moveTo(w * 0.72, deckTopY + 14)
      ..lineTo(w * 0.92, deckTopY + 14)
      ..lineTo(w * 0.98, h - 8)
      ..lineTo(w * 0.78, h - 8)
      ..close();
    canvas.drawPath(blueZone, Paint()..color = const Color(0xFF1F7AE8).withValues(alpha: 0.22));

    // Bright white central boundary line
    final midLine = Path()
      ..moveTo(w * 0.5 - 3, deckTopY + 7)
      ..lineTo(w * 0.5 + 3, deckTopY + 7)
      ..lineTo(w * 0.5 + 7, h)
      ..lineTo(w * 0.5 - 7, h)
      ..close();
    canvas.drawPath(midLine, Paint()..color = Colors.white.withValues(alpha: 0.92));
  }

  void _drawBraidedRope(Canvas canvas, double w, double ropeY, double centerX, double scale) {
    final thickness = 9.0 * scale;
    // Rope drop shadow
    canvas.drawLine(
      Offset(0, ropeY + 3.5 * scale),
      Offset(w, ropeY + 3.5 * scale),
      Paint()
        ..color = Colors.black.withValues(alpha: 0.30)
        ..strokeWidth = thickness + 2,
    );
    // Dark outline
    canvas.drawLine(
      Offset(0, ropeY),
      Offset(w, ropeY),
      Paint()
        ..color = const Color(0xFF3E240E)
        ..strokeWidth = thickness + 3.2,
    );
    // Warm hemp base
    canvas.drawLine(
      Offset(0, ropeY),
      Offset(w, ropeY),
      Paint()
        ..color = const Color(0xFFD69F54)
        ..strokeWidth = thickness,
    );
    // Braided diagonal highlights
    final twistPaint = Paint()
      ..color = const Color(0xFFF3CC86)
      ..strokeWidth = 2.4 * scale
      ..strokeCap = StrokeCap.round;
    final step = 11.0 * scale;
    for (double x = -step; x < w + step; x += step) {
      canvas.drawLine(
        Offset(x, ropeY - thickness * 0.35),
        Offset(x + step * 0.55, ropeY + thickness * 0.35),
        twistPaint,
      );
    }
  }

  void _drawCenterKnot(Canvas canvas, double centerX, double ropeY, double scale) {
    final kr = 12.5 * scale;
    // Red/Gold/Rope prominent knot
    canvas.drawOval(
      Rect.fromCenter(center: Offset(centerX, ropeY), width: kr * 2.2, height: kr * 1.55),
      Paint()..color = const Color(0xFF8C551E),
    );
    for (final dx in [-5.5 * scale, 0.0, 5.5 * scale]) {
      canvas.drawOval(
        Rect.fromCenter(center: Offset(centerX + dx, ropeY), width: 7.5 * scale, height: kr * 1.55),
        Paint()..color = const Color(0xFFDAA458),
      );
      canvas.drawOval(
        Rect.fromCenter(center: Offset(centerX + dx, ropeY), width: 7.5 * scale, height: kr * 1.55),
        Paint()
          ..color = const Color(0xFF3E240E)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.6 * scale,
      );
    }
  }

  void _drawDustPuffs(
    Canvas canvas,
    List<double> footXs,
    double groundY,
    double dir,
    double scale,
    double ambient,
  ) {
    final dustPaint = Paint()..color = const Color(0xFFF5E6C8).withValues(alpha: 0.45);
    for (int i = 0; i < footXs.length; i++) {
      final phaseOffset = (ambient + i * 0.33) % 1.0;
      final px = footXs[i] + dir * (14 + phaseOffset * 12) * scale;
      final py = groundY - (3 + phaseOffset * 8) * scale;
      final r = (5.5 - phaseOffset * 2.5) * scale;
      canvas.drawCircle(Offset(px, py), r, dustPaint);
    }
  }

  @override
  bool shouldRepaint(covariant TugArenaPainter oldDelegate) {
    return oldDelegate.normalized != normalized ||
        oldDelegate.p1Taps != p1Taps ||
        oldDelegate.p2Taps != p2Taps ||
        oldDelegate.p1Pressed != p1Pressed ||
        oldDelegate.p2Pressed != p2Pressed ||
        oldDelegate.p1PowerActive != p1PowerActive ||
        oldDelegate.p2PowerActive != p2PowerActive ||
        oldDelegate.phase != phase ||
        oldDelegate.winner != winner ||
        oldDelegate.ambient != ambient ||
        oldDelegate.ropeShake != ropeShake ||
        oldDelegate.p1Stumbling != p1Stumbling ||
        oldDelegate.p2Stumbling != p2Stumbling;
  }
}
