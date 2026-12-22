import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'tug_characters_painter.dart';

/// Top-left / Top-right team badge matching the reference HUD:
/// character portrait shield, team label, trophy + score, and 3 team orbs.
class TugTeamHudCard extends StatelessWidget {
  final bool isRed;
  final int score;
  final int activeOrbs; // 1..3
  final Key? spriteKey;

  const TugTeamHudCard({
    super.key,
    required this.isRed,
    required this.score,
    this.activeOrbs = 2,
    this.spriteKey,
  });

  @override
  Widget build(BuildContext context) {
    final gradientColors = isRed
        ? const [Color(0xFFC8242C), Color(0xFF7D1118)]
        : const [Color(0xFF1F77E5), Color(0xFF0E4196)];
    final orbColor = isRed ? const Color(0xFFFF3844) : const Color(0xFF2B8AFF);

    final portrait = Container(
      key: spriteKey,
      width: 40,
      height: 40,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: const Color(0xFFF3B73E), width: 2.2),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.45),
            blurRadius: 4,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(8),
        child: CustomPaint(
          painter: _PortraitPainter(isRed: isRed),
        ),
      ),
    );

    final infoColumn = Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment:
          isRed ? CrossAxisAlignment.start : CrossAxisAlignment.end,
      children: [
        Text(
          isRed ? 'RED TEAM' : 'BLUE TEAM',
          style: const TextStyle(
            color: Colors.white,
            fontSize: 10,
            fontWeight: FontWeight.w900,
            letterSpacing: 0.6,
            shadows: [Shadow(color: Colors.black54, offset: Offset(0, 1))],
          ),
        ),
        const SizedBox(height: 2),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
          decoration: BoxDecoration(
            color: Colors.black.withValues(alpha: 0.35),
            borderRadius: BorderRadius.circular(6),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.emoji_events_rounded,
                  color: Color(0xFFFFCA28), size: 13),
              const SizedBox(width: 3),
              Text(
                _formatScore(score),
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 12,
                  fontWeight: FontWeight.w900,
                ),
              ),
            ],
          ),
        ),
      ],
    );

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          padding: const EdgeInsets.all(5),
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: gradientColors,
            ),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: const Color(0xFF474E5E), width: 2.2),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.4),
                blurRadius: 6,
                offset: const Offset(0, 3),
              ),
            ],
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: isRed
                ? [portrait, const SizedBox(width: 6), infoColumn]
                : [infoColumn, const SizedBox(width: 6), portrait],
          ),
        ),
        const SizedBox(height: 4),
        Row(
          mainAxisSize: MainAxisSize.min,
          children: List.generate(3, (i) {
            final lit = i < activeOrbs;
            return Container(
              width: 11,
              height: 11,
              margin: const EdgeInsets.symmetric(horizontal: 2.5),
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: RadialGradient(
                  center: const Alignment(-0.3, -0.3),
                  colors: lit
                      ? [Colors.white, orbColor]
                      : [const Color(0xFF4C515E), const Color(0xFF1D2029)],
                ),
                border: Border.all(color: Colors.black87, width: 1.4),
              ),
            );
          }),
        ),
      ],
    );
  }

  String _formatScore(int s) {
    final str = s.toString();
    if (str.length <= 3) return str;
    return '${str.substring(0, str.length - 3)},${str.substring(str.length - 3)}';
  }
}

class _PortraitPainter extends CustomPainter {
  final bool isRed;
  const _PortraitPainter({required this.isRed});

  @override
  void paint(Canvas canvas, Size size) {
    drawTeamPortrait(canvas, Offset.zero & size, isRed: isRed);
  }

  @override
  bool shouldRepaint(covariant _PortraitPainter oldDelegate) =>
      oldDelegate.isRed != isRed;
}

/// Center wooden/rope-mounted `TUG OF WAR DUEL` title + stopwatch timer pill.
class TugCenterTitleAndTimer extends StatelessWidget {
  final int secondsRemaining;

  const TugCenterTitleAndTimer({
    super.key,
    required this.secondsRemaining,
  });

