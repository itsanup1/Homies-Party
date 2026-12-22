import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import '../../ui/app_palette.dart';
import '../bounce_vec2.dart';
import '../models/bounce_models.dart';
import '../models/bounce_particle.dart';
import '../models/level_data.dart';
import 'bounce_art_atlas.dart';
import 'bounce_ball_painter.dart';
import 'bounce_world_painter.dart';

/// Layered PNG-sprite world renderer for Bounce / Roll Quest.
/// Renders the unified Ancient Jungle-Temple world using pre-cached [ui.Image]
/// sprites from [BounceArtAtlas] with zero per-frame allocations.
class BounceSpriteWorldPainter extends CustomPainter {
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
  final BounceArtAtlas atlas;

  static final Paint _spritePaint = Paint()..filterQuality = FilterQuality.medium;
  static final Paint _inkPaint = Paint()
    ..color = const Color(0xFF1E160D)
    ..style = PaintingStyle.stroke
    ..strokeWidth = 2.6;

  BounceSpriteWorldPainter({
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
    BounceArtAtlas? atlas,
    Listenable? repaint,
  })  : atlas = atlas ?? BounceArtAtlas.instance,
        super(repaint: repaint ?? (atlas ?? BounceArtAtlas.instance).version);

  @override
  void paint(Canvas canvas, Size size) {
    if (!atlas.isLoaded) {
      BounceWorldPainter(
        level: level,
        ball: ball,
        cameraOffset: cameraOffset,
        elapsedTime: elapsedTime,
        isInvulnerable: isInvulnerable,
        particles: particles,
        ballPainter: ballPainter,
        isDamaged: isDamaged,
        isCelebrating: isCelebrating,
        isCollecting: isCollecting,
      ).paint(canvas, size);
      return;
    }

    // 1. Sky + Sun + Parallax Clouds + 2 Parallax Foliage Layers
    _drawSkyAndParallax(canvas, size);

    final visibleRect = Rect.fromLTRB(
      cameraOffset.x - 160.0,
      cameraOffset.y - 160.0,
      cameraOffset.x + size.width + 160.0,
      cameraOffset.y + size.height + 160.0,
    );

    canvas.save();
    canvas.translate(-cameraOffset.x, -cameraOffset.y);

    // 2. Mid Decor (mossy arches, tiki statue pillars, boulder stacks, bushes — no collision)
    _drawDeterministicDecor(canvas, visibleRect);

    // 3. Ground & Platforms (tiled/9-slice sandstone bricks with Mayan glyph frieze)
    _drawPlatforms(canvas, visibleRect);
    _drawMovingAndDynamicPlatforms(canvas, visibleRect);

    // 4. Foreground bushes & grass/moss tufts on platform edges
    _drawForegroundTufts(canvas, visibleRect);

    // 5. Interactive Obstacles, Hazards, Enemies, Checkpoints, Stars & Exit
    _drawSeesawsAndSwings(canvas, visibleRect);
    _drawSpinnersAndCrates(canvas, visibleRect);
    _drawCrushersAndFallingBlocks(canvas, visibleRect);
    _drawHazards(canvas, visibleRect);
    _drawEnemies(canvas, visibleRect);
    _drawCheckpoints(canvas, visibleRect);
    _drawCollectibles(canvas, visibleRect);
    _drawExitPortal(canvas, visibleRect);

    // 6. Particles
    _drawParticles(canvas, visibleRect);

    // 7. Glossy Blue Hero Ball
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

  void _drawSprite(Canvas canvas, ui.Image img, Rect dst) {
    canvas.drawImageRect(
      img,
      Rect.fromLTWH(0, 0, img.width.toDouble(), img.height.toDouble()),
      dst,
      _spritePaint,
    );
  }

  void _drawSkyAndParallax(Canvas canvas, Size size) {
    // Bright cyan sky gradient matching References 1 & 2
    final skyPaint = Paint()
      ..shader = const LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [
          Color(0xFF1CB5FA),
          Color(0xFF6CD8FF),
          Color(0xFFA9EEFF),
        ],
        stops: [0.0, 0.55, 1.0],
      ).createShader(Rect.fromLTWH(0, 0, size.width, size.height));
    canvas.drawRect(Rect.fromLTWH(0, 0, size.width, size.height), skyPaint);

    // Glowing Sun
    final sun = atlas['sun'];
    if (sun != null) {
      final sunCenter = Offset(size.width * 0.80, size.height * 0.17);
      _drawSprite(canvas, sun, Rect.fromCenter(center: sunCenter, width: 136, height: 136));
    }

    // Parallax Fluffy Outlined Clouds (upper + mid sky layers)
    final cloudShift = (cameraOffset.x * 0.10) % (size.width + 320);
    for (int i = 0; i < 7; i++) {
      final img = atlas['cloud_${(i % 3) + 1}'];
      if (img == null) continue;
      final cx = ((i * 195.0 - cloudShift) % (size.width + 320)) - 140;
      final cy = size.height * (0.12 + (i % 3) * 0.14);
      final cw = 185.0 + (i % 2) * 55.0;
      final ch = cw * 0.50;
      _drawSprite(canvas, img, Rect.fromLTWH(cx, cy, cw, ch));
    }

    // Far Parallax Foliage / Distant Cloud-Mist Layer
    final farFoliage = atlas['foliage_far'];
    if (farFoliage != null) {
      const tileW = 512.0;
      const tileH = 110.0;
      final shift = (cameraOffset.x * 0.16) % tileW;
      final topY = size.height * 0.66;
      for (double x = -shift - tileW; x < size.width + tileW; x += tileW) {
        _drawSprite(canvas, farFoliage, Rect.fromLTWH(x, topY, tileW, tileH));
      }
      canvas.drawRect(
        Rect.fromLTWH(0, topY + tileH - 2, size.width, size.height - topY),
        Paint()..color = const Color(0xFF88E0D8).withValues(alpha: 0.45),
      );
    }
  }

