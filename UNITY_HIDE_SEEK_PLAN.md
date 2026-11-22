# Homies Party: 3D Multiplayer Camouflage Hide & Seek
## Technical Audit, Architecture Blueprint & Staged Development Plan (Revision 2)

> **Document Status**: Engineering Review & Architecture Blueprint (Zero Implementation Phase)  
> **Revision Date**: November 2026 (Second Comprehensive Engineering Review)  
> **Target Platform**: Android (Mid-range mobile baseline: Adreno 610 / Mali-G52, 4GB RAM) + Flutter Ecosystem  
> **Core Concept**: Mobile-first 3D multiplayer camouflage hide-and-seek inspired by *Meccha Chameleon*, featuring original assets, custom humanoid blob characters, runtime UV texture painting, and low-latency network synchronization.

---

## 1. Installed Software, Missing Prerequisites & Unity 6 Licensing

### 1.1 Verified Environment Audit (Host System Live Inspection)
A live inspection of the host Windows environment verified the following tools and binaries:

| Component | Target / Required | Verified Host Status | Exact Path & Version |
| :--- | :--- | :--- | :--- |
| **Unity Editor** | Unity 6 LTS (`6000.x`) | **INSTALLED** | `C:\Program Files\Unity\Hub\Editor\6000.6.7f1\Editor\Unity.exe`<br>ProductVersion: `6000.6.7f1_b22767f04f04` |
| **Unity Hub** | Hub v3.x CLI/GUI | **INSTALLED** | `C:\Users\panka\AppData\Local\Microsoft\WindowsApps\unityhub.exe` |
| **Android Build Support** | Unity AndroidPlayer Engine | **INSTALLED** | `C:\Program Files\Unity\Hub\Editor\6000.6.7f1\Editor\Data\PlaybackEngines\AndroidPlayer` |
| **Unity OpenJDK** | Embedded Java 17 | **INSTALLED** | Bundled inside `AndroidPlayer\OpenJDK` + Host Microsoft JDK 17 (`17.0.18`) |
| **Android SDK / Tools** | Platform-tools, Build-tools | **INSTALLED** | `C:\Users\panka\AppData\Local\Android\Sdk`<br>Build-Tools `35.0.0`, `35.0.1`, `36.0.0`, `adb.exe` |
| **Android NDK** | NDK r23 - r28 | **INSTALLED** | `27.1.12297006` and `28.2.13676358` installed on host; Unity bundled NDK also present |
| **Flutter SDK** | Flutter 3.24+ | **INSTALLED** | `D:\flutter\bin\flutter.bat` (Flutter `3.47.9` stable, Dart `3.13.7`) |
| **Node.js Runtime** | Node v18+ | **INSTALLED** | `C:\Program Files\nodejs\node.exe` (`v24.14.0`) |
| **.NET SDK / C# Tooling** | .NET 8 / 9 / 10 | **INSTALLED** | `C:\Program Files\dotnet\dotnet.exe` (`10.0.403`) |
| **Visual Studio / IDE** | VS 2022 / VS Code | **MISSING IDE GUI** | .NET CLI and MSBuild present; Visual Studio Community or VS Code recommended for manual C# debugging. |

### 1.2 Official Unity 6 Licensing & Terms (Verified Official Documentation)
* **Release Status**: Unity 6 officially launched as Unity's primary LTS release in October 2024 (versioned under the `6000.0.x` to `6000.6.x` stream).
* **Unity Personal Revenue Ceiling**: Raised from $100,000 USD to **$200,000 USD** in trailing 12-month gross revenue/funding *(Source: Official Unity Blog & Pricing Terms, September 12, 2024)*.
* **Runtime Fee Abolished**: The controversial Runtime Fee was completely cancelled and removed across all Unity versions.
* **"Made with Unity" Splash Screen**: **Optional** in Unity 6 for Unity Personal tier users earning under $200k. Developers can customize or disable the splash screen in `ProjectSettings/PlayerSettings` without purchasing Unity Pro.

### 1.3 Unity Gaming Services (UGS) Official Limits & Pricing
* **Unity Lobby**:
  * **Free Tier**: Up to **100 Concurrent Users (CCU)** or **5,000 Monthly Active Users (MAU)** *(Source: Unity Cloud / UGS Pricing Docs)*.
  * **Rate Limit**: 100 queries/second per project.
  * **Paid Tier**: $0.005 per active lobby hour after free allowance.
* **Unity Relay**:
  * **Free Tier**: Up to **50 Concurrent Connections (CCU)** and **20 GB/month** of outbound network transfer *(Source: Unity Cloud / UGS Relay Pricing)*.
  * **Paid Tier**: Pay-as-you-go bandwidth at **$0.40 per GB** (US/EU egress).
  * **Capacity Math**: For 6-player matches exchanging ~4 KB/s total data over 5-minute sessions, 20 GB allows roughly **16,000 player match rounds per month** before incurring bandwidth charges.

