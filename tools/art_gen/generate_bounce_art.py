"""
Original 2D Cartoon Jungle-Temple Art Pipeline for Bounce / Roll Quest.
Generates 4x-supersampled, LANCZOS-downsampled PNG sprites into assets/bounce/art/.
All artwork is 100% procedurally drawn from scratch using Pillow (no external assets).
"""

import math
import os
import random
from PIL import Image, ImageDraw, ImageFilter

OUT_DIR = os.path.join(
    os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__)))),
    "assets",
    "bounce",
    "art",
)

SS = 4  # 4x supersampling factor
INK = (30, 22, 13, 255)
INK_SOFT = (42, 32, 20, 255)


def new_canvas(w: int, h: int) -> tuple[Image.Image, ImageDraw.ImageDraw]:
    img = Image.new("RGBA", (w * SS, h * SS), (0, 0, 0, 0))
    return img, ImageDraw.Draw(img, "RGBA")


def finish(img: Image.Image, w: int, h: int, name: str) -> None:
    out = img.resize((w, h), Image.Resampling.LANCZOS)
    path = os.path.join(OUT_DIR, name)
    out.save(path, "PNG", optimize=True)


def s(val: float) -> float:
    return val * SS


def si(val: float) -> int:
    return int(round(val * SS))


def draw_poly_outline(
    draw: ImageDraw.ImageDraw,
    pts: list[tuple[float, float]],
    fill: tuple[int, int, int, int],
    outline: tuple[int, int, int, int] = INK,
    width: float = 3.0,
) -> None:
    spts = [(s(x), s(y)) for x, y in pts]
    draw.polygon(spts, fill=fill)
    w = max(2, si(width))
    draw.line(spts + [spts[0]], fill=outline, width=w, joint="curve")


def draw_rrect(
    draw: ImageDraw.ImageDraw,
    box: tuple[float, float, float, float],
    radius: float,
    fill: tuple[int, int, int, int],
    outline: tuple[int, int, int, int] | None = INK,
    width: float = 3.0,
) -> None:
    sbox = (s(box[0]), s(box[1]), s(box[2]), s(box[3]))
    draw.rounded_rectangle(
        sbox,
        radius=s(radius),
        fill=fill,
        outline=outline,
        width=si(width) if outline else 0,
    )


def draw_ellipse(
    draw: ImageDraw.ImageDraw,
    box: tuple[float, float, float, float],
    fill: tuple[int, int, int, int],
    outline: tuple[int, int, int, int] | None = None,
    width: float = 3.0,
) -> None:
    sbox = (s(box[0]), s(box[1]), s(box[2]), s(box[3]))
    draw.ellipse(sbox, fill=fill, outline=outline, width=si(width) if outline else 0)


# ---------------------------------------------------------------------------
# 1. SKY ELEMENTS: SUN & CLOUDS
# ---------------------------------------------------------------------------

def gen_sun() -> None:
    w, h = 192, 192
    img, draw = new_canvas(w, h)
    cx, cy = w / 2, h / 2
    for i in range(14, 0, -1):
        r = 26 + i * 4.8
        alpha = int(200 * ((1.0 - i / 15.0) ** 1.8))
        draw_ellipse(
            draw,
            (cx - r, cy - r, cx + r, cy + r),
            fill=(255, 252, 210, alpha),
        )
    draw_ellipse(draw, (cx - 28, cy - 28, cx + 28, cy + 28), fill=(255, 252, 224, 245))
    draw_ellipse(draw, (cx - 20, cy - 20, cx + 20, cy + 20), fill=(255, 255, 248, 255))
    finish(img, w, h, "sun.png")


def gen_cloud(variant: int) -> None:
    w, h = 280, 140
    img, draw = new_canvas(w, h)
    puffs_map = {
        1: [(78, 86, 36), (118, 62, 46), (166, 68, 42), (206, 88, 32), (140, 90, 38)],
        2: [(64, 90, 32), (105, 68, 42), (152, 54, 48), (198, 72, 38), (226, 92, 28)],
        3: [(84, 88, 34), (128, 60, 46), (178, 74, 38), (138, 92, 34)],
    }
    puffs = puffs_map[variant]
    outline_col = (145, 226, 255, 175)
    # Outer soft outline pass
    for px, py, pr in puffs:
        draw_ellipse(
            draw,
            (px - pr - 2.5, py - pr - 2.5, px + pr + 2.5, py + pr + 2.5),
            fill=outline_col,
        )
    # Sky-blue underside shadow pass
    for px, py, pr in puffs:
        draw_ellipse(
            draw,
            (px - pr, py - pr + 3, px + pr, py + pr + 3),
            fill=(212, 245, 255, 240),
        )
    # Bright white body pass
    for px, py, pr in puffs:
        draw_ellipse(
            draw,
            (px - pr + 2, py - pr, px + pr - 2, py + pr - 5),
            fill=(248, 253, 255, 218),
        )
    finish(img, w, h, f"cloud_{variant}.png")


