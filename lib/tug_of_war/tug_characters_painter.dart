import 'dart:math' as math;

import 'package:flutter/material.dart';

enum TugCharacterId {
  redBack,
  redMid,
  redFront,
  blueFront,
  blueMid,
  blueBack,
}

enum TugCharacterMood {
  ready,
  pulling,
  straining,
  stumble,
  celebrating,
  disappointed,
}

class _CharacterStyle {
  final bool isRed;
  final bool isFemale;
  final double scale;
  final double chonk; // 1.0 = normal, 1.18 = stocky
  final Color skinLight;
  final Color skinDark;
  final Color hairColor;
  final Color hairHighlight;
  final Color shirtLight;
  final Color shirtDark;
  final Color bottomColor;
  final Color shoeColor;
  final bool hasHeadband;
  final bool hasBackwardCap;
  final bool hasPonytail;
  final bool isHoodie;

  const _CharacterStyle({
    required this.isRed,
    required this.isFemale,
    required this.scale,
    required this.chonk,
    required this.skinLight,
    required this.skinDark,
    required this.hairColor,
    required this.hairHighlight,
    required this.shirtLight,
    required this.shirtDark,
    required this.bottomColor,
    required this.shoeColor,
    this.hasHeadband = false,
    this.hasBackwardCap = false,
    this.hasPonytail = false,
    this.isHoodie = false,
  });
}

const Map<TugCharacterId, _CharacterStyle> _styles = {
  TugCharacterId.redBack: _CharacterStyle(
    isRed: true,
    isFemale: false,
    scale: 1.04,
    chonk: 1.16,
    skinLight: Color(0xFFFFC89B),
    skinDark: Color(0xFFE09161),
    hairColor: Color(0xFF5D341A),
    hairHighlight: Color(0xFF8C5633),
    shirtLight: Color(0xFFFF4040),
    shirtDark: Color(0xFFB31414),
    bottomColor: Color(0xFF2D313B),
    shoeColor: Color(0xFFD92626),
    hasHeadband: true,
  ),
  TugCharacterId.redMid: _CharacterStyle(
    isRed: true,
    isFemale: true,
    scale: 0.94,
    chonk: 0.92,
    skinLight: Color(0xFFFFD5B2),
    skinDark: Color(0xFFE89E74),
    hairColor: Color(0xFFE93B81),
    hairHighlight: Color(0xFFFF88B8),
    shirtLight: Color(0xFFFF4848),
    shirtDark: Color(0xFFC41820),
    bottomColor: Color(0xFFD92028),
    shoeColor: Color(0xFFE63038),
    hasPonytail: true,
  ),
  TugCharacterId.redFront: _CharacterStyle(
    isRed: true,
    isFemale: false,
    scale: 1.0,
    chonk: 1.02,
    skinLight: Color(0xFFFFCFA8),
    skinDark: Color(0xFFE29668),
    hairColor: Color(0xFF4C2B14),
    hairHighlight: Color(0xFF7D4B28),
    shirtLight: Color(0xFFFF5244),
    shirtDark: Color(0xFFBF1A1A),
    bottomColor: Color(0xFF282C35),
    shoeColor: Color(0xFFE02B2B),
  ),
  TugCharacterId.blueFront: _CharacterStyle(
    isRed: false,
    isFemale: false,
    scale: 1.0,
    chonk: 1.02,
    skinLight: Color(0xFFFFD2AE),
    skinDark: Color(0xFFE49A6E),
    hairColor: Color(0xFF262A34),
    hairHighlight: Color(0xFF4B5263),
    shirtLight: Color(0xFF2F8BFF),
    shirtDark: Color(0xFF1049B8),
    bottomColor: Color(0xFF252A34),
    shoeColor: Color(0xFF1B6FE8),
    hasBackwardCap: true,
    isHoodie: true,
  ),
  TugCharacterId.blueMid: _CharacterStyle(
    isRed: false,
    isFemale: true,
    scale: 0.94,
    chonk: 0.92,
    skinLight: Color(0xFFFFD8B8),
    skinDark: Color(0xFFE8A47B),
    hairColor: Color(0xFFF3B72B),
    hairHighlight: Color(0xFFFFE57A),
    shirtLight: Color(0xFF3A94FF),
    shirtDark: Color(0xFF1352C4),
    bottomColor: Color(0xFF1456CC),
    shoeColor: Color(0xFF1E75F0),
    hasPonytail: true,
  ),
  TugCharacterId.blueBack: _CharacterStyle(
    isRed: false,
    isFemale: false,
    scale: 1.04,
    chonk: 1.16,
    skinLight: Color(0xFFFFC79B),
    skinDark: Color(0xFFDF9060),
    hairColor: Color(0xFF1E222B),
    hairHighlight: Color(0xFF444C5E),
    shirtLight: Color(0xFF2B88FF),
    shirtDark: Color(0xFF0E45AD),
    bottomColor: Color(0xFF2A2E38),
    shoeColor: Color(0xFF186CE6),
    hasHeadband: true,
  ),
};