### 1.4 Antigravity Capabilities & Boundaries
* **Verified Automated Capabilities**:
  - Full programmatic creation, modification, and organization of all Unity C# scripts (`.cs`), shaders (`.shader`, `.hlsl`), assembly definitions (`.asmdef`), and JSON metadata.
  - Headless execution via terminal: `-batchmode -nographics -projectPath ... -executeMethod ... -quit -logFile ...`.
  - Headless compilation, unit testing via Unity Test Runner CLI, and automated APK generation via `BuildPipeline.BuildPlayer`.
* **Explicit Tooling Boundaries**:
  - Antigravity **cannot operate the graphical Unity Editor GUI**. It cannot click scene gizmos, visually paint textures in the viewport by hand, or manipulate hierarchy panels.
  - All scene generation, object positioning, component attachment, and lightmap baking must be driven through **deterministic C# Editor automation scripts** (`[MenuItem]`, `AssetPostprocessor`, or headless build scripts).

---

## 2. Recommended Engine, Pipeline & Mobile Rendering Strategy

### 2.1 Recommended Configuration
* **Engine**: **Unity 6 LTS (6000.6.7f1)**.
* **Render Pipeline**: **Universal Render Pipeline (URP)**.
* **Target Mobile Baseline**: Android 11+ (API 30+), Vulkan primary with OpenGL ES 3.0 fallback, ARM64 (IL2CPP).

### 2.2 Forward vs. Forward+ on Mobile
While Unity 6 sets Forward+ as the URP default, mobile GPU reality requires careful selection:
* **Forward+ Considerations**: Forward+ bins lights into screen-space tiles using compute shaders or fragment pre-passes. While excellent on PC and modern high-end mobile chips (Snapdragon 8 Gen 2/3), older budget GPUs (Mali-G52, Adreno 610, PowerVR) often suffer from compute shader driver bugs and fill-rate penalties.
* **Recommendation**: **Standard Forward Rendering with Baked Global Illumination**:
  - **Static Environment**: 100% baked into **Indirect Lightmaps**. Baked lighting provides rich bounced color, soft contact shadows, and ambient occlusion with **zero runtime lighting computation**.
  - **Dynamic Characters**: Sample lighting via a dense 3D grid of **Light Probes**. Characters seamlessly darken in alcoves and pick up bounced color from neighboring walls.
  - **Real-Time Light**: Exactly **one directional sun/moon light** casting dynamic soft shadows up to $18\text{m}$.
  - This setup guarantees consistent rendering across 100% of target Android devices without GPU driver variance.

### 2.3 Measurable Targets vs. Guarantees
Performance metrics on Android must be treated as **engineering budgets**, not marketing guarantees:
* **Framerate Target**: **Solid 60 FPS** on mid-range hardware (e.g. Snapdragon 680), with a graceful dynamic resolution fallback (down to $0.8\times$) and 45/30 FPS battery-saver options.
* **Draw Call Budget**: $\le 100$ draw calls per frame (enforced via SRP Batcher, GPU instancing, and texture atlasing).
* **Polygon Budget**: $\le 75,000$ visible triangles in viewport.
* **Texture Compression**: **ASTC 6x6** for static environment textures; **ASTC 4x4** for dynamic character textures.
* **APK Addition Budget**: $\le 40\text{ MB}$ overhead for the engine runtime and initial map assets.

---

## 3. Technology Comparison Matrix