# ---------------------------------------------------------------------------
# 2. PARALLAX FOLIAGE LAYERS (TILEABLE 1024x220)
# ---------------------------------------------------------------------------

def gen_foliage_layers() -> None:
    w, h = 1024, 220

    # Far foliage: soft misty cyan-green jungle canopy silhouette
    img, draw = new_canvas(w, h)
    rng = random.Random(101)
    for x in range(-40, w + 80, 62):
        r = rng.randint(44, 72)
        cy = 134 + rng.randint(-16, 16)
        for ox in (0, w, -w):
            draw_ellipse(
                draw,
                (x + ox - r, cy - r, x + ox + r, cy + r),
                fill=(136, 224, 216, 135),
            )
    draw.rectangle((0, s(144), s(w), s(h)), fill=(136, 224, 216, 135))
    finish(img, w, h, "foliage_far.png")

    # Mid foliage: richer cartoon jungle bushes with dark outlines
    img2, draw2 = new_canvas(w, h)
    rng2 = random.Random(202)
    lobes = []
    for x in range(0, w, 64):
        r = rng2.randint(36, 54)
        cy = 136 + rng2.randint(-14, 14)
        lobes.append((x, cy, r))
    # Outline pass
    for x, cy, r in lobes:
        for ox in (0, w, -w):
            draw_ellipse(
                draw2,
                (x + ox - r - 3, cy - r - 3, x + ox + r + 3, cy + r + 3),
                fill=(24, 46, 18, 235),
            )
    # Shadow green pass
    for x, cy, r in lobes:
        for ox in (0, w, -w):
            draw_ellipse(
                draw2,
                (x + ox - r, cy - r, x + ox + r, cy + r),
                fill=(38, 134, 34, 255),
            )
    draw2.rectangle((0, s(142), s(w), s(h)), fill=(38, 134, 34, 255))
    # Mid & highlight lobes
    for x, cy, r in lobes:
        for ox in (0, w, -w):
            draw_ellipse(
                draw2,
                (x + ox - r * 0.85, cy - r * 0.92, x + ox + r * 0.85, cy + r * 0.65),
                fill=(66, 188, 46, 255),
            )
            draw_ellipse(
                draw2,
                (x + ox - r * 0.55, cy - r * 0.82, x + ox + r * 0.45, cy + r * 0.15),
                fill=(108, 224, 68, 220),
            )
    finish(img2, w, h, "foliage_mid.png")


# ---------------------------------------------------------------------------
# 3. GROUND & PLATFORMS (SANDSTONE BRICK + MAYAN GLYPH FRIEZE)
# ---------------------------------------------------------------------------

def _draw_glyph_cell(draw: ImageDraw.ImageDraw, x: float, y: float, cell: float, idx: int) -> None:
    pad = 3.5
    gx, gy = x + pad, y + pad
    gw = cell - pad * 2
    dark = (88, 66, 36, 255)
    hi = (192, 162, 108, 255)
    draw_rrect(draw, (gx, gy, gx + gw, gy + gw), 2.5, fill=(138, 110, 68, 255), outline=dark, width=1.6)
    cx, cy = gx + gw / 2, gy + gw / 2
    kind = idx % 4
    if kind == 0:
        draw_rrect(draw, (cx - 4.5, cy - 4.5, cx + 4.5, cy + 4.5), 1.5, fill=hi, outline=dark, width=1.4)
        draw_ellipse(draw, (cx - 2, cy - 2, cx + 2, cy + 2), fill=dark)
    elif kind == 1:
        draw_ellipse(draw, (cx - 5, cy - 5, cx + 5, cy + 5), fill=hi, outline=dark, width=1.4)
        draw_ellipse(draw, (cx - 2.2, cy - 2.2, cx + 2.2, cy + 2.2), fill=dark)
    elif kind == 2:
        pts = [(cx - 5, cy - 3), (cx + 5, cy - 3), (cx + 5, cy + 3), (cx - 2, cy + 3)]
        draw.line([(s(px), s(py)) for px, py in pts], fill=dark, width=si(1.8))
    else:
        draw.line([(s(cx - 5), s(cy)), (s(cx + 5), s(cy))], fill=dark, width=si(1.8))
        draw.line([(s(cx), s(cy - 5)), (s(cx), s(cy + 5))], fill=dark, width=si(1.8))