  void _drawDeterministicDecor(Canvas canvas, Rect visibleRect) {
    final rng = math.Random(level.levelNumber * 7919 + 42);
    final archImg = atlas['arch_mossy'];
    final p1 = atlas['pillar_tiki_1'];
    final p2 = atlas['pillar_tiki_2'];
    final boulder = atlas['boulder_stack'];
    final bush1 = atlas['bush_1'];
    final bush2 = atlas['bush_2'];

    bool drewHeroArch = false;
    for (int i = 0; i < level.platforms.length; i++) {
      final p = level.platforms[i];
      if (p.isSpringboard || p.isOneWay || p.width < 150) continue;
      if (p.right < visibleRect.left - 240 || p.left > visibleRect.right + 240) continue;

      final choice = (i + rng.nextInt(3)) % 4;
      if (!drewHeroArch && p.width >= 180 || (p.width >= 260 && choice == 0)) {
        drewHeroArch = true;
        // Grand mossy arch with bushes behind and carved Tiki pillars flanking
        final archW = math.min(228.0, p.width - 12.0);
        final archH = archW * 1.14;
        final archX = p.left + math.max(6.0, (p.width - archW) * 0.18);
        final archRect = Rect.fromLTWH(archX, p.top - archH + 6, archW, archH);
        if (bush1 != null) {
          _drawSprite(canvas, bush1, Rect.fromLTWH(archX + 35, p.top - 72, 160, 82));
        }
        if (archImg != null) {
          _drawSprite(canvas, archImg, archRect);
        }
        if (p1 != null) {
          _drawSprite(canvas, p1, Rect.fromLTWH(archX + 8, p.top - 116, 68, 118));
        }
        if (p2 != null) {
          _drawSprite(canvas, p2, Rect.fromLTWH(archX + archW - 76, p.top - 116, 68, 118));
        }
        // Optional second adjacent arch on very wide ground platforms (like Reference 1)
        if (p.width >= 600 && archImg != null) {
          final arch2X = archX + archW - 14;
          if (bush2 != null) {
            _drawSprite(canvas, bush2, Rect.fromLTWH(arch2X + 42, p.top - 76, 165, 84));
          }
          _drawSprite(canvas, archImg, Rect.fromLTWH(arch2X, p.top - archH + 6, archW, archH));
          if (p1 != null) {
            _drawSprite(canvas, p1, Rect.fromLTWH(arch2X + 8, p.top - 116, 68, 118));
          }
          if (p2 != null) {
            _drawSprite(canvas, p2, Rect.fromLTWH(arch2X + archW - 76, p.top - 116, 68, 118));
          }
        }
      } else if (choice == 1 && boulder != null && p.width >= 200) {
        final bx = p.left + p.width * 0.18;
        _drawSprite(canvas, boulder, Rect.fromLTWH(bx, p.top - 148, 178, 152));
      } else if (choice == 2 && p2 != null) {
        final px = p.left + p.width * 0.5 - 36;
        if (bush1 != null) {
          _drawSprite(canvas, bush1, Rect.fromLTWH(px - 36, p.top - 64, 144, 72));
        }
        _drawSprite(canvas, p2, Rect.fromLTWH(px, p.top - 122, 72, 124));
      } else if (bush2 != null) {
        _drawSprite(canvas, bush2, Rect.fromLTWH(p.left + p.width * 0.25, p.top - 66, 142, 72));
      }
    }
  }

