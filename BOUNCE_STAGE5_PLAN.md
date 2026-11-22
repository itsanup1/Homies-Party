# Homies Party — Bounce Tales (Game 8): Stage 5 Gameplay Polish & Quality Review Plan

> **Document:** `BOUNCE_STAGE5_PLAN.md`  
> **Status:** PLANNING ONLY — NO CODE MODIFICATIONS APPLIED  
> **Date:** November 2026  
> **Target:** Game 8 (`lib/bounce/`) in Homies Party  
> **Safety Rule Compliance:** Preserves all 7 existing games, backend, networking, dependencies, and existing working Bounce code. Zero modifications made to existing project files.

---

## 1. Executive Summary & Review Scope

An in-depth inspection of the current Bounce Tales implementation (`lib/bounce/`, `lib/catalog/game_catalog.dart`, and associated test suites) was conducted. The game currently possesses a solid foundational architecture:
- Stable 120 Hz fixed sub-stepping physics engine (`BouncePhysics`).
- Clean separation between pure-Dart simulation and Flutter rendering (`BounceController`, `BallState`, `BounceLevelData`).
- Five playable starter levels with increasing chasm widths, static spike beds, and patrolling hazards.
- CustomPainter graphics featuring dynamic squash-and-stretch, velocity-tracking cartoon eyes, multi-layer parallax hills, and animated collectibles.
- Responsive HUD layout with back navigation, lives, star counters, timer, and pause controls.
- Complete game integration into Homies Party's Home screen, Games tab, and Game Details screen.
- 37 dedicated Bounce unit/integration tests and 435 passing tests across the entire project suite.

However, to elevate the game from a functional technical demonstration to a **juicy, nostalgic, highly polished mobile platformer** on par with classic *Bounce Tales*, key gaps in feel, progression, feedback, and performance must be addressed.

---

## 2. In-Depth Quality Review Across 7 Key Areas

### 2.1 Gameplay and Physics

| Area | Existing Implementation | Identified Weakness / Gap |
| :--- | :--- | :--- |
| **Air Control & Momentum** | Full `rollAcceleration` (650 px/s²) applied equally on ground and in air (`bounce_physics.dart`). | Zero aerial inertia commitment; the player can instantly reverse horizontal velocity mid-air with zero drag, feeling floaty rather than physical. |
| **Jump Responsiveness** | Fixed jump impulse (`jumpImpulse = -480.0 px/s`) applied upon pressing jump while `isGrounded == true`. | 1) No variable jump height (tapping produces identical arc to holding).<br>2) Zero coyote time (falling off a ledge immediately cancels jump).<br>3) Zero jump buffering (pre-landing jump presses are dropped). |
| **Interactive Surfaces** | `BounceConfig.springboardRestitution` (1.35) exists, but springboards/trampolines are not placed or distinguished in levels. `isOneWay` exists on `RectPlatform` but is ignored by physics solver. | Players cannot launch off trampolines (a signature *Bounce Tales* feature); platforms cannot be jumped through from below. |
| **Camera Tracking** | Linear lerp tracking at 0.14 factor on both X and Y axes with horizontal velocity look-ahead. | Vertical camera tracks every tiny bounce and hop, causing vertical jitter/motion sickness on small mobile viewports. |
| **Death & Respawn Flow** | Instant freeze for 0.65s upon hazard touch, followed by immediate respawn at checkpoint or spawn. | No death pop/deflation animation, no particle burst, and no invulnerability grace period (flashing state) upon respawning. |

### 2.2 Level Design & Flow