| Evaluation Criteria | **1. Unity 6 URP (Recommended)** | **2. Godot 4.3 (Mobile)** | **3. Unreal Engine 5.4** | **4. Three.js / WebGL** | **5. Babylon.js (Mobile Web)** |
| :--- | :--- | :--- | :--- | :--- | :--- |
| **3D Visual Quality** | **Very High**: PBR lighting, Screen Space Ambient Occlusion (SSAO), soft shadows. | **Medium-High**: Forward+ / Mobile renderer capable, but mobile shadows are rougher. | **Ultra**: Lumen/Nanite (Overkill for mobile, prohibitive thermal throttling). | **Medium**: WebGL PBR, limited mobile post-processing. | **Medium-High**: Good PBR, mobile shader limits. |
| **Android Performance** | **Optimal**: Mature Vulkan & GLES3 backends, IL2CPP AOT compilation, ARM Mali/Adreno optimizations. | **Good**: Lightweight APK, but Vulkan Mobile backend still matures; lower peak draw-call budget. | **Poor on Mid-Range**: Heavy base APK (120MB+), intense thermal throttling and battery drain. | **Fair**: Heavy JS bridge overhead, thermal issues on long sessions, garbage collection stutters. | **Fair**: React Native / WebView overhead, limited multi-threading. |
| **Runtime Texture Painting** | **Native & Fast**: `Graphics.Blit`, Compute Shaders, CommandBuffers, and RenderTexture UV projection. | **Moderate**: Viewport painting requires custom ViewportTexture hacks; slower UV dilation. | **Complex**: Render Targets & Virtual Textures exist, but mobile pipeline is heavyweight. | **Complex**: Canvas2D to WebGL texture uploads cause significant CPU-GPU frame hitching. | **Moderate**: DynamicTexture updates can stall mobile WebGL pipeline. |
| **Character Rigging & Animation** | **Industry Standard**: Mecanim, blend shapes, avatar masks, IK retargeting, humanoid rigs. | **Good**: AnimationPlayer / AnimationTree, but retargeting is more manual. | **Industry Standard**: Control Rig, Anim Montages (heavy memory footprint). | **Manual**: GLTF skinning in three.js, manual blending, limited physics ragdoll. | **Manual**: Skeletal animations work, but lack built-in IK solvers. |
| **Multiplayer Ecosystem** | **Vast**: Netcode for GameObjects (NGO), Photon Fusion, FishNet, Mirror. | **Limited Mobile**: High-level ENet multiplayer, WebRTC (lacks turnkey mobile relay/NAT punch). | **Heavy**: Built-in replication built for dedicated servers; complex mobile relay setup. | **DIY**: Socket.IO / Colyseus. Latency is high for 3D positional prediction. | **DIY**: Colyseus / WebSockets. High client interpolation overhead. |
| **APK Build Size Impact** | **Moderate**: Clean URP stripping yields **28MB – 45MB** base engine overhead. | **Minimal**: **18MB – 25MB** base engine overhead. | **Excessive**: **120MB – 180MB+** base package. | **Minimal**: ~5MB JS code, but requires large WebView bundle. | **Moderate**: ~15MB JS/Wasm engine. |
| **Flutter Integration** | **Proven**: Native Android Activity via Intent or `flutter_unity_widget`. | **Experimental**: No production-grade Flutter embedding widget for Godot 4. | **Infeasible**: UE5 as a library in Flutter is notoriously unstable and undocumented. | **Trivial**: Flutter `InAppWebView`, but suffers severe frame drops on 3D interaction. | **Moderate**: React Native preferred; Flutter embedding is via WebView. |
| **AI Coding Compatibility** | **Exceptional**: Vast C# codebase, documentation, standard API patterns easily generated by AI. | **Moderate**: GDScript syntax changes between 3.x and 4.x frequently confuse LLMs. | **Difficult**: Complex C++ macros and Blueprint serialization cannot be easily written via CLI. | **High**: JavaScript/TypeScript well supported by AI. | **High**: TypeScript well supported by AI. |
| **Licensing / Royalty Cost** | **Free tier**: Unity Personal ($0 up to $200k/yr revenue; splash screen optional in Unity 6). | **100% Free**: MIT License (Zero royalties). | **5% Royalty** above $1M gross revenue. | **100% Free**: MIT License. | **100% Free**: Apache 2.0. |

---

## 4. Proposed Unity Project Folder Structure

A clean, assembly-partitioned architecture prevents circular dependencies and enables rapid headless compilation:

```
unity_hide_seek/
├── Assets/
│   ├── _Project/
│   │   ├── Animations/
│   │   │   ├── Controllers/          # Animator controllers (HiderController, HunterController)
│   │   │   ├── Hider/                # Sneak, crawl, freeze, idle, blend poses
│   │   │   └── Hunter/               # Walk, sprint, inspect, tag animations
│   │   ├── Art/
│   │   │   ├── Characters/           # Original 3D meshes, UV maps, base textures
│   │   │   ├── Environment/          # Modular mansion 3D props & architectural kits
│   │   │   ├── Materials/            # Master URP PBR materials, prop materials
│   │   │   └── Textures/             # Atlased PBR textures (Albedo, MaskMap, Normal)
│   │   ├── Audio/
│   │   │   ├── Music/                # Ambient suspense tracks, tense countdown cues
│   │   │   └── SFX/                  # Footsteps, paint splats, spray sounds, taunts, tag impact
│   │   ├── Editor/                   # Headless scene builders & build pipeline scripts
│   │   │   ├── MapBuilder.cs         # CLI automated scene generator
│   │   │   └── BuildScript.cs        # Headless APK build automation
│   │   ├── Prefabs/
│   │   │   ├── Characters/           # HiderPrefab (DynamicPaintTarget), HunterPrefab
│   │   │   ├── Environment/          # Room modules, furniture groupings with Occlusion flags
│   │   │   ├── Props/                # Interactable hiding props, clutter
│   │   │   └── UI/                   # Virtual joysticks, paint wheel, HUD, countdown clocks
│   │   ├── Rendering/
│   │   │   ├── Shaders/              # Custom URP HLSL shaders (CharacterCamouflagePBR.shader)
│   │   │   ├── RenderPasses/         # Blit passes for UV dilation & paint splat projection
│   │   │   └── Settings/             # Mobile URP Asset, Forward configuration, shadow cascades
│   │   ├── Scripts/
│   │   │   ├── Assembly-CSharp.asmdef
│   │   │   ├── Character/            # MovementMotor, First/ThirdPersonCamera, RagdollController
│   │   │   ├── Painting/             # TexturePainter, UVProjector, ColorPalette, PatternStamp
│   │   │   ├── Gameplay/             # MatchManager, RoleAssigner, TimerSystem, CaptureDetector
│   │   │   ├── Networking/           # NetworkMatchController, PaintSyncManager, RelayConnector
│   │   │   ├── Integration/          # FlutterMessageBridge, IntentExtraReader
│   │   │   └── UI/                   # PaintWheelUI, Joysticks, HUDController, GameOverDialog
│   │   └── Scenes/
│   │       ├── Bootstrap.unity       # Initial authentication & Intent handshake scene
│   │       ├── PaintingTest.unity    # Isolated Stage 2 prototype testbed
│   │       └── Map_Mansion_01.unity  # First official 3D playable map
│   └── Settings/                     # URP Graphic Settings, Input System configurations
├── ProjectSettings/                  # Unity engine project settings (Quality, Tags, Layers, Physics)
└── Packages/
    └── manifest.json                 # URP, Netcode for GameObjects, Unity Transport, InputSystem
```

