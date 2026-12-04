# Super Ultra Realistic Island Mode (Phase 1) Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Add a 4th `IslandQuality.superUltraRealistic` mode layered onto `SuperUltraRig` delivering all 8 Phase 1 GTA VI–inspired coastal realism upgrades at near-zero GPU delta across macOS, iOS, and Android, and make it the default mode for GenUI savings views.

**Architecture:** Keep `Normal`, `Ultra`, and `Super` modes untouched while building a self-contained `lib/three_d/island/realistic/` subsystem plus dedicated `*_realistic.fmat` shaders and real 1K CC0 photogrammetry PBR textures (`assets/textures/realistic/`, `assets/luts/tropical_cinema.cube`). Tasks 1–4 have zero overlapping files and run concurrently in Wave 1; Tasks 5–6 assemble `RealisticRig` and wire `IslandScene`, HUD, and GenUI in Wave 2.

**Tech Stack:** Flutter, `flutter_scene: ^0.24.6`, `flutter_gpu`, GLSL `.fmat` materials, `vector_math`, Poly Haven CC0 1K PBR textures, 32³ `.cube` 3D LUTs.

**Spec:** [docs/superpowers/specs/2026-11-29-super-ultra-realistic-island-design.md](file:///Users/pikmin/Documents/flutter_genui_mascot/docs/superpowers/specs/2026-11-29-super-ultra-realistic-island-design.md)

## Global Constraints

- Engine: `flutter_scene: ^0.24.6` + `flutter_gpu`; `hook/build.dart` auto-compiles `.fmat` and `.glb` under `assets/`.
- Render scale stays at 85% Apple Metal / Adaptive 60–85% Android Vulkan / 0.72 inline preview; zero new fullscreen post-passes; `irradiance_field: false` stays untouched in `pubspec.yaml`.
- Every new `.fmat` fragment/sky block MUST declare `precision highp float;` for Apple Metal / Android Vulkan parity.
- `island_ground_realistic.fmat` MUST declare `<= 7` custom `sampler2d` parameters (leaving 9 slots for engine lighting/shadows/planar reflection under Metal's 16-sampler limit) and use mipmapped `Texture2D` (NOT `Texture2DArray`).
- `Normal`, `Ultra`, and `Super` modes MUST remain visually and behaviorally unchanged (existing `island_ground.fmat`, `ocean.fmat`, `island_sky.fmat`, `foliage_sway.fmat`, and `IslandTerrain` defaults untouched).
- Every downloaded external texture MUST be CC0 / Public Domain (Poly Haven / AmbientCG) and credited in `assets/textures/CREDITS.txt`.
- All pure-Dart math, terrain, geometry, LUT, cloud/frond baking, and layout code MUST remain free of `flutter_gpu` imports so headless `flutter test` passes without a GPU.
- Mode pill label: `🌅 Realistic` in `_ModeSelector`; inline GenUI badge: `REALISTIC 3D`.

## Review Focus

1. **Metal 16-sampler overflow on `island_ground_realistic.fmat`:** Declaring `>= 8` custom samplers alongside `planar_reflection` and lit engine lighting bindings causes shader compile/bind failure on Metal — pinned by Task 4's sampler-count test.
2. **Rain droplets passing through sculpted dunes & bluffs (`y > 0.05`):** `RainCollider.test` currently rejects `y > 0.05` before reading the height grid — pinned by Task 2's elevated-bluff rain collision test.
3. **Portrait phone & inline card cropping of island coast and `฿X` fireworks under `40°` FOV:** Fixed `40°` vertical FOV @ 38 m shrinks horizontal span to 12.8 m on 9:19.5 phones and clips `฿X` fireworks top/sides — pinned by Task 2's aspect-aware framing & fireworks bounds tests.
4. **Sun/moon clipped above top edge at `10:30` default and `01:30` midnight under `40°` FOV:** `22°` solar peak exceeds `20°` half-FOV — pinned by Task 2's sun/moon in-frame elevation test.
5. **Physics balls, NPC, or props floating/sinking when switching between sculpted `Realistic` and flat `Super`/`Ultra`/`Normal`:** Leaving Realistic mode without restoring flat ground callbacks strands dynamic bodies — pinned by Tasks 2 & 6 round-trip heightfield tests.

---

## File Map

| Wave | Task | New / Modified Files |
|------|------|----------------------|
| 1 | Task 1 | `assets/textures/realistic/*`, `assets/textures/CREDITS.txt`, `assets/luts/tropical_cinema.cube`, `lib/three_d/island/realistic/realistic_textures.dart`, `test/realistic_assets_test.dart` |
| 1 | Task 2 | `lib/three_d/island/realistic/realistic_terrain.dart`, `lib/three_d/island/realistic/realistic_framing.dart`, `lib/three_d/island/tap_to_move.dart`, `lib/three_d/island/ball_physics.dart`, `lib/three_d/island/super_ultra/rain_collision.dart`, `test/realistic_terrain_framing_test.dart` |
| 1 | Task 3 | `lib/three_d/island/realistic/realistic_geometry.dart`, `lib/three_d/island/realistic/realistic_layout.dart`, `test/realistic_geometry_layout_test.dart` |
| 1 | Task 4 | `assets/materials/island_ground_realistic.fmat`, `assets/materials/island_sky_realistic.fmat`, `assets/materials/ocean_realistic.fmat`, `assets/materials/foliage_sway_realistic.fmat`, `assets/materials/horizon_island.fmat`, `test/realistic_shaders_test.dart` |
| 2 | Task 5 | `lib/three_d/island/realistic/realistic_rig.dart`, `pubspec.yaml` |
| 2 | Task 6 | `lib/three_d/island/island_scene.dart`, `lib/three_d/island/savings_fireworks.dart`, `lib/three_d/island/scene_app.dart`, `lib/three_d/island/savings_island_inline_3d.dart`, `test/realistic_mode_integration_test.dart` |

---

### Task 1: CC0 Photogrammetry PBR Textures, 32³ `.cube` Film LUT & Cloud/Frond Bakers

**Files:**
- Create: `assets/textures/realistic/sand_albedo.jpg`, `assets/textures/realistic/sand_normal.jpg`, `assets/textures/realistic/rock_albedo.jpg`, `assets/textures/realistic/rock_normal.jpg`, `assets/textures/realistic/grass_albedo.jpg`, `assets/textures/realistic/bark_albedo.jpg`, `assets/textures/realistic/bark_normal.jpg`, `assets/textures/realistic/wood_albedo.jpg`, `assets/textures/realistic/wood_normal.jpg`
- Create: `assets/textures/CREDITS.txt`
- Create: `assets/luts/tropical_cinema.cube`
- Create: `lib/three_d/island/realistic/realistic_textures.dart`
- Test: `test/realistic_assets_test.dart`

**Interfaces:**
- Consumes: `TileableNoise`, `PixelImage` from `lib/three_d/island/super_ultra/procedural_textures.dart`; `parseCubeTable` from `package:flutter_scene/src/post_process/color_lut.dart` (in test).
- Produces:
  - Asset paths constants in `lib/three_d/island/realistic/realistic_textures.dart`: `kRealisticSandAlbedoAsset`, `kRealisticSandNormalAsset`, `kRealisticRockAlbedoAsset`, `kRealisticRockNormalAsset`, `kRealisticGrassAlbedoAsset`, `kRealisticBarkAlbedoAsset`, `kRealisticBarkNormalAsset`, `kRealisticWoodAlbedoAsset`, `kRealisticWoodNormalAsset`, `kRealisticCinemaLutAsset` (`'assets/luts/tropical_cinema.cube'`).
  - `class RealisticBakedTextureSet { final PixelImage cloudMap; final PixelImage palmFrondAlbedo; final PixelImage palmFrondNormal; final PixelImage fernFrondAlbedo; }`
  - Top-level isolate callback: `RealisticBakedTextureSet generateRealisticBakedTextures(int seed)`
  - Pure generators: `PixelImage generateRealisticCloudMap({int size = 256, int seed = 41})`, `({PixelImage albedo, PixelImage normal}) generatePalmFrondTextures({int size = 512, int seed = 17})`, `PixelImage generateFernFrondTexture({int size = 256, int seed = 23})`, `String generateTropicalCinemaCubeLut({int size = 32})`.

- [ ] **Step 1: Download 1K CC0 photogrammetry PBR textures from Poly Haven REST API**
  Query `https://api.polyhaven.com/files/<asset_id>` for verified CC0 1K JPEG/PNG Diffuse + Normal (`nor_gl`) textures:
  - Coral/coast sand (e.g., `coast_sand_01` / `coast_sand_02` / `beach_sand`)
  - Coastal rock (e.g., `coast_sand_rocks_02` / `rock_face` / `coastal_rock`)
  - Coastal grass/turf (e.g., `aerial_grass_rock` / `forest_floor` / `brown_mud_leaves_01` / `grass_path_2`)
  - Palm tree bark (e.g., `palm_tree_bark` / `bark_brown_02`)
  - Weathered timber planks (e.g., `weathered_planks` / `wood_planks_dirt` / `rustic_wood_planks`)
  Save as 1K JPEG/PNG under `assets/textures/realistic/` and document every asset ID, URL, and CC0 license in `assets/textures/CREDITS.txt`. Confirm total directory size is ~3–20 MB and every file is a valid non-empty image.

- [ ] **Step 2: Write failing test `test/realistic_assets_test.dart`**
  Assert:
  1. Every asset constant under `assets/textures/realistic/` and `assets/textures/CREDITS.txt` exists and is non-empty (`> 4 KB`).
  2. `assets/luts/tropical_cinema.cube` exists, parses cleanly via `parseCubeTable`, has `size == 32`, `values.length == 32 * 32 * 32 * 3`, and maps neutral mid-grey `(0.5, 0.5, 0.5)` cleanly within `0.35..0.65` while warming highlights and cooling shadows without NaN/out-of-range values.
  3. `generateRealisticCloudMap(size: 128)` produces seamless RGBA8 with non-flat cumulus (`R`), billowing detail (`G`), cirrus (`B`), and coverage (`A`) variance.
  4. `generatePalmFrondTextures(size: 256)` produces an `AlphaMode.mask`-ready pinnate palm frond with transparent margins (`alpha == 0` pixels > 25%), opaque green leaflet interior (`alpha > 200` pixels > 20%, green-dominant), and matching tangent-space normal map (`B > 128` mean).
  5. `generateFernFrondTexture(size: 128)` produces serrated green frond silhouette with transparent cutout margins and opaque interior.

- [ ] **Step 3: Run test to verify it fails**
  Run: `flutter test test/realistic_assets_test.dart`
  Expected: FAIL (file/symbols missing).

- [ ] **Step 4: Implement `lib/three_d/island/realistic/realistic_textures.dart` and write `assets/luts/tropical_cinema.cube`**
  Implement the pure-CPU tileable cloud map, botanical pinnate palm frond albedo+alpha+normal generator, serrated fern frond generator, and deterministic 32³ `.cube` tropical cinema LUT writer (run a tiny Dart script or unit helper to emit `assets/luts/tropical_cinema.cube`).

- [ ] **Step 5: Run tests to verify pass**
  Run: `flutter test test/realistic_assets_test.dart`
  Expected: PASS.

---

### Task 2: Sculpted Realistic Terrain, Heightfield Grounding (NPC/Balls/Rain) & Aspect-Aware Framing/Sky Math

**Files:**
- Create: `lib/three_d/island/realistic/realistic_terrain.dart`
- Create: `lib/three_d/island/realistic/realistic_framing.dart`
- Modify: `lib/three_d/island/tap_to_move.dart` (`NpcSteeringMotion`)
- Modify: `lib/three_d/island/ball_physics.dart` (`PhysicsBall`, `BallPhysicsWorld`)
- Modify: `lib/three_d/island/super_ultra/rain_collision.dart` (`RainHeightGrid`, `RainCollider`)
- Test: `test/realistic_terrain_framing_test.dart`

**Interfaces:**
- Consumes: `IslandTerrain`, `terrainRingRadii`, `oceanRingRadii` from `lib/three_d/island/super_ultra/island_terrain.dart`; `TileableNoise` from `procedural_textures.dart`.
- Produces:
  - `class RealisticIslandTerrain extends IslandTerrain`:
    - Constants: `kRealisticCoveAngle = 0.52` (+30° sunward cove azimuth), `kRealisticBluffAngle = -2.35` (-135° opposite volcanic headland), `kRealisticOceanOuterRadius = 480.0`, `kRealisticClearingRadius = 3.6`.
    - Overrides `shorelineRadius(double theta)`, `rockiness(double theta)`, `height(double x, double z)`, `rockMask(double x, double z)`, `dirtMask(double x, double z)`, `buildMesh({int segments = 192})`.
    - Additional helper: `double duneMask(double x, double z)` (`0..1` along coastal dune crest ridge for sea-oat placement).
  - Top-level isolate callbacks: `MeshData buildRealisticTerrainMeshData(int seed)`, `MeshData buildRealisticOceanMeshDataIsolate(int segments)`, `RainHeightGrid buildRealisticRainHeightGrid(double seaLevel)`.
  - In `realistic_framing.dart`:
    - `const double kRealisticSunLatitude = 74.5;`
    - `const double kRealisticMoonPeakElevation = 14.5 * math.pi / 180.0;`
    - `const double kRealisticOrbitFovDegrees = 40.0;`
    - `const double kRealisticOtsFovDegrees = 42.0;`
    - `const double kRealisticFarPlane = 760.0;`
    - `class RealisticCameraFraming { final double fovDegrees; final double distance; final double polar; final vm.Vector3 target; final double minDistance; final double maxDistance; final double farPlane; }`
    - `RealisticCameraFraming computeRealisticOrbitFraming({required double aspectRatio, required bool inlinePreview})`
    - `class RealisticFireworksLayout { final vm.Vector3 blastCenter; final double textHalfWidth; final double textHalfHeight; }`
    - `RealisticFireworksLayout computeRealisticFireworksLayout({required double aspectRatio, required bool inlinePreview})`
    - `vm.Vector3 realisticMoonDirectionFor(double timeOfDay)`
    - `double realisticLutBlendFor({required double night, required double rain})`
  - On `NpcSteeringMotion`: optional `double Function(double x, double z)? groundHeightAt` (defaults to `null` → `groundY`), used when updating `position.y` and `snapToGround()`.
  - On `BallPhysicsWorld`: optional `double Function(double x, double z)? groundHeightAt` (defaults to `null` → `groundY`), forwarded to `PhysicsBall.step(..., double Function(double x, double z)? groundHeightAt)`.
  - On `RainHeightGrid`: `final double maxHeight;` (computed from `heights`, default `0.0` if empty); `RainCollider.test` replaces `if (y > 0.05)` with `if (y > grid.maxHeight + 0.05)`.

- [ ] **Step 1: Write failing test `test/realistic_terrain_framing_test.dart`**
  Assert:
  1. Inner clearing (`r <= 3.6 m`) stays gently graded (`height(x, z).abs() <= 0.05`).
  2. Crescent cove around `kRealisticCoveAngle` (`r = 10..14 m`) is sandy (`rockiness < 0.15`) while headland around `kRealisticBluffAngle` rises to a rocky bluff (`maxHeight in [0.75, 1.65]`, `rockMask > 0.6`).
  3. Dune ridge (`r = 6.5..10.5 m` away from clearing/trail) has genuine positive relief (`+0.12..+0.58 m`) and `duneMask > 0.4`.
  4. `buildRealisticOceanMeshDataIsolate(128)` extends out to `>= 475 m` radius (past horizon islands).
  5. **Review Focus #2:** `RainCollider` with `buildRealisticRainHeightGrid(-1.35)` catches raindrops landing on the elevated rocky bluff (`y > 0.5 m`) as `RainSurface.ground`.
  6. **Review Focus #3:** `computeRealisticOrbitFraming(aspectRatio: 393 / 852, inlinePreview: false)` widens distance so horizontal world span at origin `>= 28.0 m`, and `computeRealisticFireworksLayout` stays completely inside vertical & horizontal frustum bounds on both portrait phone (`393×852`) and inline card (`340×248`).
  7. **Review Focus #4:** At `kRealisticSunLatitude` and `kRealisticMoonPeakElevation`, midday sun (`10:30`, `12:00`) and transit moon (`01:30`) sit strictly below the top frustum elevation (`polar = -0.02 rad` + `20°` half-FOV = `21.1°` top edge; peak solar/lunar elevation <= `16.5°`).
  8. **Review Focus #5:** `NpcSteeringMotion` and `BallPhysicsWorld` with `groundHeightAt = terrain.height` stay grounded on elevated dunes and cleanly return to `y = 0` when `groundHeightAt` is cleared back to `null`.

- [ ] **Step 2: Run test to verify it fails**
  Run: `flutter test test/realistic_terrain_framing_test.dart`
  Expected: FAIL.

- [ ] **Step 3: Implement `realistic_terrain.dart`, `realistic_framing.dart`, and minimal backwards-compatible extensions to `tap_to_move.dart`, `ball_physics.dart`, and `rain_collision.dart`**

- [ ] **Step 4: Run tests (new + existing)**
  Run: `flutter test test/realistic_terrain_framing_test.dart test/super_ultra_0246_test.dart`
  Expected: PASS.

---

### Task 3: Hybrid Mid-Poly Coastal Hero Geometry & Multi-Species Foliage Layout

**Files:**
- Create: `lib/three_d/island/realistic/realistic_geometry.dart`
- Create: `lib/three_d/island/realistic/realistic_layout.dart`
- Test: `test/realistic_geometry_layout_test.dart`

**Interfaces:**
- Consumes: `MeshData` from `package:flutter_scene/scene.dart`; `IslandObstacle` from `ball_physics.dart`; `RainProp` from `rain_collision.dart`; `RealisticIslandTerrain` (or `double Function(double x, double z) heightAt` / `rockiness` / `shorelineRadius` / `dirtMask` / `duneMask` callback interface so Task 3 compiles independently even while Task 2 runs in parallel!).
  - **CRITICAL PARALLELISM CONTRACT:** To allow Task 3 to run in parallel with Task 2 without compile races, `realistic_layout.dart` defines a lightweight `abstract interface class RealisticTerrainQuery` (or accepts callbacks `heightAt`, `shorelineRadius`, `rockiness`, `dirtMask`, `duneMask`, `seaLevel`) — Task 5 passes `RealisticIslandTerrain` via a tiny adapter or mixin!
- Produces:
  - In `realistic_geometry.dart`:
    - `class PalmTreeMeshParts { final MeshData trunk; final MeshData fronds; final MeshData coconuts; final double trunkHeight; }`
    - `PalmTreeMeshParts buildRealisticCoconutPalmParts({int seed = 1})` (curved segmented trunk ~4.8–5.6 m tall with bark UVs, 12 arching double-sided pinnate frond cards with `0..1` UVs & drooping bend, 5 clustered coconuts)
    - `MeshData buildCoastalBoulderMeshData({required int variant, int seed = 11})` (`variant` 0..2, 240–420 tris each, stratified weathered boulder silhouette with UVs)
    - `class WoodenDockMeshParts { final MeshData wood; final MeshData ropes; final MeshData lanternGlass; final List<vm.Vector3> lanternOffsets; }`
    - `WoodenDockMeshParts buildWoodenDockParts()` (weathered timber pilings down to `-2.4 m` so pilings anchor cleanly into seabed, individual plank deck with subtle gaps, side posts/rope bollards, 2 post lanterns)
    - `class BoatMeshParts { final MeshData hull; final MeshData trim; }`
    - `BoatMeshParts buildMooredSkiffParts()` (curved timber boat hull + seats/gunwales, ~350 tris)
    - `MeshData buildHorizonArchipelagoMeshData({int seed = 53})` (5 distant islands at `r = 160–340 m`, ~1,000–1,400 tris total, vertex colors encoding elevation/beach/vegetation)
    - `MeshData buildSeaOatTuftMeshData()` (arching 5-blade coastal dune tuft with golden seed-head tips)
    - `MeshData buildTropicalFernClusterMeshData()` (5 crossed curved frond cards with `0..1` UVs for `AlphaMode.mask`)
  - In `realistic_layout.dart`:
    - `class RealisticPropPlacement { final String kind; final vm.Vector3 position; final double yaw; final double scale; final int variant; }`
    - `class RealisticFoliageScatter { final List<(vm.Matrix4, vm.Vector4)> turf; final List<(vm.Matrix4, vm.Vector4)> seaOats; final List<(vm.Matrix4, vm.Vector4)> ferns; int get totalTufts; }`
    - `class RealisticWorldLayout { final List<RealisticPropPlacement> palms; final List<RealisticPropPlacement> rocks; final RealisticPropPlacement dock; final List<RealisticPropPlacement> boats; final List<IslandObstacle> obstacles; final List<RainProp> rainProps; }`
    - `RealisticWorldLayout buildRealisticWorldLayout({required double Function(double x, double z) heightAt, required double Function(double theta) shorelineRadius, required double Function(double theta) rockiness, required double Function(double x, double z) dirtMask, required double seaLevel, double coveAngle = 0.52})`
    - `RealisticFoliageScatter scatterRealisticFoliage({required double Function(double x, double z) heightAt, required double Function(double x, double z) dirtMask, required double Function(double x, double z) duneMask, required List<IslandObstacle> obstacles, required List<RealisticPropPlacement> seamAnchors, required double seaLevel})`

- [ ] **Step 1: Write failing test `test/realistic_geometry_layout_test.dart`**
  Assert:
  1. `buildRealisticCoconutPalmParts()` returns valid non-empty `trunk`, `fronds`, and `coconuts` meshes with finite normals, UVs in `[0, 1]`, and `trunkHeight` in `4.2..6.2 m`.
  2. All 3 `buildCoastalBoulderMeshData(variant: 0..2)` variants produce distinct valid meshes with 150–600 triangles each.
  3. `buildWoodenDockParts()` produces valid `wood`, `ropes`, `lanternGlass` meshes and 2 lantern offsets; `buildMooredSkiffParts()` produces valid `hull` & `trim`; `buildHorizonArchipelagoMeshData()` places vertices between `r = 140..380 m` under 2,000 total triangles.
  4. `buildRealisticWorldLayout(...)` places 12–18 palms and 16–24 boulders all outside the inner `r = 3.6 m` campfire/GenUI clearing, places the dock in the sunward cove (`coveAngle = 0.52`), grounds every palm/rock cleanly to `heightAt(x, z)`, and generates matching `obstacles` and `rainProps`.
  5. `scatterRealisticFoliage(...)` stays within total budget `<= 2,800` tufts (`turf` ~1,200–1,600, `seaOats` ~400–750, `ferns` ~250–550) with every tuft's Y matching `heightAt(x, z)` and zero tufts inside the campfire clearing or underwater.

- [ ] **Step 2: Run test to verify it fails**
  Run: `flutter test test/realistic_geometry_layout_test.dart`
  Expected: FAIL.

- [ ] **Step 3: Implement `realistic_geometry.dart` and `realistic_layout.dart`**

- [ ] **Step 4: Run test to verify pass**
  Run: `flutter test test/realistic_geometry_layout_test.dart`
  Expected: PASS.

---

### Task 4: Realistic `.fmat` Shaders (Ground PBR + Wet Reflection, Cloud Sky, Ocean, Feathered Foliage, Horizon)

**Files:**
- Create: `assets/materials/island_ground_realistic.fmat`
- Create: `assets/materials/island_sky_realistic.fmat`
- Create: `assets/materials/ocean_realistic.fmat`
- Create: `assets/materials/foliage_sway_realistic.fmat`
- Create: `assets/materials/horizon_island.fmat`
- Test: `test/realistic_shaders_test.dart`

**Interfaces:**
- Consumes: Standard `flutter_scene 0.24.6` `.fmat` syntax & `parseFmat` from `package:flutter_scene/src/fmat/fmat_parser.dart` (tested directly in headless unit test!).
- Produces exact shader parameter contracts consumed by Task 5 (`RealisticRig`):
  1. `assets/materials/island_ground_realistic.fmat` (`name: "IslandGroundRealistic"`, `shading_model: lit`, `engine_inputs: [planar_reflection]`):
     - Uniforms: `time` (float), `water` (vec4: seaY, causticStr, bumpStr, rainWet), `caustic_light` (vec4: rgb, night), `shore_bounds` (vec4: halfExtent, active, 0, 0), `cloud_params` (vec4: windX, windZ, shadowStrength, scale), `sun_dir` (vec4: xyz, 0).
     - **Exactly 7 custom `sampler2d` parameters (Metal 16-sampler safety!):** `sand_albedo`, `sand_normal`, `rock_albedo`, `rock_normal`, `grass_albedo`, `shore_map`, `masks_cloud` (where `masks_cloud` R = rock cracks/micro-bump, G = foam/speckle, B = caustics, A = cloud shadow coverage — or `masks` + `cloud_map` using 7 slots if `grass_albedo` uses analytic detail; concrete locked 7-sampler list: `sand_albedo`, `sand_normal`, `rock_albedo`, `rock_normal`, `grass_albedo`, `shore_map`, `cloud_map` — plus procedural-free caustics/foam OR pack caustics+foam into `shore_map`/`masks`! Better yet, let's lock the EXACT 7 slots: `sand_albedo`, `sand_normal`, `rock_albedo`, `rock_normal`, `grass_albedo`, `shore_map`, `masks_cloud` where Task 5 bakes `masks_cloud` as R = cracks/speckle, G = bubble foam, B = caustics, A = drifting cloud shadow!).
       - Wait: `cloud_map` scrolls at wind speed while `masks` (caustics/foam) tiles at a different scale — sampling `masks_cloud` twice at two UVs (one for caustics/foam, one for cloud shadow via `.a` channel!) gives BOTH caustics/foam AND sweeping cloud shadows in **1 sampler slot** (7 custom samplers total)!
     - Features: Height-blended biome splatting (grass/dirt/sand/wet-sand/rock/seabed), triplanar rock sampling on steep slopes (`slope > 0.35`), Schlick Fresnel `planar_reflection` mirror blend on wet beach swash (`swash_film`), rain puddles with RainRings, RGB-dispersed underwater caustics, nocturnal swash bioluminescence, and drifting cloud shadow attenuation!
  2. `assets/materials/island_sky_realistic.fmat` (`name: "IslandSkyRealistic"`, `sky { ... }`):
     - Same sun/moon/rayleigh/mie/sky_params/ground_color/extras/grade/flash uniforms as `island_sky.fmat` PLUS `sampler2d cloud_map` (R = cumulus, G = billow Worley edge, B = cirrus wisps, A = macro coverage).
     - Replaces procedural value-noise cloud loops with 3 cheap texture taps (base cumulus + sunward self-shadow tap + high wispy cirrus), Henyey-Greenstein silver lining, warm sunset belly glow, crisp horizon atmospheric scatter, sun disk + corona, cratered moon, stars & Milky Way, lightning.
  3. `assets/materials/ocean_realistic.fmat` (`name: "IslandOceanRealistic"`, `shading_model: lit`, `blending: alpha`, `depth_write: false`, `engine_inputs: [scene_color, scene_depth, planar_reflection]`):
     - Same Gerstner wave/fade/color/absorption/water_light/sun_dir/ripple/foam/shore_bounds uniforms & `ripple_normal`, `foam_texture`, `shore_map` samplers as `ocean.fmat` PLUS `sampler2d cloud_map` and `vec4 cloud_params` (`windX, windZ, shadowStrength, scale`) for sweeping cloud shadows across the sea, and default `fade: [80.0, 180.0, 400.0, 475.0]` for the extended 480 m ocean disc.
  4. `assets/materials/foliage_sway_realistic.fmat` (`name: "FoliageSwayRealistic"`, `shading_model: lit`, `blending: opaque`, `culling: none`, `alpha_to_coverage: true`):
     - Uniforms: `base_color` (vec4), `wind` (vec4), `sway` (vec4: height, bend, flutter, vertexColorWeight), `surface` (vec4: roughness, mode [0=bark, 1=frond cutout, 2=fern cutout], alphaCutoff, normalStrength), `sun_dir` (vec4: xyz, wetness), `sun_color` (vec4: rgb, 0).
     - Samplers: `albedo_map` (`default_white`), `normal_map` (`default_normal`).
     - Vertex: Quadratic-cantilever trunk bend + leaflet tip flutter (`mode == 1`) or low ground fern sway (`mode == 2`).
     - Fragment: Samples `albedo_map` with UV; when `alphaCutoff > 0.01 && tex.a < alphaCutoff`, executes `discard;` (and writes `material.base_color.a = tex.a` so `alpha_to_coverage` shadow/depth passes also cut feathered leaflets cleanly!), perturbs normal from `normal_map`, adds backlit warm green subsurface translucency (`mode >= 0.5`), and rain wetness darkening/sheen.
  5. `assets/materials/horizon_island.fmat` (`name: "HorizonIsland"`, `shading_model: lit`, `blending: opaque`, `culling: back`):
     - Uniforms: `horizon_fog` (vec4: rgb sky haze, blendStrength), `sun_dir` (vec4: xyz, night), `sun_color` (vec4: rgb, 0).
     - Shades distant archipelago islands with elevation-based beach/lush-ridge/volcanic-peak palette smoothly dissolved into horizon atmospheric mist + tiny warm coastal town/lighthouse pinpoints at night.

- [ ] **Step 1: Write failing test `test/realistic_shaders_test.dart`**
  Assert (using `parseFmat` directly from `flutter_scene`!):
  1. All 5 `.fmat` files exist, parse with zero `FmatException`, and contain `precision highp float;`.
  2. **Review Focus #1:** `island_ground_realistic.fmat` has `<= 7` sampler parameters (`parsed.samplerParameters.length <= 7`), declares `planar_reflection` in `engineInputs`, and implements triplanar + height-blending + cloud shadow uniforms.
  3. `foliage_sway_realistic.fmat` has `alphaToCoverage == true`, `culling == FmatCulling.none`, `blending == FmatBlending.opaque`, and contains `discard;`.
  4. `island_sky_realistic.fmat` is `FmatDomain.sky` and declares `cloud_map` sampler without calling `ValueNoise2` in clouds.
  5. `ocean_realistic.fmat` declares `scene_color`, `scene_depth`, `planar_reflection`, and `cloud_map`.
  6. Existing Super Ultra `.fmat` files (`island_ground.fmat`, `ocean.fmat`, `island_sky.fmat`, `foliage_sway.fmat`) remain intact.

- [ ] **Step 2: Run test to verify it fails**
  Run: `flutter test test/realistic_shaders_test.dart`
  Expected: FAIL.

- [ ] **Step 3: Author all 5 `.fmat` shader files cleanly**

- [ ] **Step 4: Run test to verify pass**
  Run: `flutter test test/realistic_shaders_test.dart`
  Expected: PASS.

---

### Task 5: `RealisticRig` GPU Assembly & `pubspec.yaml` Asset Registration

**Files:**
- Create: `lib/three_d/island/realistic/realistic_rig.dart`
- Modify: `pubspec.yaml` (register `assets/textures/realistic/` and `assets/luts/`)

**Interfaces:**
- Consumes: All outputs from Tasks 1–4 (`realistic_textures.dart`, `realistic_terrain.dart`, `realistic_geometry.dart`, `realistic_layout.dart`, and the 5 `.fmat` shaders) + `SuperUltraRig` shared helpers (`packOceanWaves`, `ShorePersistencePass`, `grassSelector`, `distributedOrder`, `windFor`, `grassWindVector`, `kSuperUltraNoReflectLayer`).
- Produces:
  - `class RealisticRig`:
    - `Future<void> ensureBuilt()` (builds terrain/ocean/textures on background isolates, loads CC0 `Texture2D.fromAsset(..., sampling: TextureSampling(mipmaps: true, addressMode: SamplerAddressMode.repeat))`, loads `ColorLut.fromCubeAsset(kRealisticCinemaLutAsset)`, assembles terrain + shared `PlanarReflectorComponent(reflectionGroupId: 0)` at `seaY`, extended ocean with matching `reflectionGroupId: 0`, cloud sky + `SkyEnvironment`, instanced coconut palms, coastal boulders, weathered wooden dock with glowing night lanterns, moored wooden skiffs riding waves, distant horizon archipelago, and 3-layer instanced foliage `turf`/`seaOats`/`ferns` governed by `grassSelector`).
    - `void mount(Scene scene)` / `void unmount()`
    - `void applyLighting({required vm.Vector3 sunDirection, required vm.Vector3 moonDirection, required double night, required vm.Vector3 keyDirection, required vm.Vector3 keyRadiance, required double ambient, required double weather})`
    - `void setSkyFlash(vm.Vector3 direction, double flash)`
    - `void tick(double deltaSeconds, {required double oceanTime, required double time, required vm.Vector3 playerPosition, required double campfireIntensity, required double weather, required ({vm.Vector3 displacement, vm.Vector3 normal})? Function(vm.Vector2 at) sampleWater})`
    - Getters: `isBuilt`, `isMounted`, `terrain`, `skybox`, `skyEnvironment`, `colorLut`, `layout`, `totalFoliageTufts`, `oceanNode`, `simpleSeaNode`, `terrainNode`, `foliageRoot`, `waterSurface`, `shorePersistencePass`.

- [ ] **Step 1: Register `assets/textures/realistic/` and `assets/luts/` in `pubspec.yaml`**
- [ ] **Step 2: Implement `lib/three_d/island/realistic/realistic_rig.dart`**
- [ ] **Step 3: Run `flutter analyze lib/three_d/island/realistic/`**
  Expected: 0 errors, 0 warnings.

---

### Task 6: Wire `IslandQuality.superUltraRealistic` into `IslandScene`, `SavingsFireworksRig`, HUD & GenUI + Full Verification

**Files:**
- Modify: `lib/three_d/island/savings_fireworks.dart` (accept optional `textHalfWidth`, `textHalfHeight` on `launch(...)`)
- Modify: `lib/three_d/island/island_scene.dart` (add `IslandQuality.superUltraRealistic`, `isRealistic`, `isBuildingRealistic`, lazy `_realisticRig`, Kenney prop hiding/restoration, heightfield binding & clean round-trip reset for `walker`/`npcSteering`/`physicsWorld`/`decals`/`rain`, `ToneMappingMode.agx` + `ColorLut`, aspect-aware `40°` framing + `updateViewportAspect`, realistic solar/lunar elevation, unclipped fireworks launch, `Effects` toggles working identically in Realistic)
- Modify: `lib/three_d/island/scene_app.dart` (4th `🌅 Realistic` pill in `_ModeSelector`, `_Readout` realistic styling, `widget.savingsData != null` defaults to `IslandQuality.superUltraRealistic`, `SCENE_TOUR_MODES` includes `superUltraRealistic`)
- Modify: `lib/three_d/island/savings_island_inline_3d.dart` (boots `IslandQuality.superUltraRealistic`, badge `REALISTIC 3D`, updated fallback copy)
- Test: `test/realistic_mode_integration_test.dart`

- [ ] **Step 1: Write failing test `test/realistic_mode_integration_test.dart`**
  Assert:
  1. `IslandQuality.values` contains `superUltraRealistic` alongside `normal`, `ultra`, `superUltra`.
  2. `SavingsIslandInline3DView` renders `REALISTIC 3D` badge and `SavingsIsland3DWidget` renders cleanly in headless widget test.
  3. `IslandSceneScreen` compiles and `_ModeSelector` exposes all 4 mode labels (`⚡ Normal`, `🔥 Ultra`, `💎 Super`, `🌅 Realistic`).
  4. Round-trip heightfield check: switching terrain callbacks from `RealisticIslandTerrain.height` back to `null` restores `y = 0` cleanly for `WalkerMotion`, `NpcSteeringMotion`, and `BallPhysicsWorld`.

- [ ] **Step 2: Implement changes in `savings_fireworks.dart`, `island_scene.dart`, `scene_app.dart`, and `savings_island_inline_3d.dart`**

- [ ] **Step 3: Run full verification suite**
  - Run: `flutter analyze` (expect 0 issues)
  - Run: `flutter test` (expect 100% pass across all existing + new test suites)
  - Run: `flutter build macos --debug` (or `dart run hook/build.dart` / full macOS build) to verify every new `.fmat` shader compiles cleanly through `flutter_scene`'s shader compiler for Metal!
  - Commit all work cleanly.