  void _drawPlatforms(Canvas canvas, Rect visibleRect) {
    final groundImg = atlas['ground_tile'];
    final stoneImg = atlas['platform_stone'];

    for (final p in level.platforms) {
      if (p.right < visibleRect.left ||
          p.left > visibleRect.right ||
          p.bottom < visibleRect.top ||
          p.top > visibleRect.bottom) {
        continue;
      }

      if (p.isSpringboard) {
        final rrect = RRect.fromRectAndRadius(
          Rect.fromLTWH(p.left, p.top, p.width, p.height),
          const Radius.circular(6.0),
        );
        canvas.drawRRect(rrect, Paint()..color = const Color(0xFF4A1525));
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromLTWH(p.left - 3, p.top - 4, p.width + 6, 9),
            const Radius.circular(4),
          ),
          Paint()..color = AppPalette.candy,
        );
        canvas.drawRRect(rrect, _inkPaint);
        continue;
      }

      if (p.isOneWay && stoneImg != null) {
        canvas.save();
        canvas.clipRRect(
          RRect.fromRectAndRadius(
            Rect.fromLTWH(p.left, p.top, p.width, p.height),
            const Radius.circular(6),
          ),
        );
        _drawSprite(canvas, stoneImg, Rect.fromLTWH(p.left, p.top, p.width, math.max(p.height, 44.0)));
        canvas.restore();
        continue;
      }