| Area | Existing Implementation | Identified Weakness / Gap |
| :--- | :--- | :--- |
| **Level Geometry** | 5 levels consisting exclusively of horizontal, flat rectangular boxes. | No slopes, angled hills, or vertical shaft climbing. Levels feel boxy rather than the organic, rolling meadows of *Bounce Tales*. |
| **Level 2 Misnomer** | Level 2 is named *"Springboard Heights"*, but contains zero springboards. | Pure platform stepping without bouncy trampolines contradicts the level's title and theme. |
| **Pacing & Gaps** | Levels 3, 4, and 5 have several blind leaps across deep spike chasms (e.g., Level 3 x=1480–1580, Level 5 x=2620–2840). | Missing visual landing guides or subtle contrast cues makes camera-shifted leaps frustrating on small screens. |
| **Level Secrets & Alternate Paths** | All 3 stars per level are placed directly along the mandatory primary path. | Zero exploration incentive; no hidden alcoves, high-bounce ledges, or risk/reward star branches. |

### 2.3 Visual Quality & "Game Juice"

| Area | Existing Implementation | Identified Weakness / Gap |
| :--- | :--- | :--- |
| **Ball Rolling Illusion** | Ball uses static radial gradient with moving cartoon eyes and squash/stretch scaling. | The ball lacks a surface texture, seam, or highlight band that rotates with `ball.rotation`. On flat ground, the body looks like it is sliding rather than rolling. |
| **Environmental Themes** | All 5 levels render identical dark purple sky and silhouette hills. | Level 1 (*Meadow Roll*) and Level 3 (*Spike Cavern*) look visually identical. Distinct color palettes (lush green hills, subterranean cave, twilight ruins) are absent. |
| **Particles & Effects** | Pure vector shape drawing with zero particle systems. | No dust puffs on landing, no bounce sparks, no star collection burst, no checkpoint activation ripple, and no portal swirling vortex. |
| **Exit Portal Sequence** | Instant transition to Level Complete modal upon touching portal radius. | No victory suction animation (ball shrinking and spiraling into the ring before opening the modal). |

### 2.4 Audio & Haptics

| Area | Existing Implementation | Identified Weakness / Gap |
| :--- | :--- | :--- |
| **Audio Infrastructure** | Zero audio packages installed in `pubspec.yaml`. | Completely silent gameplay. No sounds for rolling, jumping, bouncing, collecting stars, popping, or stage clear. |
| **Tactile Haptics** | `HapticFeedback.lightImpact()` on control button presses only (`bounce_controls_widget.dart`). | No haptic feedback on game-world events: landing from high falls, collecting stars, triggering checkpoints, or taking damage. |

### 2.5 User Experience & Progression

| Area | Existing Implementation | Identified Weakness / Gap |
| :--- | :--- | :--- |
| **Level Selection & Persistence** | Launching Bounce always drops the player directly into Level 1. Level progress is held only in memory. | If the user leaves the game after Level 4, all progress is lost and they must start over from Level 1. No Level Select screen. |
| **Start-of-Level Pacing** | Simulation starts immediately upon screen mount. | Players are forced to react instantly before placing thumbs on touch controls. Missing a "Tap to Start / Ready" gate. |
| **Level 5 Campaign Finale** | Tapping "Next Level" on Level 5 clears state and silently restarts Level 1. | Anti-climactic finish: no "Campaign Cleared!" victory dialog or cumulative star ranking summary. |
| **Lifecycle Management** | Ticker runs continuously; game does not auto-pause when the app is backgrounded or minimized. | An incoming phone call or app switch can cause the player to fall into a hazard while away. |

### 2.6 Performance & Compatibility

| Area | Existing Implementation | Identified Weakness / Gap |
| :--- | :--- | :--- |
| **Canvas Overdraw** | `BounceWorldPainter` iterates over and renders every platform, spike, and collectible in the entire level every frame. | In Level 5 (3200px wide), off-screen elements 2000px away are submitted to the canvas, consuming CPU/GPU cycles needlessly. |
| **Repaint Boundary** | HUD and Mobile Controls are positioned in the same `Stack` as the continuous 60fps/120fps CustomPainter canvas. | While Flutter optimizes overlays, wrapping the world canvas in a `RepaintBoundary` ensures clean layer isolation. |