---

## 5. Character Architecture, Painting System & Serialization

### 5.1 Character Mesh & UV Topology
* **Original 3D Model**: Soft, stylized humanoid "Blob-man" silhouette (5,500 – 7,500 triangles, 24 humanoid bones, max 2 bone influences per vertex).
* **Non-Symmetrical UV Unwrapping**:
  - UV mapping must be **100% unique and unmirrored across left and right body halves**. Mirroring would cause a player painting their left arm brown (to match a bookshelf) to unintentionally turn their right arm brown (exposing them against a blue wall).
  - Generous UV island padding: **8–12 texels** spacing between islands to accommodate mip-map filtering.
  - Uniform texel density across all body parts.

### 5.2 Dynamic Character Painting Engine
To achieve responsive 60 FPS mobile touch-painting without GPU bus stalling:

```
[Touch Drag on Screen] ──► [Raycast against Character Mesh Collider]
                                     │
                                     ▼ (Hit UV Coordinate)
                          [Blit Paint Quad into RenderTexture]
                                     │
                                     ▼
                          [GPU UV Dilation Blit Pass] (Bleeds edge pixels into gutters)
                                     │
                                     ▼
                          [Character PBR Material Instance]
```

1. **Active RenderTexture Resolution & VRAM**:
   - High/Mid-Tier Devices: $1024 \times 1024$ RGBA32 ($4.19\text{ MB}$ VRAM per player; $6\text{ players} \approx 25.2\text{ MB}$).
   - Low-Tier Fallback: $512 \times 512$ RGBA32 ($1.05\text{ MB}$ VRAM per player; $6\text{ players} \approx 6.3\text{ MB}$).
2. **UV Seams & Dilation Pass**:
   - Without dilation, bilinear filtering blends edge texels with transparent background pixels, producing prominent white outlines along character seams that immediately give away a hider.
   - An automated dilation fragment pass evaluates the outer boundary of UV islands and bleeds valid color 4–8 texels outward into the gutter space.
3. **PBR Roughness Matching**:
   - Color alone is insufficient: a shiny character against a matte wallpaper reflects highlights and gets caught.
   - We utilize a packed 4-channel texture: `RGB` = Albedo color, `A` = Surface Smoothness. A single brush stroke sets both color and surface reflectance simultaneously.
4. **Eyedropper Sampling**:
   - Physics raycast against environment props samples the hit surface albedo texture and light probe irradiance, immediately configuring the brush with the matching color and roughness.

### 5.3 Network Serialization & Bandwidth Math
* **Raw Stroke Serialization**:
  - Each stroke is packaged into a compact 10-byte struct:
    ```csharp
    public struct PaintStrokeData : INetworkSerializable {
        public ushort uvX;      // 2 bytes (normalized 0..65535)
        public ushort uvY;      // 2 bytes (normalized 0..65535)
        public byte colorR;     // 1 byte
        public byte colorG;     // 1 byte
        public byte colorB;     // 1 byte
        public byte smoothness; // 1 byte
        public byte radius;     // 1 byte
        public byte patternId;  // 1 byte
        // Total: 10 bytes payload
    }
    ```
* **Transport Overhead & Batching**:
  - UDP packet headers (IP 20B + UDP 8B + Unity Transport 8B) add ~36 bytes per packet.
  - **Do not send strokes individually**: Sending 15 strokes/s individually creates $15 \times (10 + 36) = 690\text{ B/s}$ with 78% wasted on headers.
  - **Batching Strategy**: Buffer strokes across a 100ms network tick (10 Hz). A packet carrying 5 strokes uses $50\text{B payload} + 36\text{B header} = 86\text{ bytes/packet} \times 10\text{ packets/s} = 860\text{ bytes/s}$ during active painting. When a player stops dragging, transmission drops to zero.
* **Late-Joiners & Snapshot Synchronization**:
  - **Do NOT assume a fixed compressed size (e.g. 80KB)**. A solid-color paint job compresses to $< 5\text{ KB}$, while a noisy camouflage pattern can compress to $150\text{ KB} – 350\text{ KB}$.
  - **Multi-Packet Chunked Transfer**: The host compresses the completed `RenderTexture` via LZ4 and streams it to late-joining clients in 1024-byte MTU-safe chunks over successive ticks, accompanied by an explicit staging handshake before match launch.

---

## 6. Multiplayer Architecture: Host-Client vs. Dedicated Server

### 6.1 Architectural Comparison