      if (p.height >= 90 && groundImg != null) {
        // Thick ground platform: tile ground_tile horizontally and vertically
        canvas.save();
        final dstRect = Rect.fromLTWH(p.left, p.top, p.width, p.height);
        canvas.clipRect(dstRect);
        const tileSize = 144.0;
        for (double x = p.left; x < p.right; x += tileSize) {
          // Top strip (with cap + glyph frieze)
          _drawSprite(canvas, groundImg, Rect.fromLTWH(x, p.top, tileSize, tileSize));
          // Repeat brick rows below if very tall
          for (double y = p.top + tileSize; y < p.bottom; y += tileSize * 0.72) {
            canvas.drawImageRect(
              groundImg,
              Rect.fromLTWH(0, 48, groundImg.width.toDouble(), groundImg.height - 48.0),
              Rect.fromLTWH(x, y, tileSize, tileSize * 0.72),
              _spritePaint,
            );
          }
        }
        canvas.restore();
        canvas.drawRect(dstRect, _inkPaint);
      } else if (stoneImg != null) {
        // Floating platform: draw 9-slice / stretched platform_stone
        _drawNineSliceHorizontal(
          canvas,
          stoneImg,
          Rect.fromLTWH(p.left, p.top, p.width, p.height),
          capPx: 28.0,
        );
      }
    }
  }

  void _drawNineSliceHorizontal(
    Canvas canvas,
    ui.Image img,
    Rect dst, {
    double capPx = 24.0,
  }) {
    final iw = img.width.toDouble();
    final ih = img.height.toDouble();
    final cap = math.min(capPx, dst.width * 0.35);
    final srcCap = math.min(48.0, iw * 0.25);

    // Left cap
    canvas.drawImageRect(
      img,
      Rect.fromLTWH(0, 0, srcCap, ih),
      Rect.fromLTWH(dst.left, dst.top, cap, dst.height),
      _spritePaint,
    );
    // Middle
    if (dst.width > cap * 2) {
      canvas.drawImageRect(
        img,
        Rect.fromLTWH(srcCap, 0, iw - srcCap * 2, ih),
        Rect.fromLTWH(dst.left + cap - 0.5, dst.top, dst.width - cap * 2 + 1.0, dst.height),
        _spritePaint,
      );
    }
    // Right cap
    canvas.drawImageRect(
      img,
      Rect.fromLTWH(iw - srcCap, 0, srcCap, ih),
      Rect.fromLTWH(dst.right - cap, dst.top, cap, dst.height),
      _spritePaint,
    );
  }

  void _drawForegroundTufts(Canvas canvas, Rect visibleRect) {
    final grass = atlas['grass_tuft'];
    final moss = atlas['moss_tuft'];
    for (int i = 0; i < level.platforms.length; i++) {
      final p = level.platforms[i];
      if (p.isSpringboard || p.width < 110) continue;
      if (p.right < visibleRect.left || p.left > visibleRect.right) continue;
      if (grass != null) {
        _drawSprite(canvas, grass, Rect.fromLTWH(p.left + 12, p.top - 22, 36, 24));
        if (p.width > 240) {
          _drawSprite(canvas, grass, Rect.fromLTWH(p.right - 52, p.top - 22, 36, 24));
        }
      }
      if (moss != null && p.width > 180) {
        _drawSprite(canvas, moss, Rect.fromLTWH(p.left + p.width * 0.5 - 26, p.top - 10, 52, 20));
      }
    }
  }

  void _drawMovingAndDynamicPlatforms(Canvas canvas, Rect visibleRect) {
    final movingImg = atlas['platform_moving'];
    final collapseImg = atlas['platform_collapsing'];
    final stoneImg = atlas['platform_stone'];

    for (final mp in level.movingPlatforms) {
      final r = mp.rectAt(elapsedTime);
      if (r.right < visibleRect.left || r.left > visibleRect.right) continue;
      final dst = Rect.fromLTWH(r.left, r.top, r.width, r.height);
      if (movingImg != null) {
        _drawNineSliceHorizontal(canvas, movingImg, dst, capPx: 20.0);
      }
    }

    for (final cp in level.collapsingPlatforms) {
      final r = cp.rect;
      if (r.right < visibleRect.left || r.left > visibleRect.right) continue;
      final shake = (cp.triggered && cp.timer < 0.45) ? math.sin(elapsedTime * 45.0) * 3.0 : 0.0;
      final dst = Rect.fromLTWH(r.left + shake, r.top, r.width, r.height);
      if (collapseImg != null) {
        _drawNineSliceHorizontal(canvas, collapseImg, dst, capPx: 18.0);
      }
    }

    for (final fb in level.fallingBlocks) {
      final r = fb.rect;
      if (r.right < visibleRect.left || r.left > visibleRect.right) continue;
      final dst = Rect.fromLTWH(r.left, r.top, r.width, r.height);
      if (stoneImg != null) {
        _drawNineSliceHorizontal(canvas, stoneImg, dst, capPx: 16.0);
      }
    }
  }

  void _drawSeesawsAndSwings(Canvas canvas, Rect visibleRect) {
    final ropeImg = atlas['rope_tile'];
    final movingImg = atlas['platform_moving'];

    for (final sw in level.seesaws) {
      if (sw.pivot.x + sw.halfLength < visibleRect.left ||
          sw.pivot.x - sw.halfLength > visibleRect.right) {
        continue;
      }
      final tri = Path()
        ..moveTo(sw.pivot.x - 16, sw.pivot.y + 24)
        ..lineTo(sw.pivot.x, sw.pivot.y)
        ..lineTo(sw.pivot.x + 16, sw.pivot.y + 24)
        ..close();
      canvas.drawPath(tri, Paint()..color = const Color(0xFF8A5E36));
      canvas.drawPath(tri, _inkPaint);

      canvas.save();
      canvas.translate(sw.pivot.x, sw.pivot.y);
      canvas.rotate(sw.angle);
      final plankRect = Rect.fromLTWH(-sw.halfLength, -sw.thickness * 0.5, sw.halfLength * 2, sw.thickness);
      if (movingImg != null) {
        _drawNineSliceHorizontal(canvas, movingImg, plankRect, capPx: 16.0);
      }
      canvas.drawCircle(Offset.zero, 5.5, Paint()..color = const Color(0xFFD6A84C));
      canvas.drawCircle(Offset.zero, 5.5, _inkPaint);
      canvas.restore();
    }

    for (final sp in level.swingingPlatforms) {
      final center = sp.centerAt(elapsedTime);
      if (center.x + sp.width < visibleRect.left ||
          center.x - sp.width > visibleRect.right) {
        continue;
      }
      if (ropeImg != null) {
        for (final dxOffset in [-sp.width * 0.36, sp.width * 0.36]) {
          final dx = (center.x + dxOffset) - sp.anchor.x;
          final dy = center.y - sp.anchor.y;
          final len = math.sqrt(dx * dx + dy * dy);
          final ang = math.atan2(dy, dx);
          canvas.save();
          canvas.translate(sp.anchor.x, sp.anchor.y);
          canvas.rotate(ang);
          _drawSprite(canvas, ropeImg, Rect.fromLTWH(0, -4.5, len, 9));
          canvas.restore();
        }
      }
      canvas.drawCircle(Offset(sp.anchor.x, sp.anchor.y), 5.0, Paint()..color = const Color(0xFF9C7248));
      canvas.drawCircle(Offset(sp.anchor.x, sp.anchor.y), 5.0, _inkPaint);
      if (movingImg != null) {
        _drawNineSliceHorizontal(
          canvas,
          movingImg,
          Rect.fromCenter(center: Offset(center.x, center.y), width: sp.width, height: sp.height),
          capPx: 16.0,
        );
      }
    }
  }

  void _drawSpinnersAndCrates(Canvas canvas, Rect visibleRect) {
    final crossImg = atlas['rotating_cross'];
    final ropeImg = atlas['rope_tile'];
    final crateImg = atlas['crate'];

    for (final sp in level.spinners) {
      if (sp.center.x + sp.armLength < visibleRect.left ||
          sp.center.x - sp.armLength > visibleRect.right) {
        continue;
      }
      // Stretched rope passing behind the rotating cross (matching Reference 2)
      if (ropeImg != null) {
        _drawSprite(
          canvas,
          ropeImg,
          Rect.fromCenter(
            center: Offset(sp.center.x, sp.center.y),
            width: sp.armLength * 2.4,
            height: 11.0,
          ),
        );
      }
      if (crossImg != null) {
        canvas.save();
        canvas.translate(sp.center.x, sp.center.y);
        canvas.rotate(sp.angleAt(elapsedTime));
        _drawSprite(
          canvas,
          crossImg,
          Rect.fromCenter(center: Offset.zero, width: sp.armLength * 2.15, height: sp.armLength * 2.15),
        );
        canvas.restore();
      }
    }

    for (final cr in level.crates) {
      final r = cr.rect;
      if (r.right < visibleRect.left || r.left > visibleRect.right) continue;
      if (crateImg != null) {
        _drawSprite(canvas, crateImg, Rect.fromLTWH(r.left, r.top, r.width, r.height));
      }
    }
  }

  void _drawCrushersAndFallingBlocks(Canvas canvas, Rect visibleRect) {
    for (final cr in level.crushers) {
      if (cr.x + cr.width < visibleRect.left || cr.x > visibleRect.right) continue;
      final ty = cr.headTopAt(elapsedTime);
      final railPaint = Paint()..color = const Color(0xFFB4BCC6);
      canvas.drawRect(Rect.fromLTWH(cr.x + cr.width * 0.25, 0, 8, ty + 4), railPaint);
      canvas.drawRect(Rect.fromLTWH(cr.x + cr.width * 0.65, 0, 8, ty + 4), railPaint);

      final body = RRect.fromRectAndRadius(
        Rect.fromLTWH(cr.x, ty, cr.width, cr.headHeight),
        const Radius.circular(4),
      );
      canvas.drawRRect(body, Paint()..color = const Color(0xFF7A4824));
      canvas.drawRRect(body, _inkPaint);

      const count = 6;
      final spikeW = (cr.width - 8) / count;
      for (int i = 0; i < count; i++) {
        final sx = cr.x + 4 + i * spikeW;
        final tri = Path()
          ..moveTo(sx, ty + cr.headHeight)
          ..lineTo(sx + spikeW * 0.5, ty + cr.headHeight + 13)
          ..lineTo(sx + spikeW, ty + cr.headHeight)
          ..close();
        canvas.drawPath(tri, Paint()..color = const Color(0xFFD6DDE6));
        canvas.drawPath(tri, _inkPaint);
      }
    }
  }

  void _drawHazards(Canvas canvas, Rect visibleRect) {
    for (final hazard in level.hazards) {
      if (hazard.type == HazardType.spikes) {
        final h = hazard.bounds;
        if (h.right < visibleRect.left ||
            h.left > visibleRect.right ||
            h.bottom < visibleRect.top ||
            h.top > visibleRect.bottom) {
          continue;
        }
        final numSpikes = math.max(2, (h.width / 16.0).floor());
        final spikeW = h.width / numSpikes;
        for (int i = 0; i < numSpikes; i++) {
          final sx = h.left + i * spikeW;
          final path = Path()
            ..moveTo(sx, h.bottom)
            ..lineTo(sx + spikeW * 0.5, h.top)
            ..lineTo(sx + spikeW, h.bottom)
            ..close();
          canvas.drawPath(path, Paint()..color = const Color(0xFFE0C896));
          canvas.drawPath(path, _inkPaint);
        }
      } else {
        final center = hazard.getCurrentCenter(elapsedTime);
        final radius = hazard.bounds.width / 2.0;
        if (center.x + radius < visibleRect.left || center.x - radius > visibleRect.right) {
          continue;
        }
        _drawTikiSpriteAt(canvas, Offset(center.x, center.y), radius * 2.3);
      }
    }
  }

  void _drawTikiSpriteAt(Canvas canvas, Offset center, double size) {
    final frame = ((elapsedTime * 6.0).floor()) % 3;
    final img = atlas['tiki_enemy_$frame'];
    if (img != null) {
      _drawSprite(canvas, img, Rect.fromCenter(center: center, width: size, height: size));
    }
  }

  void _drawEnemies(Canvas canvas, Rect visibleRect) {
    for (final e in level.enemies) {
      final center = e.centerAt(elapsedTime);
      if (center.x + e.size < visibleRect.left || center.x - e.size > visibleRect.right) {
        continue;
      }
      if (e.kind == BounceEnemyKind.angryCrate) {
        final crate = atlas['crate'];
        if (crate != null) {
          _drawSprite(
            canvas,
            crate,
            Rect.fromCenter(center: Offset(center.x, center.y), width: e.size * 1.1, height: e.size * 1.1),
          );
        }
        for (final ex in [center.x - 6.0, center.x + 6.0]) {
          canvas.drawCircle(Offset(ex, center.y - 3), 3.0, Paint()..color = const Color(0xFFFF3B30));
        }
      } else {
        _drawTikiSpriteAt(canvas, Offset(center.x, center.y), e.size * 1.35);
      }
    }
  }

  void _drawCheckpoints(Canvas canvas, Rect visibleRect) {
    for (final cp in level.checkpoints) {
      if (cp.position.x + 25 < visibleRect.left || cp.position.x - 25 > visibleRect.right) {
        continue;
      }
      canvas.drawRect(
        Rect.fromLTWH(cp.position.x - 2.5, cp.position.y - 44.0, 5.0, 44.0),
        Paint()..color = const Color(0xFF7B5A38),
      );
      final flagCol = cp.isActivated ? const Color(0xFF42E238) : const Color(0xFFE53935);
      final flag = Path()
        ..moveTo(cp.position.x + 2.5, cp.position.y - 42.0)
        ..lineTo(cp.position.x + 28.0, cp.position.y - 32.0)
        ..lineTo(cp.position.x + 2.5, cp.position.y - 22.0)
        ..close();
      canvas.drawPath(flag, Paint()..color = flagCol);
      canvas.drawPath(flag, _inkPaint);
    }
  }

  void _drawCollectibles(Canvas canvas, Rect visibleRect) {
    final starImg = atlas['star'];
    for (final c in level.collectibles) {
      if (c.isCollected) continue;
      if (c.position.x + 25 < visibleRect.left || c.position.x - 25 > visibleRect.right) {
        continue;
      }
      final bobY = math.sin(elapsedTime * 3.5 + c.position.x * 0.05) * 4.0;
      final center = Offset(c.position.x, c.position.y + bobY);
      if (c.type == CollectibleType.star && starImg != null) {
        _drawSprite(canvas, starImg, Rect.fromCenter(center: center, width: 32.0, height: 32.0));
      } else {
        // Shaded gold coin with inner rim and glint (no flat circle)
        canvas.drawCircle(center, 11.5, Paint()..color = const Color(0xFFFFD428));
        canvas.drawCircle(center, 8.2, Paint()..color = const Color(0xFFF2A400));
        canvas.drawCircle(center + const Offset(-3.2, -3.2), 2.5, Paint()..color = const Color(0xFFFFF7B8));
        canvas.drawCircle(center, 11.5, _inkPaint);
      }
    }
  }

  void _drawExitPortal(Canvas canvas, Rect visibleRect) {
    final ex = level.exitPortal.position.x;
    final ey = level.exitPortal.position.y;
    if (ex + 50 < visibleRect.left || ex - 50 > visibleRect.right) return;
    final arch = atlas['arch_mossy'];
    if (arch != null) {
      _drawSprite(canvas, arch, Rect.fromCenter(center: Offset(ex, ey - 32), width: 92, height: 108));
    }
    final glow = 0.45 + 0.25 * math.sin(elapsedTime * 5.0);
    canvas.drawOval(
      Rect.fromCenter(center: Offset(ex, ey - 18), width: 38, height: 54),
      Paint()..color = const Color(0xFF42F59B).withValues(alpha: glow),
    );
  }

  void _drawParticles(Canvas canvas, Rect visibleRect) {
    for (final p in particles) {
      if (!p.isAlive) continue;
      if (p.position.x < visibleRect.left || p.position.x > visibleRect.right) continue;
      canvas.drawCircle(
        Offset(p.position.x, p.position.y),
        p.currentRadius,
        Paint()..color = p.color.withValues(alpha: p.alpha),
      );
    }
  }

  @override
  bool shouldRepaint(covariant BounceSpriteWorldPainter oldDelegate) {
    return oldDelegate.elapsedTime != elapsedTime ||
        oldDelegate.ball.position.x != ball.position.x ||
        oldDelegate.ball.position.y != ball.position.y ||
        oldDelegate.ball.rotation != ball.rotation ||
        oldDelegate.cameraOffset.x != cameraOffset.x ||
        oldDelegate.cameraOffset.y != cameraOffset.y ||
        oldDelegate.level.levelNumber != level.levelNumber ||
        oldDelegate.isInvulnerable != isInvulnerable ||
        oldDelegate.particles.length != particles.length;
  }
}