def _draw_brick_body(
    draw: ImageDraw.ImageDraw,
    x0: float,
    y0: float,
    w: float,
    h: float,
    seed: int,
    tile_x: bool = False,
) -> None:
    rng = random.Random(seed)
    brick_h = 28.0
    brick_w = 56.0
    shades = [
        (202, 172, 116, 255),
        (184, 152, 98, 255),
        (166, 134, 82, 255),
        (194, 162, 108, 255),
    ]
    rows = int(math.ceil(h / brick_h)) + 1
    for r in range(rows):
        by = y0 + r * brick_h
        if by >= y0 + h:
            break
        bh = min(brick_h, y0 + h - by)
        offset = (brick_w * 0.5) if (r % 2 == 1) else 0.0
        cols = int(math.ceil((w + brick_w) / brick_w))
        for c in range(-1, cols):
            bx = x0 + c * brick_w + offset
            if bx + brick_w <= x0 or bx >= x0 + w:
                continue
            col = shades[(r * 7 + c * 3 + rng.randint(0, 2)) % len(shades)]
            draw_rrect(draw, (bx, by, bx + brick_w, by + bh), 2.5, fill=col, outline=INK, width=2.2)
            # Top bevel highlight inside brick
            draw.line(
                [(s(bx + 4), s(by + 3)), (s(bx + brick_w - 4), s(by + 3))],
                fill=(232, 206, 156, 170),
                width=si(2.0),
            )
            # Occasional diagonal crack
            if (r + c) % 3 == 0 and bh > 16:
                cx = bx + brick_w * 0.65
                draw.line(
                    [(s(cx), s(by + 2)), (s(cx - 5), s(by + 11)), (s(cx + 2), s(by + 17))],
                    fill=INK,
                    width=si(1.6),
                )


def gen_ground_and_platforms() -> None:
    # 1. Tileable ground_tile.png (256x256)
    w, h = 256, 256
    img, draw = new_canvas(w, h)
    # Brick body below frieze
    _draw_brick_body(draw, 0, 44, w, h - 44, seed=11, tile_x=True)
    # Top cap slabs
    for x in range(0, w, 64):
        draw_rrect(draw, (x, 2, x + 64, 20), 3.0, fill=(226, 204, 158, 255), outline=INK, width=2.4)
        draw.line([(s(x + 4), s(5)), (s(x + 60), s(5))], fill=(248, 234, 198, 220), width=si(2.2))
    # Glyph frieze band (y=20..44)
    draw.rectangle((0, s(20), s(w), s(44)), fill=(154, 124, 78, 255))
    draw.line([(0, s(20)), (s(w), s(20))], fill=INK, width=si(2.4))
    draw.line([(0, s(44)), (s(w), s(44))], fill=INK, width=si(2.4))
    for i, x in enumerate(range(0, w, 24)):
        _draw_glyph_cell(draw, x, 20, 24, i)
    finish(img, w, h, "ground_tile.png")

    # 2. Floating stone platform (256x80)
    pw, ph = 256, 80
    img_p, draw_p = new_canvas(pw, ph)
    draw_rrect(draw_p, (2, 2, pw - 2, ph - 2), 8, fill=(176, 144, 92, 255), outline=None)
    _draw_brick_body(draw_p, 4, 40, pw - 8, ph - 44, seed=22)
    for x in range(4, pw - 16, 62):
        sw = min(62, pw - 4 - x)
        draw_rrect(draw_p, (x, 3, x + sw, 19), 3, fill=(228, 206, 160, 255), outline=INK, width=2.2)
    draw_rrect(draw_p, (4, 19, pw - 4, 41), 0, fill=(154, 124, 78, 255), outline=INK, width=2.2)
    for i, x in enumerate(range(6, pw - 22, 22)):
        _draw_glyph_cell(draw_p, x, 19, 22, i + 2)
    draw_rrect(draw_p, (2, 2, pw - 2, ph - 2), 8, fill=None, outline=INK, width=3.2)
    finish(img_p, pw, ph, "platform_stone.png")

    # 3. Moving stone-and-bronze platform (256x56)
    mw, mh = 256, 56
    img_m, draw_m = new_canvas(mw, mh)
    draw_rrect(draw_m, (2, 2, mw - 2, mh - 2), 10, fill=(182, 138, 76, 255), outline=INK, width=3.2)
    draw_rrect(draw_m, (6, 6, mw - 6, 18), 5, fill=(232, 204, 142, 255), outline=INK, width=2.0)
    for i, x in enumerate(range(22, mw - 38, 22)):
        _draw_glyph_cell(draw_m, x, 22, 22, i + 1)
    # Bronze end rivets
    for rx in (12, mw - 12):
        draw_ellipse(draw_m, (rx - 6, mh / 2 - 6, rx + 6, mh / 2 + 6), fill=(222, 178, 76, 255), outline=INK, width=2.0)
    finish(img_m, mw, mh, "platform_moving.png")

    # 4. Collapsing cracked platform (256x56)
    cw, ch = 256, 56
    img_c, draw_c = new_canvas(cw, ch)
    draw_rrect(draw_c, (2, 2, cw - 2, ch - 2), 8, fill=(166, 146, 122, 255), outline=INK, width=3.2)
    draw_rrect(draw_c, (6, 6, cw - 6, 16), 4, fill=(208, 190, 164, 255), outline=INK, width=2.0)
    for cx in (64, 128, 192):
        draw.line if False else None
        draw_c.line(
            [(s(cx), s(4)), (s(cx - 8), s(24)), (s(cx + 6), s(38)), (s(cx - 4), s(ch - 4))],
            fill=INK,
            width=si(2.6),
        )
    finish(img_c, cw, ch, "platform_collapsing.png")