### 2.7 Testing & Quality Assurance

| Area | Existing Implementation | Identified Weakness / Gap |
| :--- | :--- | :--- |
| **Test Coverage Gaps** | 37 tests covering basic physics, catalog invariants, and screen mounting. | Missing tests for: coyote time, jump buffering, springboard physics, viewport culling, level select persistence, and app lifecycle state changes. |

---

## 3. Prioritized Recommendations & Action Items

### Item 1: Jump Responsiveness (Coyote Time, Jump Buffering & Variable Jump Height)
- **Existing Implementation:** Instant binary jump triggering in `BouncePhysics.update()` if `jumpPressed && isGrounded`.
- **Proposed Improvement:**
  1. **Coyote Time (~100 ms):** Allow jumping for 100 ms after the ball leaves a ledge.
  2. **Jump Buffering (~120 ms):** Remember jump button presses occurring shortly before touchdown and fire immediately on contact.
  3. **Variable Jump Height:** If jump button is released while upward velocity is high ($v_y < -150$), damp upward velocity by $0.55\times$ to allow short hops.
- **Why It Is Needed:** Transforms stiff jumping into responsive, forgiving, modern platformer movement.
- **Files Requiring Changes:** `lib/bounce/bounce_config.dart`, `lib/bounce/models/bounce_models.dart`, `lib/bounce/physics/bounce_physics.dart`, `lib/bounce/physics/bounce_controller.dart`.
- **Testing Requirements:** Unit tests in `test/bounce_physics_test.dart` verifying coyote window, jump buffer consumption, and short-hop velocity damping.
- **Priority:** **HIGH**

---

### Item 2: Visual Ball Rolling Seam & Directional Rotation
- **Existing Implementation:** Red radial gradient with static specular highlight and cartoon eyes that glance toward velocity.
- **Proposed Improvement:** Render an inner curved seam line or decorative ring that rotates by `ball.rotation` around the ball center inside the masked ball circle.
- **Why It Is Needed:** Currently, the ball looks like it slides on ice when rolling horizontally because the gradient shading is static. A rotating seam provides immediate visual confirmation of physical rolling.
- **Files Requiring Changes:** `lib/bounce/ui/bounce_ball_painter.dart`.
- **Testing Requirements:** Golden/widget tests in `test/bounce_game_test.dart` asserting rotation angle propagation.
- **Priority:** **HIGH**

---

### Item 3: Springboards (Trampolines) & One-Way Platform Collisions
- **Existing Implementation:** `springboardRestitution` is configured in `BounceConfig` (1.35) and `isOneWay` is on `RectPlatform`, but neither is handled in collision logic or level data.
- **Proposed Improvement:**
  1. Introduce `PlatformType` (`normal`, `springboard`, `oneWay`).
  2. In `BouncePhysics`, when landing on a springboard from above, impart `restitution = 1.35` and an extra vertical impulse with exaggerated squash/stretch.
  3. When approaching a `oneWay` platform from below ($v_y < 0$ or center below top), skip collision so the ball passes through cleanly.
  4. Integrate springboards into Level 2 (*Springboard Heights*) and Level 4.
- **Why It Is Needed:** Trampolines are the defining mechanic of *Bounce Tales*. One-way platforms allow vertical ascent without blocked ceilings.
- **Files Requiring Changes:** `lib/bounce/models/bounce_models.dart`, `lib/bounce/physics/bounce_physics.dart`, `lib/bounce/ui/bounce_world_painter.dart`, `lib/bounce/levels/level_2.dart`, `lib/bounce/levels/level_4.dart`.
- **Testing Requirements:** Unit tests verifying upward velocity multiplier on springboard landing and non-blocking behavior on one-way upward pass.
- **Priority:** **HIGH**

---