const Color _outlineColor = Color(0xFF26120B);

/// Draws one of the 6 distinct 3D-cartoon human characters anchored at
/// `(footX, groundY)` and gripping the rope at `(gripX, ropeY)`.
void drawTugCharacter({
  required Canvas canvas,
  required TugCharacterId id,
  required double footX,
  required double groundY,
  required double gripX,
  required double ropeY,
  required double leanFactor,
  required double stridePhase,
  required TugCharacterMood mood,
  required double bounceOffset,
}) {
  final st = _styles[id]!;
  final dir = st.isRed ? 1.0 : -1.0; // Red faces +x (right), Blue faces -x (left)
  final s = st.scale;

  // Compute lean angle (backwards away from center)
  double leanAngle;
  if (mood == TugCharacterMood.celebrating) {
    leanAngle = -dir * 0.04;
  } else if (mood == TugCharacterMood.stumble) {
    leanAngle = dir * 0.22; // Stumbling forward toward center
  } else if (mood == TugCharacterMood.disappointed) {
    leanAngle = dir * 0.14;
  } else {
    leanAngle = -dir * (0.28 + leanFactor * 0.24);
  }

  // Ground shadow
  canvas.drawOval(
    Rect.fromCenter(
      center: Offset(footX, groundY + 2 * s),
      width: 56 * s * st.chonk,
      height: 12 * s,
    ),
    Paint()..color = Colors.black.withValues(alpha: 0.30),
  );

  // Hip & shoulder pivot in world coords
  final hipX = footX - dir * 8 * s + math.sin(leanAngle) * 14 * s;
  final hipY = groundY - 26 * s - bounceOffset;

  final torsoLen = 28 * s;
  final shoulderX = hipX + math.sin(leanAngle) * torsoLen;
  final shoulderY = hipY - math.cos(leanAngle) * torsoLen;

  // Step offsets for legs during pulling
  final stepShift = (mood == TugCharacterMood.pulling ||
          mood == TugCharacterMood.straining)
      ? math.sin(stridePhase) * 4.5 * s
      : 0.0;

  // Back leg & shoe
  final backFoot = Offset(footX - dir * (16 * s + stepShift), groundY);
  final backKnee = Offset(
    (hipX + backFoot.dx) * 0.5 + dir * 4 * s,
    (hipY + backFoot.dy) * 0.5 - 2 * s,
  );
  _drawLeg(canvas, Offset(hipX - dir * 3 * s, hipY), backKnee, backFoot, st, s, dir, isBack: true);

  // Front leg & shoe
  final frontFoot = Offset(footX + dir * (16 * s - stepShift), groundY);
  final frontKnee = Offset(
    (hipX + frontFoot.dx) * 0.5 + dir * 6 * s,
    (hipY + frontFoot.dy) * 0.5 - 3 * s,
  );
  _drawLeg(canvas, Offset(hipX + dir * 3 * s, hipY), frontKnee, frontFoot, st, s, dir, isBack: false);

  // Back arm reaching to rope (or raised if celebrating)
  final backShoulder = Offset(shoulderX + dir * 5 * s, shoulderY + 3 * s);
  final backGrip = mood == TugCharacterMood.celebrating
      ? Offset(shoulderX + dir * 16 * s, shoulderY - 26 * s - bounceOffset * 0.6)
      : Offset(gripX + dir * 9 * s, ropeY);
  _drawArm(canvas, backShoulder, backGrip, st, s, dir, isBack: true, grabRope: mood != TugCharacterMood.celebrating);

  // Torso (3D shaded shirt/tank/hoodie + shorts/skirt)
  _drawTorso(canvas, Offset(hipX, hipY), Offset(shoulderX, shoulderY), leanAngle, st, s, dir);

  // Head + Face + Hair
  final headCenter = Offset(
    shoulderX + math.sin(leanAngle) * 18 * s + dir * 2 * s,
    shoulderY - math.cos(leanAngle) * 18 * s,
  );
  _drawHead(
    canvas: canvas,
    center: headCenter,
    leanAngle: leanAngle * 0.45,
    st: st,
    s: s,
    dir: dir,
    mood: mood,
  );

  // Front arm visibly gripping the rope (or raised in celebration)
  final frontShoulder = Offset(shoulderX - dir * 5 * s, shoulderY + 4 * s);
  final frontGrip = mood == TugCharacterMood.celebrating
      ? Offset(shoulderX - dir * 14 * s, shoulderY - 28 * s - bounceOffset * 0.6)
      : Offset(gripX - dir * 7 * s, ropeY);
  _drawArm(canvas, frontShoulder, frontGrip, st, s, dir, isBack: false, grabRope: mood != TugCharacterMood.celebrating);
}