# ---------------------------------------------------------------------------
# 4. TEMPLE DECOR: MOSSY ARCH, TIKI PILLARS, BOULDERS, BUSHES
# ---------------------------------------------------------------------------

def gen_arch_mossy() -> None:
    w, h = 360, 420
    img, draw = new_canvas(w, h)
    cx = w / 2
    col_hi = (196, 166, 120, 255)
    col_mid = (164, 134, 92, 255)
    col_sh = (122, 96, 64, 255)

    # Left and right stone columns (blocks)
    for side_x in (28, w - 98):
        for i in range(6):
            by = 170 + i * 40
            shade = col_mid if i % 2 == 0 else col_sh
            draw_rrect(draw, (side_x, by, side_x + 70, by + 38), 6, fill=shade, outline=INK, width=3.2)
            draw.line([(s(side_x + 8), s(by + 5)), (s(side_x + 60), s(by + 5))], fill=col_hi, width=si(2.4))
            if i % 2 == 1:
                draw.line(
                    [(s(side_x + 48), s(by + 2)), (s(side_x + 42), s(by + 18)), (s(side_x + 54), s(by + 28))],
                    fill=INK,
                    width=si(2.0),
                )

    # Arch voussoir stones along semicircle
    outer_r = 152
    inner_r = 84
    arch_cy = 172
    segs = 9
    for i in range(segs):
        a0 = math.pi + (i / segs) * math.pi
        a1 = math.pi + ((i + 1) / segs) * math.pi
        p1 = (cx + math.cos(a0) * inner_r, arch_cy + math.sin(a0) * inner_r)
        p2 = (cx + math.cos(a0) * outer_r, arch_cy + math.sin(a0) * outer_r)
        p3 = (cx + math.cos(a1) * outer_r, arch_cy + math.sin(a1) * outer_r)
        p4 = (cx + math.cos(a1) * inner_r, arch_cy + math.sin(a1) * inner_r)
        shade = col_hi if i in (3, 4, 5) else (col_mid if i % 2 == 0 else col_sh)
        draw_poly_outline(draw, [p1, p2, p3, p4], fill=shade, outline=INK, width=3.2)

    # Hanging green vines draping inside the arch
    vine_xs = [115, 146, 182, 214, 245]
    vine_lens = [118, 86, 134, 96, 112]
    for vx, vlen in zip(vine_xs, vine_lens):
        vy0 = 104 if abs(vx - cx) < 40 else 128
        pts = []
        for step in range(8):
            t = step / 7.0
            px = vx + math.sin(t * 4.5 + vx) * 8.0
            py = vy0 + t * vlen
            pts.append((s(px), s(py)))
        draw.line(pts, fill=INK, width=si(5.5), joint="curve")
        draw.line(pts, fill=(84, 198, 48, 255), width=si(2.8), joint="curve")
        for step in range(1, 7, 2):
            lx, ly = pts[step][0] / SS, pts[step][1] / SS
            draw_poly_outline(
                draw,
                [(lx, ly), (lx + 11, ly + 4), (lx + 4, ly + 11)],
                fill=(92, 218, 50, 255),
                outline=INK,
                width=2.0,
            )

    # Lush green moss cap draped over top of arch
    moss_blobs = [
        (76, 84, 34), (112, 56, 40), (154, 42, 44), (198, 42, 44), (242, 58, 40), (282, 84, 34),
        (56, 114, 26), (304, 114, 26),
    ]
    for mx, my, mr in moss_blobs:
        draw_ellipse(draw, (mx - mr - 3, my - mr - 3, mx + mr + 3, my + mr + 3), fill=INK)
    for mx, my, mr in moss_blobs:
        draw_ellipse(draw, (mx - mr, my - mr, mx + mr, my + mr), fill=(46, 176, 36, 255))
    for mx, my, mr in moss_blobs:
        draw_ellipse(draw, (mx - mr * 0.78, my - mr * 0.85, mx + mr * 0.72, my + mr * 0.35), fill=(84, 224, 54, 255))

    finish(img, w, h, "arch_mossy.png")