| Dimension | **Host-Client via Unity Relay (Recommended for Initial Scope)** | **Dedicated Linux Server (Cloud Container)** |
| :--- | :--- | :--- |
| **Server Cost** | **$0 / Free** (UGS Relay free tier covers up to 50 CCU). | **$10 – $30+ / month** (VPS / Unity Multiplay compute instances). |
| **Setup Complexity** | **Low**: Standard Unity Netcode for GameObjects (NGO) components. | **High**: Linux build targets, server orchestration, container scaling. |
| **Host Authority / Cheating Risk** | **Vulnerable**: The host player runs the simulation locally. A modified client on the host could inspect memory to locate hiders. Acceptable for friends playing in private rooms; unsuitable for global ranked matchmaking. | **Secure**: Server is fully authoritative. Hider positions can be occluded/culled on the server before network replication. |
| **Host Disconnection Impact** | **Catastrophic without Migration**: If the host disconnects, the match immediately terminates for all connected clients. | **Resilient**: If any individual player disconnects, the match continues seamlessly for remaining players. |
| **Host Migration Feasibility** | **Complex & Fragile**: **Unity Lobby/Relay does NOT automatically provide host migration**. Implementing NGO host migration requires custom failover detection, electing a new host, creating a new Relay allocation, and reconnecting clients without dropping state. | **Not Applicable**: Server is persistent. |

### 6.2 Recommendation: Host-Client with Graceful Match Abort (Initial Scope)
For the 2–6 player private party scope among friends, **Host-Client via Unity Relay** is the most practical choice. To mitigate host drop without over-engineering complex migration:
* If the host disconnects, the remaining clients display a clean "Host Disconnected" dialog and return gracefully to the Flutter room lobby.
* When public ranked matchmaking is introduced in the future, the project can transition to a headless Linux Dedicated Server on a cloud VPS.

---

## 7. Flutter and Unity Integration Architecture

### 7.1 Detailed Comparison of Integration Topologies

```
┌────────────────────────────────────────────────────────────────────────┐
│ OPTION A: Unity as a Library (UaaL via flutter_unity_widget)          │
│ • Single APK, Unity embedded as a SurfaceView in Flutter widget tree. │
│ • Severe risk: UnityPlayer cannot be unloaded without killing host OS  │
│   process or leaking 200MB+ native memory. High NDK/AGP collision risk.│
└────────────────────────────────────────────────────────────────────────┘

┌────────────────────────────────────────────────────────────────────────┐
│ OPTION B: Unity Activity in Same APK with Isolated Process (RECOMMENDED│
│ • Single APK download from Play Store (zero user friction).            │
│ • Registered in AndroidManifest.xml with android:process=":unity_proc".│
│ • Flutter launches Unity via Intent; on finish, Unity process exits    │
│   and Android OS kernel instantly reclaims 100% of native memory!      │
└────────────────────────────────────────────────────────────────────────┘

┌────────────────────────────────────────────────────────────────────────┐
│ OPTION C: Separate Companion APK                                       │
│ • Two separate APKs installed on device. Communicates via Deep Links.  │
│ • 100% decoupled, but requires two Play Store downloads (High churn). │
└────────────────────────────────────────────────────────────────────────┘
```

### 7.2 Evidence & Recommendation: Option B (Single APK, Dedicated `:unity_process` Activity)
* **Lifecycle & Memory Safety**: By declaring `android:process=":unity_process"` on the Unity Activity in `AndroidManifest.xml`, Android isolates Unity's native C++ runtime (IL2CPP heap, Vulkan context) in a secondary OS process. When the player leaves the 3D match, calling `finish()` and `System.exit(0)` terminates only the secondary process. **100% of Unity's memory is immediately freed, guaranteeing that Homies Party's main Flutter process remains stable and leak-free.**
* **Authentication Handshake**:
  1. Flutter user logs in via existing Firebase Guest Auth.
  2. Flutter creates or joins a room via `POST /v1/rooms`.
  3. Flutter launches Unity Activity via Intent extras:
     ```dart
     await platform.invokeMethod('launchHideSeek', {
       'roomCode': roomCode,
       'userId': profile.uid,
       'nickname': profile.nickname,
       'relayCode': relayJoinCode,
       'isHost': isHost,
     });
     ```
  4. Unity reads Intent extras in its bootstrap scene and connects directly to the Relay room.
  5. Upon match completion, Unity returns results to Flutter via `Activity.setResult(RESULT_OK, intent)`.

---

## 8. Backend Verification: Route Definitions & Authentication

### 8.1 Verified Fastify Backend Routes (Source Inspection)
Direct inspection of `server/src/server.ts` and `server/src/rooms.ts` resolved the route prefix discrepancy. **All room endpoints are strictly versioned under `/v1/`**:

