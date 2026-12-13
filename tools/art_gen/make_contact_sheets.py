"""
Builds side-by-side comparison contact sheets in test/screenshots/bounce_compare/
pairing Reference 1 & Reference 2 with rendered Bounce screenshots.
"""

import os
from PIL import Image, ImageDraw

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
OUT_DIR = os.path.join(ROOT, "test", "screenshots", "bounce_compare")
REF1 = r"C:\Users\panka\.gemini\antigravity\brain\1b16e57d-3eb7-4f5e-be2c-0ae02760c455\.user_uploaded\media_1797148260334_800aa6c4.jpg"
REF2 = r"C:\Users\panka\.gemini\antigravity\brain\1b16e57d-3eb7-4f5e-be2c-0ae02760c455\.user_uploaded\media_1797148260420_f54bb02c.jpg"


def make_sheet(level: int) -> None:
    ours_land_path = os.path.join(OUT_DIR, f"level_{level}_844x390.png")
    ours_tall_path = os.path.join(OUT_DIR, f"level_{level}_412x915.png")
    if not os.path.exists(ours_land_path):
        return

    ref1 = Image.open(REF1).convert("RGB").resize((844, 475), Image.Resampling.LANCZOS)
    ref2 = Image.open(REF2).convert("RGB").resize((844, 475), Image.Resampling.LANCZOS)
    ours_land = Image.open(ours_land_path).convert("RGB")

    # Side-by-side landscape sheet: [Ref 1 | Ours 844x390] on top, [Ref 2 | Ours Tall scaled] on bottom
    w = 844 * 2 + 24
    h = 475 * 2 + 40
    sheet = Image.new("RGB", (w, h), (22, 24, 30))
    draw = ImageDraw.Draw(sheet)

    sheet.paste(ref1, (8, 28))
    sheet.paste(ours_land, (844 + 16, 28))
    sheet.paste(ref2, (8, 475 + 36))

    if os.path.exists(ours_tall_path):
        tall = Image.open(ours_tall_path).convert("RGB")
        tw = int(tall.width * (475 / tall.height))
        tall_resized = tall.resize((tw, 475), Image.Resampling.LANCZOS)
        sheet.paste(tall_resized, (844 + 16 + (844 - tw) // 2, 475 + 36))

    draw.text((12, 8), "REFERENCE 1", fill=(255, 220, 90))
    draw.text((860, 8), f"OURS - LEVEL {level} (844x390)", fill=(120, 230, 255))
    draw.text((12, 483), "REFERENCE 2", fill=(255, 220, 90))
    draw.text((860, 483), f"OURS - LEVEL {level} (412x915)", fill=(120, 230, 255))

    out_path = os.path.join(OUT_DIR, f"compare_level_{level}.png")
    sheet.save(out_path, "PNG")
    print(f"Wrote {out_path}")


def main() -> None:
    for lvl in (1, 5, 10, 15, 20):
        make_sheet(lvl)


if __name__ == "__main__":
    main()