def gen_tiki_pillar(variant: int) -> None:
    w, h = 136, 230
    img, draw = new_canvas(w, h)
    # Top stone column cap
    draw_rrect(draw, (22, 6, w - 22, 42), 5, fill=(168, 138, 96, 255), outline=INK, width=3.2)
    draw_rrect(draw, (28, 10, w - 28, 22), 3, fill=(202, 172, 126, 255), outline=None)

    # Carved green Tiki statue body
    tiki_dark = (78, 104, 66, 255)
    tiki_mid = (106, 138, 88, 255)
    tiki_hi = (138, 174, 116, 255)

    # Base pedestal
    draw_rrect(draw, (14, h - 30, w - 14, h - 6), 5, fill=tiki_dark, outline=INK, width=3.2)
    # Torso / arms block
    draw_rrect(draw, (20, 126, w - 20, h - 26), 8, fill=tiki_mid, outline=INK, width=3.2)
    # Carved folded arms
    draw_rrect(draw, (14, 146, 52, 180), 6, fill=tiki_hi, outline=INK, width=2.8)
    draw_rrect(draw, (w - 52, 146, w - 14, 180), 6, fill=tiki_hi, outline=INK, width=2.8)
    # Head block
    draw_rrect(draw, (16, 38, w - 16, 134), 10, fill=tiki_mid, outline=INK, width=3.4)
    draw_rrect(draw, (24, 42, w - 24, 62), 6, fill=tiki_hi, outline=INK, width=2.2)

    # Brow ridge
    if variant == 1:
        draw_poly_outline(
            draw,
            [(24, 64), (68, 74), (112, 64), (112, 78), (68, 84), (24, 78)],
            fill=tiki_dark,
            outline=INK,
            width=2.6,
        )
    else:
        draw_rrect(draw, (24, 62, w - 24, 76), 4, fill=tiki_dark, outline=INK, width=2.6)

    # Carved eyes
    for ex in (44, w - 44):
        draw_ellipse(draw, (ex - 11, 78, ex + 11, 96), fill=(196, 222, 172, 255), outline=INK, width=2.6)
        draw_ellipse(draw, (ex - 4, 83, ex + 4, 91), fill=INK)

    # Wide carved nose
    draw_poly_outline(
        draw,
        [(62, 82), (74, 82), (80, 106), (56, 106)],
        fill=tiki_hi,
        outline=INK,
        width=2.4,
    )

    # Carved mouth with blocky teeth
    draw_rrect(draw, (38, 110, w - 38, 128), 4, fill=(48, 62, 40, 255), outline=INK, width=2.6)
    for tx in range(46, w - 46, 14):
        draw_rrect(draw, (tx, 113, tx + 10, 125), 2, fill=(184, 206, 162, 255), outline=INK, width=1.6)

    finish(img, w, h, f"pillar_tiki_{variant}.png")


def gen_boulder_stack() -> None:
    w, h = 260, 220
    img, draw = new_canvas(w, h)
    blocks = [
        (16, 152, 92, 210, (164, 132, 88, 255)),
        (86, 146, 178, 210, (182, 150, 102, 255)),
        (170, 154, 244, 210, (148, 118, 76, 255)),
        (46, 100, 134, 154, (192, 160, 112, 255)),
        (128, 96, 216, 152, (166, 134, 90, 255)),
        (86, 48, 174, 102, (186, 154, 106, 255)),
        (106, 16, 156, 54, (202, 172, 122, 255)),
    ]
    for x0, y0, x1, y1, col in blocks:
        draw_rrect(draw, (x0, y0, x1, y1), 10, fill=col, outline=INK, width=3.2)
        draw.line([(s(x0 + 8), s(y0 + 6)), (s(x1 - 10), s(y0 + 6))], fill=(228, 202, 152, 180), width=si(2.4))
    # Green moss tuft on boulder
    draw_ellipse(draw, (172, 86, 224, 112), fill=(58, 188, 42, 255), outline=INK, width=2.6)
    draw_ellipse(draw, (180, 88, 212, 104), fill=(102, 232, 64, 255))
    finish(img, w, h, "boulder_stack.png")