  @override
  Widget build(BuildContext context) {
    final mm = (secondsRemaining ~/ 60).toString().padLeft(2, '0');
    final ss = (secondsRemaining % 60).toString().padLeft(2, '0');
    final urgent = secondsRemaining <= 5;

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 5),
          decoration: BoxDecoration(
            gradient: const LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [Color(0xFFA86430), Color(0xFF703B16)],
            ),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: const Color(0xFF3E1F0A), width: 2.2),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.45),
                blurRadius: 8,
                offset: const Offset(0, 3),
              ),
            ],
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              RichText(
                text: const TextSpan(
                  style: TextStyle(
                    fontFamily: 'LilitaOne',
                    fontSize: 17,
                    fontWeight: FontWeight.w900,
                    letterSpacing: 0.8,
                    shadows: [
                      Shadow(color: Colors.black87, offset: Offset(0, 2), blurRadius: 2),
                    ],
                  ),
                  children: [
                    TextSpan(text: 'TUG ', style: TextStyle(color: Color(0xFFFF3E42))),
                    TextSpan(text: 'OF ', style: TextStyle(color: Colors.white)),
                    TextSpan(text: 'WAR', style: TextStyle(color: Color(0xFF2D8EFF))),
                  ],
                ),
              ),
              const Text(
                'DUEL',
                style: TextStyle(
                  fontFamily: 'LilitaOne',
                  fontSize: 20,
                  height: 0.95,
                  color: Color(0xFFFFC928),
                  fontWeight: FontWeight.w900,
                  letterSpacing: 1.4,
                  shadows: [
                    Shadow(color: Colors.black87, offset: Offset(0, 2), blurRadius: 2),
                  ],
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 5),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 3),
          decoration: BoxDecoration(
            color: urgent
                ? const Color(0xFFB3141E).withValues(alpha: 0.9)
                : const Color(0xFF1A2233).withValues(alpha: 0.85),
            borderRadius: BorderRadius.circular(999),
            border: Border.all(color: Colors.white.withValues(alpha: 0.65), width: 1.5),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.timer_outlined, color: Colors.white, size: 14),
              const SizedBox(width: 4),
              Text(
                '$mm:$ss',
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 13,
                  fontWeight: FontWeight.w900,
                  letterSpacing: 0.8,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

/// Metallic-framed horizontal Strength Meter with Red/Blue bars, moving golden
/// diamond marker, and animated impact sparks.
class TugStrengthMeter extends StatelessWidget {
  final double normalized; // [-1.0, 1.0]
  final double ambient;

  const TugStrengthMeter({
    super.key,
    required this.normalized,
    required this.ambient,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 2),
          decoration: BoxDecoration(
            color: const Color(0xFF282D38),
            borderRadius: const BorderRadius.vertical(top: Radius.circular(8)),
            border: Border.all(color: const Color(0xFF6B7487), width: 1.4),
          ),
          child: const FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              'STRENGTH METER',
              maxLines: 1,
              style: TextStyle(
                color: Colors.white,
                fontSize: 9.5,
                fontWeight: FontWeight.w900,
                letterSpacing: 0.9,
              ),
            ),
          ),
        ),
        SizedBox(
          height: 32,
          child: CustomPaint(
            painter: _StrengthMeterPainter(
              normalized: normalized,
              ambient: ambient,
            ),
            child: const SizedBox.expand(),
          ),
        ),
      ],
    );
  }
}

class _StrengthMeterPainter extends CustomPainter {
  final double normalized;
  final double ambient;

  const _StrengthMeterPainter({required this.normalized, required this.ambient});

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final outer = RRect.fromRectAndRadius(
      Rect.fromLTWH(0, 2, w, h - 4),
      const Radius.circular(14),
    );
    // Metallic outer frame
    canvas.drawRRect(
      outer,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xFF8892A6), Color(0xFF39404F), Color(0xFF1F242E)],
        ).createShader(outer.outerRect),
    );
    canvas.drawRRect(
      outer,
      Paint()
        ..color = Colors.black87
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.0,
    );

    final innerRect = Rect.fromLTWH(5, 6, w - 10, h - 12);
    final inner = RRect.fromRectAndRadius(innerRect, const Radius.circular(10));
    canvas.save();
    canvas.clipRRect(inner);

    // Marker X in [0.14..0.86] of inner width
    final markerX = innerRect.left +
        innerRect.width * (0.5 + normalized * 0.36).clamp(0.12, 0.88);

    // Red left bar
    canvas.drawRect(
      Rect.fromLTRB(innerRect.left, innerRect.top, markerX, innerRect.bottom),
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xFFFF595E), Color(0xFFD9141C)],
        ).createShader(innerRect),
    );
    // Blue right bar
    canvas.drawRect(
      Rect.fromLTRB(markerX, innerRect.top, innerRect.right, innerRect.bottom),
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xFF3FA0FF), Color(0xFF0E54CC)],
        ).createShader(innerRect),
    );
    // Glossy top highlight strip
    canvas.drawRect(
      Rect.fromLTWH(innerRect.left, innerRect.top, innerRect.width, innerRect.height * 0.35),
      Paint()..color = Colors.white.withValues(alpha: 0.24),
    );
    canvas.restore();

    // Impact sparks & glow around marker
    final center = Offset(markerX, h * 0.5);
    canvas.drawCircle(
      center,
      16 + ambient * 4,
      Paint()
        ..color = Colors.white.withValues(alpha: 0.35)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 8),
    );
    final sparkPaint = Paint()
      ..color = const Color(0xFFFFF3B0)
      ..strokeWidth = 1.6
      ..strokeCap = StrokeCap.round;
    for (int i = 0; i < 6; i++) {
      final a = (i / 6.0) * math.pi * 2 + ambient * 1.4;
      final r1 = 7.0;
      final r2 = 13.0 + (i.isEven ? ambient * 4.0 : 0.0);
      canvas.drawLine(
        center + Offset(math.cos(a) * r1, math.sin(a) * r1),
        center + Offset(math.cos(a) * r2, math.sin(a) * r2),
        sparkPaint,
      );
    }

    // Golden central diamond marker
    final diamond = Path()
      ..moveTo(markerX, 1)
      ..lineTo(markerX + 7, h * 0.5)
      ..lineTo(markerX, h - 1)
      ..lineTo(markerX - 7, h * 0.5)
      ..close();
    canvas.drawPath(
      diamond,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xFFFFF59D), Color(0xFFFFB300)],
        ).createShader(diamond.getBounds()),
    );
    canvas.drawPath(
      diamond,
      Paint()
        ..color = const Color(0xFF5D3400)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.6,
    );
  }

  @override
  bool shouldRepaint(covariant _StrengthMeterPainter oldDelegate) =>
      oldDelegate.normalized != normalized || oldDelegate.ambient != ambient;
}