### Item 4: Level Progress Persistence & Level Select Screen
- **Existing Implementation:** Game always starts at Level 1; level advancement is ephemeral in-memory state.
- **Proposed Improvement:**
  1. Create `BounceProgressService` using `shared_preferences` (already in `pubspec.yaml`).
  2. Persist `unlockedLevel` (1 to 5), high scores, and stars collected per level (`level_1_stars`, etc.).
  3. Add `BounceLevelSelectScreen` accessible from Game Details or an in-game level select button, showing star badges (0 to 3) and lock icons.
- **Why It Is Needed:** Mobile players expect their progress to be saved so they can replay favorite levels or tackle unfinished stages.
- **Files Requiring Changes:** `lib/bounce/services/bounce_progress_service.dart` (new), `lib/bounce/ui/bounce_level_select_screen.dart` (new), `lib/catalog/game_catalog.dart`.
- **Testing Requirements:** Unit and widget tests verifying SharedPreferences mock storage, level unlocking, and star record updates.
- **Priority:** **HIGH**

---

### Item 5: Smooth Camera Vertical Dead-Zone
- **Existing Implementation:** Camera Y lerps directly to `ballPos.y - viewportHeight/2` at rate 0.14 on every frame.
- **Proposed Improvement:** Implement a vertical dead-zone ($\pm 45$ px). Normal small hops and ground rolling do not shift the camera vertically. Camera Y only shifts smoothly when the ball ascends or descends outside this window.
- **Why It Is Needed:** Eliminates vertical screen shake during rapid bouncing, vastly improving visual comfort on handheld devices.
- **Files Requiring Changes:** `lib/bounce/ui/bounce_game_screen.dart`.
- **Testing Requirements:** Camera math unit tests verifying no Y offset shift within the dead-zone threshold.
- **Priority:** **MEDIUM**

---

### Item 6: Death, Respawn Invulnerability & Particle Feedback
- **Existing Implementation:** Ball freezes for 0.65s and snaps back to checkpoint with no visual flare or damage immunity.
- **Proposed Improvement:**
  1. On death, spawn a burst of 12 red circular particle fragments radiating outwards with gravity.
  2. On respawn at checkpoint, grant 1.5 seconds of invulnerability with an alternating alpha blink (flashing ball) to prevent immediate re-death from nearby patrols.
  3. Add light landing dust puffs when hitting platforms with vertical speed $> 250$ px/s.
- **Why It Is Needed:** Enhances game feel, provides visual clarity on death, and prevents unfair instant deaths upon respawn.
- **Files Requiring Changes:** `lib/bounce/physics/bounce_controller.dart`, `lib/bounce/ui/bounce_ball_painter.dart`, `lib/bounce/ui/bounce_world_painter.dart`.
- **Testing Requirements:** Controller test confirming invulnerability countdown and hazard immunity while active.
- **Priority:** **MEDIUM**

---

### Item 7: Level Theme Palettes & Environmental Variety
- **Existing Implementation:** Identical dark purple mountain silhouettes across all 5 levels.
- **Proposed Improvement:** Define `LevelTheme` with customized sky gradients, mountain silhouette hues, platform colors, and grass accent colors:
  - Level 1 (*Meadow Roll*): Sunny cyan sky, lush green hills, emerald grass rim.
  - Level 2 (*Springboard Heights*): Sunset amber/rose sky, golden mountain silhouettes.
  - Level 3 (*Spike Cavern*): Dark slate/obsidian cave, stalactite silhouettes, teal mineral accents.
  - Level 4 (*Hazard Ruins*): Dusky violet twilight, ancient stone arches in background.
  - Level 5 (*Citadel of Brambles*): Crimson dusk sky, dark fortress silhouettes, sharp thorn brambles.
- **Why It Is Needed:** Gives each level its own distinct atmosphere, world progression, and visual charm.
- **Files Requiring Changes:** `lib/bounce/models/level_data.dart`, `lib/bounce/levels/*.dart`, `lib/bounce/ui/bounce_world_painter.dart`.
- **Testing Requirements:** Widget test verifying correct palette selection per level number.
- **Priority:** **MEDIUM**

