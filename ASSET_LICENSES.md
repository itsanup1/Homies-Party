# Asset Licenses & Attribution Log

Track all game art, sprites, fonts, and audio assets used in **Homies Party** here.

## Rules
- Never add third-party assets without verifying their license allows commercial/mobile app distribution.
- Prefer **CC0 1.0** (public domain) or original artwork created in **Krita** / **Blender**.
- For **CC-BY** assets, include the exact author credit line required by the license.

---

## Existing Project Assets

| Asset / Folder | Source | License | Attribution Required | Notes |
| :--- | :--- | :--- | :--- | :--- |
| `assets/branding/homies_party_icon.png` | Original project branding | Proprietary (Homies Party) | No | Official Android launcher icon |
| `assets/images/small/` | Original project card art | Proprietary (Homies Party) | No | Compressed WebP card art |
| `assets/fonts/LilitaOne-Regular.ttf` | Google Fonts (Lilita One) | SIL Open Font License (OFL 1.1) | Preserve OFL notice | UI headings & titles |
| `assets/fonts/Knewave-Regular.ttf` | Google Fonts (Knewave) | SIL Open Font License (OFL 1.1) | Preserve OFL notice | Stylized display text |
| `assets/games/objects/custom_3d/{trophy_gold,crown_gold}.png` | Original Blender 5.3.0 renders | Proprietary (Homies Party) | No | 3D win/record trophies for Tug-of-War, Tower Rush, WYR |
| `assets/games/audio/sfx/*.wav` | Original, synthesized by `tools/sound_gen` | Original, synthesized by tools/sound_gen, no third-party license | No | 179 original 44.1 kHz 16-bit WAV SFX across all 14 games & UI (see [SOUND_LIST.md](SOUND_LIST.md)) |
| `assets/games/tug_of_war/arena_backdrop.jpg` | Original Nano Banana generated environment art | Proprietary (Homies Party) | No | Outdoor mountain-lake backdrop for Tap Tug-of-War |

---

## Kenney CC0 Game Assets (`assets/games/`)

All four Kenney packs below are licensed under **Creative Commons Zero (CC0 1.0 Universal)** — free for personal and commercial use with no attribution required (credit included below for good practice).

| Pack Name | Destination Subfolder(s) | Official Source URL | License | Suitable Games / Usage |
| :--- | :--- | :--- | :--- | :--- |
| **Board Game Info** (`kenney_board-game-info`) | `objects/kenney_board-game-info/` | https://kenney.nl/assets/board-game-info | CC0 1.0 Universal | Player count, duration, 18+, team & tabletop badges for **Ludo**, **Snakes & Ladders**, **Carrom**, **Battleship**, **Connect 4**, **Dots & Boxes**, and **GameDetailSheet** |
| **Mini Arcade** (`kenney_mini-arcade`) | `objects/kenney_mini-arcade/` | https://kenney.nl/assets/mini-arcade | CC0 1.0 Universal | Arcade cabinet, claw machine, prize wheel, and gamer preview props for **Arcade** & **Party** cards/badges |
| **New Platformer Pack 1.1** (`kenney_new-platformer-pack-1.1`) | `characters/kenney_new-platformer-pack/`, `backgrounds/kenney_new-platformer-pack/`, `spritesheets/kenney_new-platformer-pack/`, `audio/kenney_new-platformer-pack/` | https://kenney.nl/assets/new-platformer-pack | CC0 1.0 Universal | Character sprites (`idle`/`walk`/`hit`/`jump`) for **Tap Tug-of-War**; sky/hill/cloud backdrops & SFX (`sfx_bump`, `sfx_coin`, `sfx_throw`, `sfx_magic`) for **Crane Tower Rush**, **Bowling**, **Cornhole**, **Roll Quest** |
| **UI Pack** (`kenney_ui-pack`) | `objects/kenney_ui-pack/{Extra,Blue,Red,Green,Yellow}/`, `audio/kenney_ui-pack/` | https://kenney.nl/assets/ui-pack | CC0 1.0 Universal | Glossy Blue/Red/Green/Yellow buttons, directional arrows, play/repeat/divider icons, and tap/click/switch `.ogg` SFX for **Tap Tug-of-War**, **Crane Tower Rush**, and **Dots & Boxes** |
| **Bounce / Roll Quest Art Pack** (`tools/art_gen/generate_bounce_art.py`) | `assets/bounce/art/` (33 PNG sprites) | Original (synthesized by `tools/art_gen/generate_bounce_art.py`) | Original — No third-party license | 4x-supersampled 2D cartoon jungle-temple sprites (sky/clouds/foliage, sandstone brick ground & Mayan glyph frieze, mossy arches, Tiki pillars, boulder stacks, bushes/tufts, wooden crate, rotating cross & rope, 3-frame Tiki enemy, stars, hearts, stone HUD frames, gold pause button, hexagonal controls) |