| Method | Endpoint Route | Authentication Required | Verified Purpose in Source Code |
| :--- | :--- | :--- | :--- |
| `POST` | `/v1/auth/guest` | Yes (Firebase token) | Authenticates or registers guest user, returns DB user record. |
| `GET` | `/v1/me` | Yes (Firebase token) | Fetches user profile, nickname, avatar, stats. |
| `PATCH`| `/v1/me` | Yes (Firebase token) | Updates user nickname or avatar. |
| `POST` | `/v1/rooms` | Yes (Firebase token) | Generates 6-char room code, creates room in DB with game configuration. |
| `POST` | `/v1/rooms/join` | Yes (Firebase token) | Joins existing room via code, assigns player seat. |
| `GET` | `/v1/rooms/:code` | Yes (Firebase token) | Fetches live room details, active players, and host status. |
| `POST` | `/v1/rooms/:code/ready` | Yes (Firebase token) | Toggles player ready state. |
| `POST` | `/v1/rooms/:code/leave` | Yes (Firebase token) | Removes player from room, handles host departure. |
| `POST` | `/v1/rooms/:code/kick` | Yes (Firebase token) | Host-only: removes target player from room. |
| `POST` | `/v1/rooms/:code/start` | Yes (Firebase token) | Host-only: marks room status as `playing`. |

### 8.2 Storing Unity Relay Join Codes Without Backend Database Changes
* When the room host creates a room in Flutter, the host contacts Unity Relay to obtain an alphanumeric `relayJoinCode` (e.g. `RELAY-AB34`).
* The existing `POST /v1/rooms` endpoint accepts a flexible `gameConfig` JSON payload. We store `{ "relayJoinCode": "..." }` directly inside this existing field.
* When client players join via `/v1/rooms/join` and fetch `/v1/rooms/:code`, they receive the `relayJoinCode` automatically.
* **Result**: Zero backend code modifications or database migrations are required to support Unity Relay matchmaking!

---

## 9. Asset Production Strategy Without Unity Editor GUI

Because Antigravity operates without manual GUI interaction, assets must be generated, configured, and assembled through automated, reproducible pipelines:

### 9.1 3D Character Model & Rigging
* **Pipeline**: Authored via Blender Python headless script (`blender --background --python make_blob_character.py`) or procedurally synthesized in C#.
* **Mesh Specs**: 6,500 triangles, clean quad topology, zero mirrored UV mapping, single standard humanoid skeleton (24 bones). Exported to `Assets/_Project/Art/Characters/BlobHider.fbx`.
* **Animations**: Sourced from vetted CC0/Mixamo-compatible humanoid animation sets (idle, sneak, run, sprint, freeze, inspect, tag). Imported as `.anim` clips and wired into an `AnimatorOverrideController` via C# Editor scripts.

### 9.2 Environment Modular Kit & Automated Map Assembly
* **Modular Prefabs**: Pre-modeled FBX props (walls, floors, bookcases, fireplaces, chairs, carpets).
* **Automated Map Builder (`MapBuilder.cs`)**:
  - A C# Editor script executed via batchmode (`-executeMethod MapBuilder.BuildMansionScene`):
    1. Instantiates room geometry at exact layout coordinates.
    2. Tags static geometry with `StaticEditorFlags.ContributeGI | StaticEditorFlags.OccluderStatic`.
    3. Generates a 3D grid of Light Probes spaced $1.5\text{m}$ apart across the walkable navmesh.
    4. Triggers headless lightmap baking via `Lightmapping.BakeAsync()`.
    5. Saves the baked scene to `Assets/_Project/Scenes/Map_Mansion_01.unity`.

### 9.3 Audio Assets
* Custom sound effects (footsteps, spray can hiss, paint splat, chime tag, whistle taunts) committed directly as 16-bit 44.1kHz mono WAV files to `Assets/_Project/Audio/SFX/`.

---

## 10. Revised Staged Development Roadmap with Early Painting Validation

> **Critical Paradigm Shift**: The core camouflage painting mechanic is the highest technical risk. Therefore, **the runtime UV painting prototype is built and validated in Stage 2**, before investing in environment modeling or multiplayer networking.