def gen_bushes_and_tufts() -> None:
    for variant in (1, 2):
        w, h = 180, 100
        img, draw = new_canvas(w, h)
        lobes = [(46, 64, 30), (88, 46, 38), (132, 62, 30)] if variant == 1 else [(50, 62, 32), (96, 50, 36), (138, 68, 26)]
        for bx, by, br in lobes:
            draw_ellipse(draw, (bx - br - 3, by - br - 3, bx + br + 3, by + br + 3), fill=INK)
        for bx, by, br in lobes:
            draw_ellipse(draw, (bx - br, by - br, bx + br, by + br), fill=(36, 146, 32, 255))
        for bx, by, br in lobes:
            draw_ellipse(draw, (bx - br * 0.85, by - br * 0.88, bx + br * 0.78, by + br * 0.55), fill=(76, 206, 52, 255))
            draw_ellipse(draw, (bx - br * 0.52, by - br * 0.76, bx + br * 0.35, by + br * 0.08), fill=(118, 238, 78, 220))
        finish(img, w, h, f"bush_{variant}.png")

    # Moss tuft
    mw, mh = 96, 40
    img_m, draw_m = new_canvas(mw, mh)
    for mx, my, mr in [(24, 24, 14), (48, 18, 18), (72, 24, 14)]:
        draw_ellipse(draw_m, (mx - mr - 2.5, my - mr - 2.5, mx + mr + 2.5, my + mr + 2.5), fill=INK)
    for mx, my, mr in [(24, 24, 14), (48, 18, 18), (72, 24, 14)]:
        draw_ellipse(draw_m, (mx - mr, my - mr, mx + mr, my + mr), fill=(64, 198, 46, 255))
    finish(img_m, mw, mh, "moss_tuft.png")

    # Grass tuft
    gw, gh = 72, 48
    img_g, draw_g = new_canvas(gw, gh)
    blades = [
        [(22, 44), (10, 12), (28, 36)],
        [(32, 44), (36, 6), (42, 44)],
        [(44, 44), (62, 14), (52, 44)],
    ]
    for b in blades:
        draw_poly_outline(draw_g, b, fill=(78, 212, 52, 255), outline=INK, width=2.4)
    finish(img_g, gw, gh, "grass_tuft.png")


# ---------------------------------------------------------------------------
# 5. INTERACTIVE OBJECTS: CRATE, ROTATING CROSS, ROPE, TIKI ENEMY, STAR, HEART
# ---------------------------------------------------------------------------

def gen_crate() -> None:
    w, h = 128, 128
    img, draw = new_canvas(w, h)
    draw_rrect(draw, (4, 4, w - 4, h - 4), 8, fill=(138, 96, 58, 255), outline=INK, width=3.5)
    # Inner recessed panel
    draw_rrect(draw, (18, 18, w - 18, h - 18), 4, fill=(112, 74, 42, 255), outline=INK, width=2.6)
    # Diagonal brace
    draw_poly_outline(
        draw,
        [(20, 96), (96, 20), (108, 32), (32, 108)],
        fill=(166, 120, 74, 255),
        outline=INK,
        width=2.6,
    )
    # Outer frame highlight
    draw.line([(s(10), s(8)), (s(w - 10), s(8))], fill=(204, 158, 108, 180), width=si(2.5))
    # Corner nails
    for nx, ny in [(11, 11), (w - 11, 11), (11, h - 11), (w - 11, h - 11)]:
        draw_ellipse(draw, (nx - 3.5, ny - 3.5, nx + 3.5, ny + 3.5), fill=(62, 44, 28, 255), outline=INK, width=1.6)
    finish(img, w, h, "crate.png")


def gen_rotating_cross_and_rope() -> None:
    w, h = 256, 256
    img, draw = new_canvas(w, h)
    cx, cy = w / 2, h / 2
    arm_half = 112
    arm_t = 15
    # Vertical and horizontal beams
    draw_rrect(draw, (cx - arm_t, cy - arm_half, cx + arm_t, cy + arm_half), 12, fill=(142, 92, 54, 255), outline=INK, width=3.4)
    draw_rrect(draw, (cx - arm_half, cy - arm_t, cx + arm_half, cy + arm_t), 12, fill=(158, 106, 64, 255), outline=INK, width=3.4)
    # Metal caps at 4 tips
    caps = [
        (cx - arm_t, cy - arm_half, cx + arm_t, cy - arm_half + 20),
        (cx - arm_t, cy + arm_half - 20, cx + arm_t, cy + arm_half),
        (cx - arm_half, cy - arm_t, cx - arm_half + 20, cy + arm_t),
        (cx + arm_half - 20, cy - arm_t, cx + arm_half, cy + arm_t),
    ]
    for cbox in caps:
        draw_rrect(draw, cbox, 8, fill=(176, 182, 190, 255), outline=INK, width=2.8)
    # Central hub
    draw_ellipse(draw, (cx - 22, cy - 22, cx + 22, cy + 22), fill=(178, 128, 82, 255), outline=INK, width=3.2)
    draw_ellipse(draw, (cx - 9, cy - 9, cx + 9, cy + 9), fill=(58, 42, 28, 255))
    finish(img, w, h, "rotating_cross.png")

    # Tileable rope strip
    rw, rh = 128, 24
    img_r, draw_r = new_canvas(rw, rh)
    draw_rrect(draw_r, (0, 5, rw, rh - 5), 4, fill=(166, 124, 72, 255), outline=INK, width=2.8)
    for rx in range(0, rw + 16, 16):
        draw_r.line([(s(rx), s(5)), (s(rx + 10), s(rh - 5))], fill=INK, width=si(2.2))
    finish(img_r, rw, rh, "rope_tile.png")


