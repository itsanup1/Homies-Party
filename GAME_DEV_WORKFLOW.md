# Homies Party — Game Development Workflow

This guide explains how our art, 3D, and game tools fit into the existing Flutter + Flame architecture without duplicating projects or bloating the APK.

## 1. How the Tools Fit Together

| Tool | Role | Output |
| :--- | :--- | :--- |
| **Flame (`1.38.2`)** | In-app 2D game engine inside Flutter (`FlameGame`, `SpriteComponent`, `SpriteAnimationComponent`, `HasCollisionDetection`) | Dart game screens under `lib/<game>/` |
| **Krita (`5.3.5`)** | 2D hand-drawn art, UI props, sprite cleanup, frame-by-frame animation, spritesheet assembly | Transparent PNGs in `assets/games/` |
| **Blender (`5.3.0`)** | 3D modeling, lighting, and rendering stylized 2D sprites/isometric props | Lightweight transparent PNGs / frame sequences in `assets/games/` |
| **Godot (Optional, Standalone)** | Only for future standalone prototypes or complex 3D/physics experiments that genuinely benefit from a separate engine | Separate prototype repo/export (do not migrate existing Flutter app) |

---

## 2. Transparent PNG Sprites, Frames & Spritesheets (Krita)

1. **Canvas**: Work at `2x` target mobile size (e.g., `256x256` or `512x512` for characters/objects, `1080x1920` max for backgrounds).
2. **Transparency**: Hide or delete the solid background layer before exporting.
3. **Export Single Sprites**: `File -> Export` as `.png` with **Store alpha channel** enabled into:
   - `assets/games/characters/`
   - `assets/games/objects/`
   - `assets/games/backgrounds/`
4. **Animations & Spritesheets**:
   - Export numbered frames (`hero_run_01.png`, `hero_run_02.png`, ...) to `assets/games/animations/`, **or**
   - Pack uniform grid frames (e.g., `128x128` per frame, `4x2` grid) into a single horizontal/grid PNG in `assets/games/spritesheets/` for Flame's `SpriteSheet` / `SpriteAnimationData.sequenced(...)`.

---

## 3. Lightweight Renders from Blender

1. **Camera & Framing**: Use Orthographic camera for crisp 2D/isometric props, or Perspective for depth cards.
2. **Transparent Background**: `Render Properties -> Film -> Transparent` (checked).
3. **Output Settings**:
   - Format: `PNG`, Color: `RGBA` (8-bit).
   - Keep resolution compact (`256x256`–`512x512` for props/characters, `64–128` Cycles/EEVEE samples with denoiser).
   - For turntables/animations, render PNG sequences into a staging folder and pack into `assets/games/spritesheets/`.

---

## 4. Using Kenney Assets (Official Source)

1. Download packs from the official site: **https://kenney.nl/assets**
2. Extract only the PNG/audio files the game actually uses (never dump entire raw `.zip` packs or `.svg`/`.fbx` source files into `assets/games/`).
3. Place chosen files into the matching `assets/games/` subfolder (`characters/`, `objects/`, `backgrounds/`, `spritesheets/`, `audio/`).
4. Record the pack name, URL, and license (`CC0 1.0`) in `ASSET_LICENSES.md`.

---

## 5. Keeping Licenses & Attribution

- Every third-party asset added to `assets/games/` **must** have an entry in `ASSET_LICENSES.md` before committing.
- Prefer **CC0** (public domain) or original in-house artwork created in Krita/Blender.
- Keep APK size lean: run `flutter pub get` after adding assets and avoid unused high-res raw files inside `assets/games/`.