---

### Item 8: Comprehensive Tactile Haptics
- **Existing Implementation:** Haptic feedback only occurs when tapping on-screen control buttons.
- **Proposed Improvement:** Add context-specific haptics via Flutter's built-in `HapticFeedback`:
  - Star collected: `HapticFeedback.selectionClick()`.
  - Checkpoint reached: `HapticFeedback.mediumImpact()`.
  - Springboard high launch: `HapticFeedback.mediumImpact()`.
  - Heavy landing / squash: `HapticFeedback.lightImpact()`.
  - Spike hazard hit / loss of life: `HapticFeedback.heavyImpact()`.
  - Level clear: Double `HapticFeedback.mediumImpact()`.
- **Why It Is Needed:** Gives the game tactile depth and responsiveness without needing external audio dependencies.
- **Files Requiring Changes:** `lib/bounce/physics/bounce_controller.dart`, `lib/bounce/ui/bounce_game_screen.dart`.
- **Testing Requirements:** Verifying haptic trigger hooks in controller events.
- **Priority:** **MEDIUM**

---

### Item 9: Viewport Culling & Repaint Boundary Optimization
- **Existing Implementation:** All level platforms and hazards are drawn regardless of camera position.
- **Proposed Improvement:**
  1. Calculate active camera viewport bounds with a 100 px buffer margin.
  2. Filter `level.platforms`, `level.hazards`, and `level.collectibles` to only render those intersecting the viewport rect.
  3. Wrap `CustomPaint` in a `RepaintBoundary`.
- **Why It Is Needed:** Drastically reduces draw calls per frame on long stages (e.g. Level 5 with 3200 px width), guaranteeing 60/120 fps on lower-end mobile devices.
- **Files Requiring Changes:** `lib/bounce/ui/bounce_world_painter.dart`, `lib/bounce/ui/bounce_game_screen.dart`.
- **Testing Requirements:** Unit test verifying viewport culling bounding box filter.
- **Priority:** **MEDIUM**

---

### Item 10: UX Polish — "Tap to Start", Auto-Pause & Campaign Victory Modal
- **Existing Implementation:** Game immediately starts moving; minimizing app doesn't pause; Level 5 completion resets to Level 1.
- **Proposed Improvement:**
  1. **"Tap to Start" overlay:** Level begins in `BouncePlayState.ready`; tapping anywhere or pressing any key transitions to `playing`.
  2. **App Lifecycle Observer:** Implement `WidgetsBindingObserver` in `BounceGameScreen` to auto-pause when state transitions to `paused` or `inactive`.
  3. **Grand Victory Dialog:** On clearing Level 5, display a celebratory campaign victory dialog showing total stars collected across all levels (e.g., 15/15) and a "Play Again / Level Select" button.
- **Why It Is Needed:** Prevents unfair early-game deaths, guards against interruptions while multitasking, and delivers a satisfying conclusion to the game.
- **Files Requiring Changes:** `lib/bounce/ui/bounce_game_screen.dart`, `lib/bounce/ui/bounce_dialogs.dart`, `lib/bounce/physics/bounce_controller.dart`.
- **Testing Requirements:** Widget tests testing lifecycle auto-pause and Level 5 grand victory dialog appearance.
- **Priority:** **MEDIUM**

---

### Item 11: Audio Architecture Preparation (Sound & Music Services)
- **Existing Implementation:** No audio packages in `pubspec.yaml`.
- **Proposed Improvement:**
  - Create a clean `BounceAudioService` interface with no-op dummy implementation.
  - Hook audio trigger points throughout `BounceController` (jump, bounce, collect, die, clear).
  - Prepare a standalone roadmap for when an approved audio dependency (e.g. `audioplayers` or `just_audio`) is authorized.
