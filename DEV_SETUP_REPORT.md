# Homies Party — Game Dev Tools Setup Report

> **Date**: November 29, 2026  
> **Git Checkpoint Commit**: `a0d9ae54` (`chore: checkpoint before game dev tools setup`)  
> **Project**: `C:\Users\panka\Downloads\HOMIES-PARTY-main`

---

## 1. Environment & Tooling Status

| Component | Status | Version / Details | Path / Notes |
| :--- | :--- | :--- | :--- |
| **Flutter** | Installed & Working | `3.47.9` (stable) | In `PATH` |
| **Dart** | Installed & Working | `3.13.7` | Bundled with Flutter |
| **Blender** | Installed & Launches | `5.3.0` | `C:\Program Files\Blender Foundation\Blender 5.3\blender.exe` (not in `PATH`) |
| **Krita** | Installed (binary verified) | `5.3.5` | `C:\Program Files\Krita (x64)\bin\krita.exe` (not in `PATH`) |
| **Godot** | **Missing** | — | Not installed; optional standalone tool. Official download: https://godotengine.org/download/windows/ |
| **Flame (`pubspec.yaml`)** | Installed | `flame: ^1.38.2` (`ordered_set: 8.0.1`) | Added cleanly with zero conflicts |
| **Flame AI Skills** | **Not Installed** | `dart run skills@ get -p flame` failed | Blocked locally by Windows Application Control (WDAC) on `gen_snapshot.exe`; also `flame-1.38.2` does not bundle a `skills/` folder |
| **Asset Folders (`assets/games/`)** | Created & Declared | `characters/`, `backgrounds/`, `objects/`, `animations/`, `spritesheets/`, `audio/` | Each has `.gitkeep` and is declared in `pubspec.yaml` |
| **Workflow & License Docs** | Created | `GAME_DEV_WORKFLOW.md`, `ASSET_LICENSES.md` | Ready for art & Flame asset pipeline |
| **Antigravity CLI & Access** | Verified | `git`, `flutter`, `dart`, `adb`, `emulator`, `blender`, `krita` | Can read/write workspace files (`.env`, `secrets/`, key files untouched); `gen_snapshot.exe` blocked by Windows WDAC |

---

## 2. What Works
- Flutter/Dart toolchain, `flutter analyze`, full `flutter test`, and debug APK build (`flutter build apk --debug`).
- Flame `1.38.2` installed in `pubspec.yaml` and ready for future 2D game modules.
- Blender `5.3.0` and Krita `5.3.5` are installed locally for 3D-to-2D rendering and 2D sprite/spritesheet creation.
- Organized `assets/games/` folder structure wired into `pubspec.yaml`.
- Crane Tower Rush horizontal crane speed reduced (`_baseSpeed = 0.28`, `_speedStep = 0.015`, `_maxSpeed = 0.85`) for smooth, accurate timing.

## 3. What Is Missing / Blocked
- **Godot Engine** is not installed (optional; only needed if you decide to prototype a standalone game outside Flutter).
- **`dart run skills@ get -p flame`** cannot run on this machine while Windows Smart App Control / WDAC blocks `gen_snapshot.exe` (and `flame 1.38.2` does not ship built-in `skills/`).

## 4. Manual Steps for You
1. *(Optional)* Download **Godot 4** from **https://godotengine.org/download/windows/** if you want it for standalone prototypes.
2. *(Optional)* Add `C:\Program Files\Blender Foundation\Blender 5.3` and `C:\Program Files\Krita (x64)\bin` to your Windows `PATH` if you want to launch `blender` / `krita` directly from terminal.
3. *(Optional)* Download CC0 starter packs from **https://kenney.nl/assets** into `assets/games/` and log them in `ASSET_LICENSES.md`.