void _drawLeg(
  Canvas canvas,
  Offset hip,
  Offset knee,
  Offset foot,
  _CharacterStyle st,
  double s,
  double dir, {
  required bool isBack,
}) {
  final skinColor = isBack ? st.skinDark : st.skinLight;
  final legPath = Path()
    ..moveTo(hip.dx, hip.dy)
    ..quadraticBezierTo(knee.dx, knee.dy, foot.dx, foot.dy - 5 * s);

  // Outline
  canvas.drawPath(
    legPath,
    Paint()
      ..color = _outlineColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = 11.5 * s
      ..strokeCap = StrokeCap.round,
  );
  // Skin fill
  canvas.drawPath(
    legPath,
    Paint()
      ..color = skinColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = 8.2 * s
      ..strokeCap = StrokeCap.round,
  );

  // White athletic sock cuff
  canvas.drawCircle(
    Offset(foot.dx, foot.dy - 6 * s),
    4.6 * s,
    Paint()..color = isBack ? const Color(0xFFD6DCE5) : Colors.white,
  );

  // Cartoon Sneaker with white sole + toe cap
  final shoeRect = RRect.fromRectAndRadius(
    Rect.fromCenter(
      center: Offset(foot.dx + dir * 3 * s, foot.dy - 3.5 * s),
      width: 17 * s,
      height: 9.5 * s,
    ),
    Radius.circular(4.5 * s),
  );
  canvas.drawRRect(
    shoeRect,
    Paint()..color = isBack ? st.shoeColor.withValues(alpha: 0.85) : st.shoeColor,
  );
  // White sneaker sole
  canvas.drawRRect(
    RRect.fromRectAndRadius(
      Rect.fromLTWH(shoeRect.left, shoeRect.bottom - 3.2 * s, shoeRect.width, 3.2 * s),
      Radius.circular(2 * s),
    ),
    Paint()..color = Colors.white,
  );
  canvas.drawRRect(
    shoeRect,
    Paint()
      ..color = _outlineColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.8 * s,
  );
}