- **Why It Is Needed:** Decouples game logic from audio playback so audio can be enabled seamlessly when ready without modifying gameplay code.
- **Files Requiring Changes:** `lib/bounce/services/bounce_audio_service.dart` (new).
- **Testing Requirements:** Unit tests verifying `BounceAudioService` interface calls without crash.
- **Priority:** **LOW**

---

## 4. Proposed Implementation Stages

To implement these improvements safely, work should be broken down into 4 focused sub-stages:

```
┌────────────────────────────────────────────────────────────────────────┐
│                   STAGE 5 IMPLEMENTATION ROADMAP                       │
├────────────────────────────────────────────────────────────────────────┤
│ Stage 5A: Physics & Controls Polish                                   │
│ • Coyote time (100ms) & jump buffering (120ms)                        │
│ • Variable jump height (short hop vs full leap)                       │
│ • Air drag and momentum tuning                                         │
│ • Springboard & one-way platform physics resolution                   │
│ • Tactical haptics integration (star, checkpoint, bounce, death)       │
│ • Deliverable: test/bounce_physics_test.dart updated & passing         │
├────────────────────────────────────────────────────────────────────────┤
│ Stage 5B: Visual Juice, Rolling Texture & Particle Effects             │
│ • Rotating ball surface seam / stripe texture                         │
│ • Landing dust puffs, bounce sparks, star collection sparkle burst    │
│ • Death pop fragments & 1.5s respawn invulnerability flashing         │
│ • Smooth vertical camera dead-zone (±45px)                             │
│ • Viewport culling optimization in BounceWorldPainter                 │
│ • Deliverable: Visual enhancements verified with zero fps drops        │
├────────────────────────────────────────────────────────────────────────┤
│ Stage 5C: Level Theme Variety & Level Design Polish                    │
│ • 5 distinct LevelTheme palettes (Meadow, Sunset, Cavern, Ruins, Castle)│
│ • Level 2 redesign: integrate springboards across high chasms          │
│ • Level 3-5 chasm jump smoothing and landing visual cues              │
│ • Hidden / high-altitude bonus star placements                         │
│ • Deliverable: All 5 levels visually distinct and smoothly playable   │
├────────────────────────────────────────────────────────────────────────┤
│ Stage 5D: Persistence, UX Flow & Campaign Completion                   │
│ • BounceProgressService with SharedPreferences persistence             │
│ • BounceLevelSelectScreen with unlocked badges and star counts (0-3)  │
│ • "Tap to Start" ready gate & app lifecycle auto-pause on minimize    │
│ • Level 5 Campaign Clear grand finale modal                           │
│ • Full regression verification (flutter analyze + 435+ flutter test)   │
└────────────────────────────────────────────────────────────────────────┘
```

---

## 5. Technical Risks & Safety Confirmations

| Risk | Severity | Mitigation Strategy |
| :--- | :--- | :--- |
| **Physics Regressions in Existing Levels** | Medium | Maintain default platform restitution and gravity as baseline constants; add new features as additive modes. Run `test/bounce_physics_test.dart` on every tweak. |
| **Performance Drops on Particle Systems** | Low | Limit active particles to a lightweight circular pool (max 40 particles alive simultaneously); allocate with zero heap garbage per frame. |
| **Persistence Storage Collisions** | Low | Namespace all SharedPreferences keys under `homies_party_bounce_*`. |
| **Regression in Other 7 Games** | Critical | **Zero touch rule**: All changes remain strictly isolated within `lib/bounce/` and its unit tests. No modifications to shared UI, other game folders, or backend. |

---

## 6. Safety Compliance Confirmation

- **No existing project source files were modified, moved, renamed, or deleted.**
- **No changes made to the other 7 games (`ludo`, `snl`, `carrom`, `battleship`, `pen_fight`, `connect4`, `wyr`).**
- **No changes made to `pubspec.yaml`, dependencies, or backend (`server/`).**
- **This document (`BOUNCE_STAGE5_PLAN.md`) is the sole deliverable created.**