/// Glossy circular red POWER button (left) with flexed muscle icon + charge ring.
class TugPowerButton extends StatelessWidget {
  final double charge; // 0..1
  final bool active;
  final bool pressed;

  const TugPowerButton({
    super.key,
    required this.charge,
    required this.active,
    required this.pressed,
  });

  @override
  Widget build(BuildContext context) {
    final ready = charge >= 0.35;
    return AnimatedScale(
      scale: pressed ? 0.90 : (active ? 1.06 : 1.0),
      duration: const Duration(milliseconds: 80),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Stack(
            alignment: Alignment.center,
            children: [
              SizedBox(
                width: 68,
                height: 68,
                child: CircularProgressIndicator(
                  value: active ? 1.0 : charge,
                  strokeWidth: 4.5,
                  backgroundColor: Colors.black.withValues(alpha: 0.35),
                  valueColor: AlwaysStoppedAnimation<Color>(
                    active
                        ? const Color(0xFFFFEB3B)
                        : (ready ? const Color(0xFFFFB400) : Colors.white54),
                  ),
                ),
              ),
              Container(
                width: 58,
                height: 58,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: const RadialGradient(
                    center: Alignment(-0.3, -0.35),
                    colors: [Color(0xFFFF6B6B), Color(0xFFD9161E), Color(0xFF8A0A10)],
                  ),
                  border: Border.all(color: Colors.white.withValues(alpha: 0.8), width: 2.2),
                  boxShadow: [
                    BoxShadow(
                      color: (active || ready)
                          ? const Color(0xFFFF4040).withValues(alpha: 0.65)
                          : Colors.black45,
                      blurRadius: (active || ready) ? 14 : 6,
                    ),
                  ],
                ),
                child: const Center(
                  child: Icon(
                    Icons.fitness_center_rounded,
                    color: Color(0xFFFFE0B2),
                    size: 28,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 2),
          Text(
            active ? 'BOOST!' : 'POWER',
            style: const TextStyle(
              color: Colors.white,
              fontSize: 10.5,
              fontWeight: FontWeight.w900,
              letterSpacing: 0.7,
              shadows: [Shadow(color: Colors.black87, offset: Offset(0, 1))],
            ),
          ),
        ],
      ),
    );
  }
}

/// Large glowing circular green `TAP TO PULL!` button (right).
class TugTapToPullButton extends StatelessWidget {
  final bool pressed;
  final double pulse;
  final bool isPlaying;

  const TugTapToPullButton({
    super.key,
    required this.pressed,
    required this.pulse,
    required this.isPlaying,
  });

  @override
  Widget build(BuildContext context) {
    return AnimatedScale(
      scale: pressed ? 0.90 : (1.0 + (isPlaying ? pulse * 0.04 : 0.0)),
      duration: const Duration(milliseconds: 70),
      child: Container(
        width: 82,
        height: 82,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          gradient: const RadialGradient(
            center: Alignment(-0.25, -0.35),
            colors: [Color(0xFF8CFF4D), Color(0xFF28B814), Color(0xFF116D06)],
          ),
          border: Border.all(color: const Color(0xFFD9FFBF), width: 2.6),
          boxShadow: [
            BoxShadow(
              color: const Color(0xFF4CFF24).withValues(alpha: pressed ? 0.85 : 0.55),
              blurRadius: pressed ? 22 : 14,
              spreadRadius: pressed ? 3 : 1,
            ),
          ],
        ),
        child: Center(
          child: Text(
            isPlaying ? 'TAP TO\nPULL!' : 'GET\nREADY',
            textAlign: TextAlign.center,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 13,
              height: 1.08,
              fontWeight: FontWeight.w900,
              letterSpacing: 0.4,
              shadows: [
                Shadow(color: Colors.black54, offset: Offset(0, 1.5), blurRadius: 2),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