void _drawTorso(
  Canvas canvas,
  Offset hip,
  Offset shoulder,
  double leanAngle,
  _CharacterStyle st,
  double s,
  double dir,
) {
  canvas.save();
  canvas.translate(hip.dx, hip.dy);
  canvas.rotate(leanAngle);

  final w = 26 * s * st.chonk;
  final h = 29 * s;

  // Shirt / Hoodie body
  final shirtRect = RRect.fromRectAndRadius(
    Rect.fromLTWH(-w / 2, -h, w, h + 4 * s),
    Radius.circular(9 * s),
  );
  final shirtPaint = Paint()
    ..shader = LinearGradient(
      begin: Alignment.topLeft,
      end: Alignment.bottomRight,
      colors: [st.shirtLight, st.shirtDark],
    ).createShader(shirtRect.outerRect);
  canvas.drawRRect(shirtRect, shirtPaint);

  // Rim highlight on top edge of shirt
  canvas.drawRRect(
    RRect.fromRectAndRadius(
      Rect.fromLTWH(-w / 2 + 2.5 * s, -h + 2 * s, w - 5 * s, 6 * s),
      Radius.circular(4 * s),
    ),
    Paint()..color = Colors.white.withValues(alpha: 0.24),
  );

  // Outline
  canvas.drawRRect(
    shirtRect,
    Paint()
      ..color = _outlineColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.0 * s,
  );

  // Shorts or pleated skirt at hip
  if (st.isFemale) {
    final skirt = Path()
      ..moveTo(-w * 0.48, -2 * s)
      ..lineTo(w * 0.48, -2 * s)
      ..lineTo(w * 0.68, 12 * s)
      ..lineTo(-w * 0.68, 12 * s)
      ..close();
    canvas.drawPath(skirt, Paint()..color = st.bottomColor);
    canvas.drawPath(
      skirt,
      Paint()
        ..color = _outlineColor
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.8 * s,
    );
  } else {
    final shorts = RRect.fromRectAndRadius(
      Rect.fromLTWH(-w * 0.52, -3 * s, w * 1.04, 14 * s),
      Radius.circular(4 * s),
    );
    canvas.drawRRect(shorts, Paint()..color = st.bottomColor);
    canvas.drawRRect(
      shorts,
      Paint()
        ..color = _outlineColor
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.8 * s,
    );
  }

  canvas.restore();
}

void _drawArm(
  Canvas canvas,
  Offset shoulder,
  Offset hand,
  _CharacterStyle st,
  double s,
  double dir, {
  required bool isBack,
  required bool grabRope,
}) {
  final elbow = Offset(
    (shoulder.dx + hand.dx) * 0.5 - dir * 2 * s,
    (shoulder.dy + hand.dy) * 0.5 + 5 * s,
  );
  final armPath = Path()
    ..moveTo(shoulder.dx, shoulder.dy)
    ..quadraticBezierTo(elbow.dx, elbow.dy, hand.dx, hand.dy);

  final armColor = st.isHoodie
      ? (isBack ? st.shirtDark : st.shirtLight)
      : (isBack ? st.skinDark : st.skinLight);

  canvas.drawPath(
    armPath,
    Paint()
      ..color = _outlineColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = 10.5 * s
      ..strokeCap = StrokeCap.round,
  );
  canvas.drawPath(
    armPath,
    Paint()
      ..color = armColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = 7.4 * s
      ..strokeCap = StrokeCap.round,
  );

  // Wristband on athletic characters
  if (!st.isHoodie && !st.isFemale) {
    final wristPos = Offset.lerp(elbow, hand, 0.78)!;
    canvas.drawCircle(
      wristPos,
      4.5 * s,
      Paint()..color = st.shirtLight,
    );
  }

  // Hand / Fist gripping the rope
  final handPaint = Paint()..color = isBack ? st.skinDark : st.skinLight;
  canvas.drawCircle(hand, 5.2 * s, handPaint);
  if (grabRope) {
    // Knuckle lines showing grip around rope
    canvas.drawCircle(
      hand,
      5.2 * s,
      Paint()
        ..color = _outlineColor
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.6 * s,
    );
  }
}