def gen_tiki_enemy() -> None:
    w, h = 144, 144
    cx, cy = w / 2, h / 2
    for frame in range(3):
        img, draw = new_canvas(w, h)
        # Fiery sun/feather rays
        num_rays = 14
        rot_offset = frame * 0.14
        for i in range(num_rays):
            ang = (i / num_rays) * math.pi * 2 + rot_offset
            r_len = 58 + (4 if (i + frame) % 2 == 0 else -2)
            tip = (cx + math.cos(ang) * r_len, cy + math.sin(ang) * r_len)
            b1 = (cx + math.cos(ang - 0.22) * 32, cy + math.sin(ang - 0.22) * 32)
            b2 = (cx + math.cos(ang + 0.22) * 32, cy + math.sin(ang + 0.22) * 32)
            col = (255, 212, 46, 255) if i % 2 == 0 else (246, 114, 34, 255)
            draw_poly_outline(draw, [b1, tip, b2], fill=col, outline=INK, width=2.4)

        # Carved wooden tiki mask face
        draw_rrect(draw, (cx - 26, cy - 32, cx + 26, cy + 32), 10, fill=(154, 108, 66, 255), outline=INK, width=3.2)
        draw_rrect(draw, (cx - 22, cy - 28, cx + 22, cy - 12), 4, fill=(184, 136, 86, 255), outline=None)
        # Angry brow
        draw_poly_outline(
            draw,
            [(cx - 20, cy - 16), (cx, cy - 8), (cx + 20, cy - 16), (cx + 20, cy - 8), (cx, cy - 2), (cx - 20, cy - 8)],
            fill=(102, 66, 36, 255),
            outline=INK,
            width=2.2,
        )
        # Glowing eyes
        eye_col = (255, 242, 112, 255) if frame != 1 else (255, 198, 64, 255)
        for ex in (cx - 11, cx + 11):
            draw_ellipse(draw, (ex - 6.5, cy - 4, ex + 6.5, cy + 8), fill=eye_col, outline=INK, width=2.2)
            draw_ellipse(draw, (ex - 2.2, cy, ex + 2.2, cy + 4.4), fill=INK)
        # Grimacing mouth
        mouth_h = 12 + (frame % 2) * 3
        draw_rrect(draw, (cx - 15, cy + 12, cx + 15, cy + 12 + mouth_h), 4, fill=(48, 26, 14, 255), outline=INK, width=2.2)
        finish(img, w, h, f"tiki_enemy_{frame}.png")


def gen_star_and_hearts() -> None:
    # Star
    w, h = 96, 96
    img, draw = new_canvas(w, h)
    cx, cy = w / 2, h / 2
    pts = []
    for i in range(10):
        ang = -math.pi / 2 + i * math.pi / 5
        r = 38 if i % 2 == 0 else 18
        pts.append((cx + math.cos(ang) * r, cy + math.sin(ang) * r))
    draw_poly_outline(draw, pts, fill=(255, 206, 36, 255), outline=(104, 58, 4, 255), width=3.2)
    # Inner bright star
    pts_in = []
    for i in range(10):
        ang = -math.pi / 2 + i * math.pi / 5
        r = 28 if i % 2 == 0 else 13
        pts_in.append((cx + math.cos(ang) * r, cy + math.sin(ang) * r))
    draw_poly_outline(draw, pts_in, fill=(255, 236, 94, 255), outline=(255, 236, 94, 255), width=1.0)
    draw_ellipse(draw, (cx - 12, cy - 16, cx + 2, cy - 4), fill=(255, 255, 236, 210))
    finish(img, w, h, "star.png")

    # Hearts (full and empty)
    for empty in (False, True):
        hw, hh = 64, 64
        img_h, draw_h = new_canvas(hw, hh)
        hpts = [
            (32, 54), (10, 34), (8, 20), (18, 11), (28, 14),
            (32, 21), (36, 14), (46, 11), (56, 20), (54, 34),
        ]
        fill_c = (94, 78, 62, 255) if empty else (232, 38, 44, 255)
        draw_poly_outline(draw_h, hpts, fill=fill_c, outline=INK, width=2.8)
        if not empty:
            draw_ellipse(draw_h, (15, 16, 26, 26), fill=(255, 162, 166, 210))
        finish(img_h, hw, hh, "heart_empty.png" if empty else "heart.png")


# ---------------------------------------------------------------------------
# 6. HUD FRAMES, PAUSE BUTTON & HEXAGONAL CONTROLS
# ---------------------------------------------------------------------------