```
┌────────────────────────────────────────────────────────────────────────┐
│ STAGE 1: 3D Foundation, Character Motor & Android Build                │
│ • Setup Unity 6 URP project with IL2CPP & Vulkan baseline.             │
│ • Import original humanoid blob 3D model & animations.                 │
│ • Implement third-person mobile touch camera & floating joystick.       │
│ • Physical Acceptance: Smooth 60 FPS movement & camera rotation on     │
│   physical Android test device.                                        │
└───────────────────────────────────┬────────────────────────────────────┘
                                    │
┌───────────────────────────────────▼────────────────────────────────────┐
│ STAGE 2: ISOLATED PAINTING PROTOTYPE (CRITICAL EARLY GATEWAY)          │
│ • Build isolated test scene (`PaintingTest.unity`) with colored walls. │
│ • Raycast UV detection & Dynamic RenderTexture blitting (512 & 1024).  │
│ • GPU UV dilation blit pass eliminating seam artifacts.                │
│ • Eyedropper sampling of wall colors and PBR roughness.                │
│ • Physical Acceptance: Player can touch-paint character on phone,      │
│   sample wall colors, and freeze with ZERO visible seams.              │
│ • ROLLBACK CHECKPOINT: If seams or GPU stalls occur, refactor shader   │
│   architecture before proceeding to game mechanics or maps.            │
└───────────────────────────────────┬────────────────────────────────────┘
                                    │
┌───────────────────────────────────▼────────────────────────────────────┐
│ STAGE 3: Core Gameplay Loop & Local Bot Match                          │
│ • Hunter / Hider role state machine & countdown clocks.                │
│ • Hunter detection/tag wand with missed-strike penalty cooldown.       │
│ • Pose freeze lock & audio taunts with 3D directional pings.           │
│ • Local Hunter AI bot for single-player testing.                       │
│ • Physical Acceptance: Complete playable local match from countdown to │
│   capture, round scoring, and victory summary.                         │
└───────────────────────────────────┬────────────────────────────────────┘
                                    │
┌───────────────────────────────────▼────────────────────────────────────┐
│ STAGE 4: The Grand Study 3D Map & Environmental Lighting               │
│ • Construct multi-room interior layout with varied hiding alcoves.     │
│ • Bake high-resolution indirect lightmaps & configure Light Probes.    │
│ • Setup occlusion culling portals & static batching.                   │
│ • Physical Acceptance: Full map walkthrough maintains < 100 draw calls │
│   and solid 60 FPS without thermal throttling over 10 min session.    │
└───────────────────────────────────┬────────────────────────────────────┘
                                    │
┌───────────────────────────────────▼────────────────────────────────────┐
│ STAGE 5: Multiplayer Synchronization (Netcode + Relay)                 │
│ • Setup Unity Netcode for GameObjects & Unity Relay integration.        │
│ • 10-byte batched vector stroke network replication (10 Hz).           │
│ • Multi-packet chunked LZ4 snapshot synchronization for late joiners.  │
│ • Synchronize player positions, hiding poses, and capture events.      │
│ • Physical Acceptance: 2–4 physical phones connect over cellular data, │
│   paint each other in real-time, hide, and complete a full match.      │
└───────────────────────────────────┬────────────────────────────────────┘
                                    │
┌───────────────────────────────────▼────────────────────────────────────┐
│ STAGE 6: Homies Party Flutter Launch Bridge                            │
│ • Implement Android Intent platform channel with `:unity_process`.     │
│ • Pass `/v1/rooms` codes and guest auth tokens from Flutter to Unity.  │
│ • Return match results and XP back to Homies Party account screen.     │
│ • Physical Acceptance: Tapping "Play" in Flutter launches Unity        │
│   instantly; finishing match cleanly returns to Flutter with 0 memory. │
└───────────────────────────────────┬────────────────────────────────────┘
                                    │
┌───────────────────────────────────▼────────────────────────────────────┐
│ STAGE 7: Audio, Haptics, Optimization & Release Readiness              │
│ • Spatial 3D sound effects, ambient music, and impact haptics.         │
│ • Final memory, battery, and ASTC asset compression audit.             │
│ • Physical Acceptance: Final release candidate APK verified on         │
│   low/mid-range Android devices with zero crashes and < 40MB addition. │
└────────────────────────────────────────────────────────────────────────┘
```

---

## 11. Stage Acceptance Criteria, Risks, Dependencies & Rollback Checkpoints

### Stage 1: 3D Foundation & Headless Build Pipeline
* **Dependencies**: Unity 6 Editor (`6000.6.7f1`), Android SDK/NDK on host.
* **Deliverables**: Empty test scene, humanoid character mesh, virtual joystick, third-person orbit camera, automated headless build script.
* **Measurable Acceptance Criteria**:
  1. Unity compiles headlessly via CLI with zero errors.
  2. Android APK builds successfully via command-line batchmode.
  3. Physical phone runs movement motor at a steady 60 FPS with responsive touch joystick.
* **Risks & Mitigation**: NDK build mismatches. *Mitigation*: Lock build script to Unity's verified embedded NDK.
* **Rollback Checkpoint**: If batchmode build fails, resolve Android Gradle/NDK export flags before writing any gameplay code.

### Stage 2: Isolated Painting Prototype (Early Technical Gateway)
* **Dependencies**: Stage 1 character mesh and UV layout.
* **Deliverables**: `PaintingTest.unity` scene, `CharacterCamouflagePBR.shader`, UV raycast projector, GPU dilation blit pass, touch color wheel & eyedropper.
* **Measurable Acceptance Criteria**:
  1. Dragging finger across character surface paints smooth strokes at 60 FPS without frame drops.
  2. UV dilation pass completely eliminates seam artifacts from any viewing distance or camera angle.
  3. Eyedropper accurately samples target wall color and roughness.
  4. Tested and verified on physical Android touchscreen.
* **Risks & Mitigation**: Blit pass stalls mobile GPU tile memory. *Mitigation*: Use single-channel 4-byte packed texture (`RGBA32`) and clamp resolution to $512 \times 512$ on mid-range devices.
* **Rollback Checkpoint**: **Mandatory Gateway**. If seam artifacts cannot be eliminated or painting drops below 55 FPS on a real phone, do NOT proceed to map building. Refactor the unwrap topology and shader first.

### Stage 3: Core Gameplay & Local Match Loop
* **Dependencies**: Stage 2 painting system.
* **Deliverables**: Match state machine (Staging, Hiding, Hunting, GameOver), Hunter detection wand, missed-strike penalty timer, pose freeze lock, directional audio taunts, simple AI Hunter bot.
* **Measurable Acceptance Criteria**:
  1. Full single-player match loop executes from 45s hiding phase to 120s hunting phase.
  2. Hunter tags hider successfully within detection cone.
  3. AI bot searches room and triggers capture when spotting uncamouflaged player.