void _drawHead({
  required Canvas canvas,
  required Offset center,
  required double leanAngle,
  required _CharacterStyle st,
  required double s,
  required double dir,
  required TugCharacterMood mood,
}) {
  canvas.save();
  canvas.translate(center.dx, center.dy);
  canvas.rotate(leanAngle);

  final r = 17.5 * s;

  // Ponytail behind head for female characters
  if (st.hasPonytail) {
    final tail = Path()
      ..moveTo(-dir * 10 * s, -6 * s)
      ..quadraticBezierTo(-dir * 27 * s, -16 * s, -dir * 26 * s, 2 * s)
      ..quadraticBezierTo(-dir * 20 * s, 8 * s, -dir * 11 * s, -1 * s)
      ..close();
    canvas.drawPath(tail, Paint()..color = st.hairColor);
    canvas.drawPath(
      tail,
      Paint()
        ..color = _outlineColor
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.8 * s,
    );
  }

  // Head base with 3D skin gradient
  final headRect = Rect.fromCircle(center: Offset.zero, radius: r);
  canvas.drawCircle(
    Offset.zero,
    r,
    Paint()
      ..shader = RadialGradient(
        center: Alignment(dir * 0.25, -0.35),
        radius: 0.95,
        colors: [st.skinLight, st.skinDark],
      ).createShader(headRect),
  );
  canvas.drawCircle(
    Offset.zero,
    r,
    Paint()
      ..color = _outlineColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.0 * s,
  );

  // Cheek blush
  canvas.drawOval(
    Rect.fromCenter(center: Offset(dir * 5 * s, 4.5 * s), width: 7 * s, height: 4 * s),
    Paint()..color = const Color(0xFFFF6B7A).withValues(alpha: 0.30),
  );

  // Eyes (offset slightly toward facing direction)
  final eyeCenterBack = Offset(dir * 1.5 * s, -1.5 * s);
  final eyeCenterFront = Offset(dir * 9.5 * s, -1.5 * s);
  for (final ec in [eyeCenterBack, eyeCenterFront]) {
    if (mood == TugCharacterMood.celebrating) {
      // Happy arched eyes
      final arc = Path()
        ..moveTo(ec.dx - 3.2 * s, ec.dy + 1 * s)
        ..quadraticBezierTo(ec.dx, ec.dy - 4 * s, ec.dx + 3.2 * s, ec.dy + 1 * s);
      canvas.drawPath(
        arc,
        Paint()
          ..color = _outlineColor
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.2 * s
          ..strokeCap = StrokeCap.round,
      );
    } else {
      final eyeH = mood == TugCharacterMood.straining ? 4.4 * s : 5.4 * s;
      canvas.drawOval(
        Rect.fromCenter(center: ec, width: 5.8 * s, height: eyeH),
        Paint()..color = Colors.white,
      );
      canvas.drawCircle(
        Offset(ec.dx + dir * 0.8 * s, ec.dy),
        2.1 * s,
        Paint()..color = const Color(0xFF1F1612),
      );
      canvas.drawCircle(
        Offset(ec.dx + dir * 1.4 * s, ec.dy - 1.0 * s),
        0.85 * s,
        Paint()..color = Colors.white,
      );
      canvas.drawOval(
        Rect.fromCenter(center: ec, width: 5.8 * s, height: eyeH),
        Paint()
          ..color = _outlineColor
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.3 * s,
      );
    }
  }

  // Eyebrows (expressive based on mood)
  final browPaint = Paint()
    ..color = _outlineColor
    ..style = PaintingStyle.stroke
    ..strokeWidth = 2.4 * s
    ..strokeCap = StrokeCap.round;
  if (mood == TugCharacterMood.pulling || mood == TugCharacterMood.straining) {
    canvas.drawLine(
      Offset(eyeCenterBack.dx - 3 * s, eyeCenterBack.dy - 5.5 * s),
      Offset(eyeCenterBack.dx + 3 * s, eyeCenterBack.dy - 3.2 * s),
      browPaint,
    );
    canvas.drawLine(
      Offset(eyeCenterFront.dx - 3 * s, eyeCenterFront.dy - 3.2 * s),
      Offset(eyeCenterFront.dx + 3 * s, eyeCenterFront.dy - 5.5 * s),
      browPaint,
    );
  } else if (mood == TugCharacterMood.disappointed) {
    canvas.drawLine(
      Offset(eyeCenterBack.dx - 3 * s, eyeCenterBack.dy - 3.5 * s),
      Offset(eyeCenterBack.dx + 3 * s, eyeCenterBack.dy - 5.8 * s),
      browPaint,
    );
    canvas.drawLine(
      Offset(eyeCenterFront.dx - 3 * s, eyeCenterFront.dy - 5.8 * s),
      Offset(eyeCenterFront.dx + 3 * s, eyeCenterFront.dy - 3.5 * s),
      browPaint,
    );
  } else {
    canvas.drawLine(
      Offset(eyeCenterBack.dx - 3 * s, eyeCenterBack.dy - 5.2 * s),
      Offset(eyeCenterBack.dx + 3 * s, eyeCenterBack.dy - 5.2 * s),
      browPaint,
    );
    canvas.drawLine(
      Offset(eyeCenterFront.dx - 3 * s, eyeCenterFront.dy - 5.2 * s),
      Offset(eyeCenterFront.dx + 3 * s, eyeCenterFront.dy - 5.2 * s),
      browPaint,
    );
  }

  // Mouth (gritted teeth, stumble O, big grin, or sad frown)
  final mouthCenter = Offset(dir * 6.0 * s, 7.5 * s);
  if (mood == TugCharacterMood.pulling || mood == TugCharacterMood.straining) {
    final teethRect = RRect.fromRectAndRadius(
      Rect.fromCenter(center: mouthCenter, width: 10.5 * s, height: 5.5 * s),
      Radius.circular(2.5 * s),
    );
    canvas.drawRRect(teethRect, Paint()..color = Colors.white);
    canvas.drawLine(
      Offset(teethRect.left + 1.5 * s, mouthCenter.dy),
      Offset(teethRect.right - 1.5 * s, mouthCenter.dy),
      Paint()
        ..color = const Color(0xFFB5BAC4)
        ..strokeWidth = 0.9 * s,
    );
    canvas.drawRRect(
      teethRect,
      Paint()
        ..color = _outlineColor
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.4 * s,
    );
  } else if (mood == TugCharacterMood.stumble) {
    canvas.drawOval(
      Rect.fromCenter(center: mouthCenter, width: 6.5 * s, height: 7.5 * s),
      Paint()..color = const Color(0xFF7D1D22),
    );
  } else if (mood == TugCharacterMood.celebrating) {
    final smile = Path()
      ..moveTo(mouthCenter.dx - 6 * s, mouthCenter.dy - 1 * s)
      ..quadraticBezierTo(mouthCenter.dx, mouthCenter.dy + 7 * s, mouthCenter.dx + 6 * s, mouthCenter.dy - 1 * s)
      ..close();
    canvas.drawPath(smile, Paint()..color = Colors.white);
    canvas.drawPath(
      smile,
      Paint()
        ..color = _outlineColor
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.4 * s,
    );
  } else if (mood == TugCharacterMood.disappointed) {
    final frown = Path()
      ..moveTo(mouthCenter.dx - 5 * s, mouthCenter.dy + 2 * s)
      ..quadraticBezierTo(mouthCenter.dx, mouthCenter.dy - 3 * s, mouthCenter.dx + 5 * s, mouthCenter.dy + 2 * s);
    canvas.drawPath(
      frown,
      Paint()
        ..color = _outlineColor
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.8 * s
        ..strokeCap = StrokeCap.round,
    );
  } else {
    canvas.drawLine(
      Offset(mouthCenter.dx - 4 * s, mouthCenter.dy),
      Offset(mouthCenter.dx + 4 * s, mouthCenter.dy),
      Paint()
        ..color = _outlineColor
        ..strokeWidth = 1.8 * s
        ..strokeCap = StrokeCap.round,
    );
  }

  // Hair / Cap / Headband
  if (st.hasBackwardCap) {
    // Blue backward baseball cap
    final capDome = Path()
      ..addArc(
        Rect.fromCircle(center: Offset(0, -3 * s), radius: r * 1.04),
        math.pi * 0.98,
        math.pi * 1.04,
      );
    canvas.drawPath(capDome, Paint()..color = st.shirtLight);
    // Backward brim sticking out away from center
    final brim = RRect.fromRectAndRadius(
      Rect.fromCenter(center: Offset(-dir * 16 * s, -4 * s), width: 15 * s, height: 5 * s),
      Radius.circular(2.5 * s),
    );
    canvas.drawRRect(brim, Paint()..color = st.shirtDark);
    canvas.drawRRect(
      brim,
      Paint()
        ..color = _outlineColor
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.6 * s,
    );
    canvas.drawPath(
      capDome,
      Paint()
        ..color = _outlineColor
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.8 * s,
    );
  } else {
    // Spiky or sculpted cartoon hair
    final hair = Path()
      ..moveTo(-r * 0.95, -4 * s)
      ..quadraticBezierTo(-r * 0.9, -r * 1.35, -dir * 2 * s, -r * 1.15)
      ..lineTo(dir * 3 * s, -r * 1.42)
      ..lineTo(dir * 7 * s, -r * 1.10)
      ..lineTo(dir * 13 * s, -r * 1.25)
      ..quadraticBezierTo(r * 1.0, -r * 0.65, r * 0.9, -4 * s)
      ..quadraticBezierTo(0, -10 * s, -r * 0.95, -4 * s)
      ..close();
    canvas.drawPath(
      hair,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [st.hairHighlight, st.hairColor],
        ).createShader(hair.getBounds()),
    );
    canvas.drawPath(
      hair,
      Paint()
        ..color = _outlineColor
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.8 * s,
    );

    if (st.hasHeadband) {
      final band = RRect.fromRectAndRadius(
        Rect.fromCenter(center: Offset(0, -6.5 * s), width: r * 2.02, height: 5.5 * s),
        Radius.circular(2.5 * s),
      );
      canvas.drawRRect(band, Paint()..color = st.shirtLight);
      canvas.drawRRect(
        band,
        Paint()
          ..color = _outlineColor
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.5 * s,
      );
    }
  }

  canvas.restore();
}

/// Draws a clean portrait bust for the top-left / top-right HUD team shields.
void drawTeamPortrait(Canvas canvas, Rect rect, {required bool isRed}) {
  final st = isRed ? _styles[TugCharacterId.redBack]! : _styles[TugCharacterId.blueBack]!;
  final dir = isRed ? 1.0 : -1.0;
  canvas.save();
  canvas.clipRect(rect);

  // Subtle background glow
  canvas.drawRect(
    rect,
    Paint()
      ..color = isRed ? const Color(0xFF4F131A) : const Color(0xFF0E2A5C),
  );

  // Shoulders
  final s = rect.width / 44.0;
  canvas.drawCircle(
    Offset(rect.center.dx, rect.bottom + 4 * s),
    18 * s,
    Paint()..color = st.shirtLight,
  );

  // Head
  _drawHead(
    canvas: canvas,
    center: Offset(rect.center.dx, rect.center.dy + 4 * s),
    leanAngle: 0.0,
    st: st,
    s: s * 0.92,
    dir: dir,
    mood: TugCharacterMood.pulling,
  );
  canvas.restore();
}