def gen_hud_and_controls() -> None:
    # Hearts plaque frame
    hw, hh = 260, 72
    img, draw = new_canvas(hw, hh)
    draw_rrect(draw, (3, 3, hw - 3, hh - 3), 10, fill=(214, 200, 178, 255), outline=INK, width=3.2)
    draw_rrect(draw, (9, 9, hw - 9, hh - 9), 7, fill=(142, 126, 106, 255), outline=(92, 78, 62, 255), width=2.4)
    finish(img, hw, hh, "hud_hearts_frame.png")

    # Star bar frame
    sw, sh = 360, 56
    img_s, draw_s = new_canvas(sw, sh)
    draw_rrect(draw_s, (3, 3, sw - 3, sh - 3), 9, fill=(214, 200, 178, 255), outline=INK, width=3.0)
    draw_rrect(draw_s, (9, 9, sw - 9, sh - 9), 6, fill=(134, 118, 98, 255), outline=(92, 78, 62, 255), width=2.2)
    finish(img_s, sw, sh, "hud_star_bar_frame.png")

    # Glossy Gold Pause Button (octagonal medallion)
    pw, ph = 96, 96
    img_p, draw_p = new_canvas(pw, ph)
    cx, cy = pw / 2, ph / 2
    oct_pts = []
    for i in range(8):
        ang = math.pi / 8 + i * math.pi / 4
        oct_pts.append((cx + math.cos(ang) * 42, cy + math.sin(ang) * 42))
    draw_poly_outline(draw_p, oct_pts, fill=(246, 172, 12, 255), outline=(112, 66, 4, 255), width=3.2)
    oct_in = []
    for i in range(8):
        ang = math.pi / 8 + i * math.pi / 4
        oct_in.append((cx + math.cos(ang) * 33, cy + math.sin(ang) * 33))
    draw_poly_outline(draw_p, oct_in, fill=(255, 220, 54, 255), outline=(255, 238, 128, 255), width=1.4)
    # White pause bars
    draw_rrect(draw_p, (34, 30, 44, 66), 3, fill=(255, 255, 255, 255), outline=(168, 108, 6, 255), width=2.0)
    draw_rrect(draw_p, (52, 30, 62, 66), 3, fill=(255, 255, 255, 255), outline=(168, 108, 6, 255), width=2.0)
    finish(img_p, pw, ph, "btn_pause.png")

    # Translucent Hexagonal Controls (left, right, jump)
    for kind in ("left", "right", "jump"):
        cw, ch = 128, 128
        img_c, draw_c = new_canvas(cw, ch)
        cx, cy = cw / 2, ch / 2
        hex_pts = []
        for i in range(6):
            ang = math.pi / 6 + i * math.pi / 3
            hex_pts.append((cx + math.cos(ang) * 54, cy + math.sin(ang) * 54))
        draw_poly_outline(
            draw_c,
            hex_pts,
            fill=(24, 36, 48, 48),
            outline=(255, 255, 255, 210),
            width=4.2,
        )
        # Inner bevel hex
        hex_in = []
        for i in range(6):
            ang = math.pi / 6 + i * math.pi / 3
            hex_in.append((cx + math.cos(ang) * 45, cy + math.sin(ang) * 45))
        draw_poly_outline(
            draw_c,
            hex_in,
            fill=(255, 255, 255, 42),
            outline=(255, 255, 255, 90),
            width=1.8,
        )
        # Bold white chevron arrow
        if kind == "left":
            arrow = [(74, 38), (44, 64), (74, 90)]
        elif kind == "right":
            arrow = [(54, 38), (84, 64), (54, 90)]
        else:
            arrow = [(38, 76), (64, 46), (90, 76)]
        sarrow = [(s(ax), s(ay)) for ax, ay in arrow]
        draw_c.line(sarrow, fill=(255, 255, 255, 235), width=si(12.0), joint="curve")
        finish(img_c, cw, ch, f"btn_hex_{kind}.png")


def main() -> None:
    os.makedirs(OUT_DIR, exist_ok=True)
    gen_sun()
    for v in (1, 2, 3):
        gen_cloud(v)
    gen_foliage_layers()
    gen_ground_and_platforms()
    gen_arch_mossy()
    for v in (1, 2):
        gen_tiki_pillar(v)
    gen_boulder_stack()
    gen_bushes_and_tufts()
    gen_crate()
    gen_rotating_cross_and_rope()
    gen_tiki_enemy()
    gen_star_and_hearts()
    gen_hud_and_controls()
    files = sorted(f for f in os.listdir(OUT_DIR) if f.endswith(".png"))
    print(f"Generated {len(files)} PNG sprites in {OUT_DIR}")


if __name__ == "__main__":
    main()