* **Risks & Mitigation**: Hider player micro-movement breaks camouflage. *Mitigation*: Freeze button completely disables animator updates and physics impulses until unfrozen.
* **Rollback Checkpoint**: Revert state machine changes if timers or round transitions become desynchronized.

### Stage 4: The Grand Study 3D Map & Lighting
* **Dependencies**: Stage 1 movement, Stage 2 painting.
* **Deliverables**: Modular Victorian study environment, baked indirect lightmaps, Light Probe grid, occlusion culling portals.
* **Measurable Acceptance Criteria**:
  1. Draw calls strictly $\le 100$ throughout the entire map.
  2. Visible triangle count $\le 75,000$ in all camera orientations.
  3. Physical phone maintains 60 FPS over a continuous 10-minute exploration session without thermal throttling.
  4. Character sampling light probes seamlessly blends into shadowed corners.
* **Risks & Mitigation**: Lightmap baking takes too long headlessly. *Mitigation*: Low-resolution preview bakes during development ($10\text{ texels/unit}$); final production bake ($35\text{ texels/unit}$) only for milestone releases.
* **Rollback Checkpoint**: Remove excessive decorative props if draw calls exceed budget.

### Stage 5: Multiplayer Synchronization (Netcode + Relay)
* **Dependencies**: Unity Netcode for GameObjects package, UGS Relay/Lobby credentials.
* **Deliverables**: Host-client room allocation, 10-byte batched stroke network replication, chunked snapshot transfer, player transform interpolation.
* **Measurable Acceptance Criteria**:
  1. 2 to 4 physical Android devices connect over cellular networks using Relay join codes.
  2. Paint strokes appear on remote devices within $\le 120\text{ms}$ of real-time dragging.
  3. Late-joining player successfully receives complete painted character textures via chunked transfer.
  4. Complete 4-player match played from hiding to capture with correct network scoring.
* **Risks & Mitigation**: Mobile cellular packet drop causes missing strokes. *Mitigation*: Critical stroke sequence packets sent via Reliable Sequenced delivery; transform updates sent via Unreliable.
* **Rollback Checkpoint**: If Relay allocation fails on cellular networks, fallback to local LAN/WiFi discovery mode for internal verification.

### Stage 6: Homies Party Flutter Launch Bridge
* **Dependencies**: Homies Party Flutter app, Stage 5 multiplayer build.
* **Deliverables**: Android Intent MethodChannel in Flutter, `:unity_process` Activity entry in `AndroidManifest.xml`, room code & auth token handshake.
* **Measurable Acceptance Criteria**:
  1. Tapping "Play Hide & Seek" in Flutter launches the 3D Unity activity in $< 2.5\text{s}$.
  2. Match completes and exits back to Flutter shell.
  3. Android OS process manager confirms `:unity_process` is completely killed, reclaiming 100% of native memory.
  4. Flutter app remains completely stable and responsive upon return.
* **Risks & Mitigation**: Android OS kills background Flutter activity under extreme low memory. *Mitigation*: Persist Flutter room state to `SharedPreferences` so Flutter restores cleanly if killed.
* **Rollback Checkpoint**: Revert to standalone APK test launcher if Gradle integration causes build conflicts.

### Stage 7: Audio, Haptics & Release Polish
* **Dependencies**: Stages 1–6 complete.
* **Deliverables**: 3D spatial audio mix, directional audio taunts, haptic feedback patterns, final ASTC compression pass.
* **Measurable Acceptance Criteria**:
  1. Total release APK size addition $\le 40\text{ MB}$.
  2. Zero memory leaks or crashes over 10 consecutive matches on a physical Android device.
  3. Verified clean pass through `flutter analyze` and Unity build logs.

---

## 12. The Five Decisions Required Before Commencing Stage 1

Before writing any code or creating the Unity project folder, the following architectural choices require user alignment:

1. **Flutter Integration Model Approval**:
   * *Decision*: Confirm **Option B (Single APK, Dedicated `:unity_process` Android Activity)** as the official integration architecture to ensure 100% clean memory deallocation upon exit.
2. **Multiplayer Architecture Alignment**:
   * *Decision*: Approve **Host-Client via Unity Relay (UGS)** for the initial 2–6 player private party scope (free up to 50 CCU), with a graceful match abort if the host drops.
3. **Unity Project Location**:
   * *Decision*: Approve creating the Unity project in a clean root subfolder: `unity_hide_seek/` (fully isolated from Flutter's `lib/` directory).
4. **Early Painting Validation Gate**:
   * *Decision*: Approve Stage 2 as a **hard technical checkpoint** — the painting prototype must pass physical phone acceptance before any work begins on map modeling or networking.
5. **Unity Hub Account Sign-In**:
   * *User Action*: Open Unity Hub on the host machine and verify active login with a free Unity Personal account to enable CLI batchmode compilation.

---

*Revision 2 completed. All routes verified against `server/src/rooms.ts`. All licensing and service limits verified against official 2024–2026 documentation.*
