# Super Ultra Realistic Island Mode (Phase 1) — Design Spec

**Date:** 2026-11-29
**Status:** Ready for approval (builder-checked)
**Target Repo:** `/Users/pikmin/Documents/flutter_genui_mascot`
**Engine:** `flutter_scene: ^0.24.6` + `flutter_gpu`

---

## 1. Intent & The Why

The current `Super Ultra` island already has an advanced shader and lighting stack (6-wave Gerstner refractive/reflective ocean, same-frame coastal swash persistence, GTAO with bent normals, PCSS shadows, god rays, height fog, decals, rain/lightning, and marine life). Yet it still reads as a stylized indie diorama rather than a hyper-realistic GTA VI–caliber tropical coast because of low-poly untextured Kenney silhouettes, a tabletop-flat circular island disc, 128×128 unmipmapped procedural ground noise, ACES highlight clipping, a wide toy-like 58° FOV, and an empty ocean horizon.

This project adds a **4th quality mode — `IslandQuality.superUltraRealistic`** — layered cleanly on top of `SuperUltraRig` so that:
1. Live stage demos on **macOS, iOS, and Android** can step sequentially through `Normal → Ultra → Super → Realistic` for an unmistakable side-by-side visual jump **without regressing FPS** (preserving the 85% / Adaptive render-scale budget; 100% scale lagged).
2. Existing **GenUI savings flows** (`SavingsIsland3DWidget` inline card and fullscreen `SavingsIslandScreen`) boot directly into `superUltraRealistic` by default while preserving all GenUI interactions (waving cloth banner, growing gold coin pile, campfire, and >75% Bomb + `฿X` sky fireworks).

---

## 2. Goals, Non-Goals & Anti-Goals

### Goals
1. **New 4th quality mode (`IslandQuality.superUltraRealistic`):**
   - Exposed in `_ModeSelector` alongside `Normal`, `Ultra`, and `Super`, in `_Readout`, in `--dart-define=SCENE_QUALITY=superUltraRealistic`, and in `SCENE_TOUR_MODES`.
   - `Normal`, `Ultra`, and `Super` modes remain visually and structurally intact.
2. **Default GenUI experience upgraded:**
   - `SavingsIslandInline3DView` and `IslandSceneScreen` (when `savingsData != null`) default to `IslandQuality.superUltraRealistic`.
3. **All 8 Phase 1 low-hanging-fruit realism upgrades (near-zero GPU delta):**
   - **AgX + 3D Film LUT:** `ToneMappingMode.agx` paired with a 32³ `.cube` tropical cinematic LUT (`ColorLut.fromCubeAsset`).
   - **Filmic Aspect-Aware Camera Framing:** Narrower ~40° vertical FOV on landscape (and aspect-aware portrait framing so mobile phones never crop the coast or `฿X` fireworks) with sun/moon kept cleanly in shot across day, golden hour, and night.
   - **Sculpted Coastal Terrain + Horizon Islands:** Break the 20 m flat circular pancake with natural coastal dunes, a sheltered crescent sandy cove, and a raised volcanic/limestone rocky headland bluff (same terrain vertex budget), plus 4–5 distant hazy archipelago islands (`r = 140–360 m`) sitting inside an extended ocean mesh (`r >= 460 m`) and catching exponential height fog.
   - **Real CC0 Photogrammetry Ground PBR + Height Blending + Triplanar Cliffs:** Real 1K CC0 coastal textures (Poly Haven / AmbientCG — coral sand, weathered coastal rock, tropical coastal turf) loaded via mipmapped `Texture2D` assets into a dedicated `island_ground_realistic.fmat`, with height-blended splatting and triplanar projection on steep cliffs.
   - **Mirror-Wet Shoreline Reflections (Zero Extra Pass):** Share `oceanNode`'s existing `PlanarReflectorComponent` capture (`reflectionGroupId: 0`, anchored co-planar at `seaY`) with `island_ground_realistic.fmat` along the wet swash zone so wet beach sand mirrors sky, palms, and sunset with zero additional reflection render pass.
   - **Prebaked Cloud Texture + Sweeping Cloud Shadows:** Replace per-pixel hash loops in `island_sky_realistic.fmat` with a prebaked seamless Worley/Perlin cumulus & cirrus texture, and project soft drifting cloud shadows onto `island_ground_realistic.fmat` and `ocean_realistic.fmat`.
   - **Hybrid Mid-Poly Coastal Hero Assets + Real CC0 PBR Textures:** Replace untextured low-poly Kenney palms, rocks, bushes, and floating cuboid crates *in Realistic mode only* with clean, mobile-optimal mid-poly tropical geometry (curved coconut palms with `AlphaMode.mask` feathered fronds, sculpted volcanic/limestone coastal boulders, a weathered wooden beach pier/dock with timber pilings, rope bollards & dusk/night emissive lanterns, and a moored wooden skiff + coastal buoys) dressed in **real 1K CC0 photogrammetry PBR textures** from Poly Haven / AmbientCG (plus lightweight CC0 models where they pass import cleanly without hurting mobile FPS).
   - **Multi-Species Instanced Coastal Understory:** Split the existing ~2,758 grass tuft instance budget across turf grass, golden coastal sea oats on dunes, and broad-leaf tropical ferns/palmettos clustered around tree trunks, boulders, and dock pilings to hide mesh-to-ground seams.
4. **Cross-Platform Parity & Zero-Regression Performance:**
   - Identical visual output across macOS Metal, iOS Metal, and Android Vulkan.
   - Preserve existing render scale (85% Apple Metal, Adaptive 60–85% Android Vulkan, 0.72 inline preview) and add zero new fullscreen post-processing passes.

### Non-Goals (Deferred to Phase 2)
- 100% render scale.
- World-space DDGI Global Illumination (`irradiance_field: true` / `bakeOnly` GI).
- Changing default anti-aliasing from FXAA to TAA (TAA remains toggleable in the Effects menu).
- 2K shadow maps or increasing PCSS / god-ray step counts.
- Replacing the animated `character.glb` protagonist (stays as-is in Phase 1; realistic human protagonist is Phase 2).
- 3D spatial audio and custom fullscreen `PostEffect` passes (lens raindrops, halation).

### Anti-Goals (Failure Conditions)
- Noticeable FPS drop or stage hitching on Android Vulkan or iOS/macOS Metal compared to current `Super Ultra`.
- Platform divergence (e.g., missing `precision highp float` in `.fmat` fragments, exceeding Metal/Vulkan's 16-sampler limit, or Metal-only features).
- Breaking or altering `Normal`, `Ultra`, or `Super` modes.
- Floating/buried props, campfire, banner, coin pile, character, NPC, or balls clipping through sculpted dunes, or rain failing to collide with dunes/bluffs above `y = 0.05`.
- Portrait phones cropping the coast or slicing `฿X` fireworks text.
- Uncredited or non-CC0 external assets, or breaking headless `flutter test`.

---

## 3. Constraints & Engine Contracts

1. **Bundle size:** Generous live-demo budget approved by the user (target ~15–40 MB of real 1K CC0 PBR textures & lightweight assets; no bloated multi-hundred-MB un-decimated scans).
2. **Asset licensing:** Every downloaded texture and asset must be **CC0 / Public Domain** (Poly Haven / AmbientCG) and documented in `assets/textures/CREDITS.txt` and `assets/models/CREDITS.txt`.
3. **Sampler & mipmap limits (`flutter_scene 0.24.6`):**
   - `Texture2DArray` in `flutter_scene 0.24.6` has **no mipmap chain**. Use `Texture2D.fromAsset(..., sampling: TextureSampling(mipmaps: true, addressMode: SamplerAddressMode.repeat))` for photogrammetry ground textures so Metal & Vulkan get real trilinear mipmapping with zero grazing shimmer.
   - Stay at **`<= 7` custom samplers** in `island_ground_realistic.fmat` so total bindings remain within Metal's 16-sampler limit alongside the engine's 9 built-in lighting/shadow/reflection samplers.
4. **Shared planar reflection contract:** `PlanarReflectorComponent` shares **one** offscreen capture per frame across reflectors with matching `reflectionGroupId: 0` when co-planar. Anchor both `oceanNode` and the realistic terrain's reflector plane at `y = seaY` (e.g., via a child reflector node positioned at `(0, seaY, 0)` wrapping/binding the terrain material or matching plane transform). Reflectors seen inside a capture automatically render without recursion. Rain puddles well above `seaY` use crisp low-roughness sky IBL rather than planar projection.
5. **Ocean horizon extent:** Extend Realistic mode's ocean mesh outer radius past the distant horizon islands (`outerRadius >= 460 m`, alpha far-fade `400..460 m`, camera `far = 760 m`) so distant islands emerge organically from the sea instead of floating beyond the water edge.
6. **`RainCollider` elevation support:** Update `RainCollider`'s fast-path height check (`y > 0.05` early-out) so rain droplets collide accurately with sculpted dunes and rocky bluffs rising up to `+1.6 m`.
7. **Fragment precision:** Every new/edited `.fmat` fragment block must declare `precision highp float;` so Android Vulkan / Mali / Adreno match Apple Metal identically.
8. **Headless testability:** Pure math/geometry/LUT/terrain/foliage/asset-builder logic must remain decoupled from `flutter_gpu` so `flutter test` runs cleanly without a GPU context.

---

## 4. Architecture & Decided Design

### 4.1 Mode Hierarchy & Switching (`IslandQuality`)
- Extend `enum IslandQuality { normal, ultra, superUltra, superUltraRealistic }`.
- Capability getters on `IslandScene`:
  - `bool get isUltraMode => _quality != IslandQuality.normal;`
  - `bool get isSuperUltra => _quality == IslandQuality.superUltra || _quality == IslandQuality.superUltraRealistic;` (keeps all shared Super Ultra systems — rain, lightning, fire VFX, decals, marine life, effects menu, shore persistence, X-ray, frame cap — working automatically in Realistic mode).
  - `bool get isRealistic => _quality == IslandQuality.superUltraRealistic;`
- Add a dedicated `RealisticRig` coordinated alongside `SuperUltraRig`, lazily built on first entry to `superUltraRealistic` (CPU-heavy meshing & cloud/frond baking on background isolates via `compute`), followed by `prewarmPipelines(scene, camera)` for zero stage hitch on first frame.
- Switching between `superUltra` and `superUltraRealistic` toggles only the mode-specific layers:
  - **Terrain:** `SuperUltraRig.terrainNode` ↔ `RealisticRig.terrainNode`
  - **Sky & Ocean:** `island_sky.fmat` / `ocean.fmat` ↔ `island_sky_realistic.fmat` / `ocean_realistic.fmat` (extended ocean mesh)
  - **Props & Buoys:** Kenney `_props` (except campfire pit), `_ultraScatterRoot`, `_groundCoverRoot`, cuboid `_buoys` (hidden in Realistic) ↔ `RealisticRig` hybrid PBR coconut palms, sculpted coastal rocks, tropical shrubs, weathered wooden pier/dock with lanterns, and moored wooden skiff/buoys.
  - **Foliage:** `SuperUltraRig.grassNode` ↔ `RealisticRig` 3-layer coastal foliage (`turf`, `seaOats`, `ferns`).
  - **Horizon:** `RealisticRig.horizonIslandsNode` mounted only in Realistic mode.

### 4.2 Terrain Sculpting, Cove Orientation & Grounding Contract
- `IslandTerrain.realistic()` uses the same polar ring mesh density (~192 segments, ~0 ms extra GPU cost) with a natural coastal heightfield:
  - **Campfire & GenUI Clearing (`r <= 3.6 m`):** Gently graded near `y = 0.0` (natural micro-undulation `<= ±0.04 m`) so the campfire pit, flames, scorch decal, savings cloth banner, and treasure coin pile sit naturally and remain clearly legible on stage.
  - **Coastal Dunes, Crescent Cove & Rocky Bluff (`r = 3.6..16.5 m`):** Asymmetric coastline breaking circular symmetry:
    - **Sheltered Crescent Sandy Cove + Wooden Dock** oriented along the **sunward southern arc (`azimuth +15°..+45°`)**, so sun-tracking orbit azimuth stays harmonious at both `10:30` morning (side-lit foreground cove & dock) and `17:12` golden hour (backlit sunset glitter straight across the cove & pier).
    - **Wind-sculpted coastal sand dunes** (`+0.15 m` to `+0.55 m`) rimming the beach-to-turf ridge.
    - **Weathered volcanic/limestone rocky headland bluff** (`+0.8 m` to `+1.5 m`) on the opposite flank (`~-135°`).
  - **Heightfield Grounding:** Wire the active terrain's `height(x, z)` callback into:
    - `walker.groundHeightAt`
    - `npcSteering.groundHeightAt` (new optional callback so the NPC never clips dunes)
    - `physicsWorld.groundHeightAt` (new optional callback so physics balls roll/bounce naturally over dunes)
    - `SuperUltraDecals` footprint projection Y, `MarineLifeRig`, `ShorePersistencePass`, and `RainCollider`
    - All Realistic props, dock pilings, banner pole, treasure pile, and foliage tufts placed at exact `terrain.height(x, z)` (with trunks/boulders embedded 5–10 cm to avoid floating edges on slopes).
  - Leaving `superUltraRealistic` restores `SuperUltra` / flat `y = 0` callbacks and snaps dynamic entities back safely.

### 4.3 Color Pipeline & Aspect-Aware Cinematic Camera
- **AgX + `.cube` Film LUT:**
  - `superUltraRealistic` sets `toneMapping: ToneMappingMode.agx`, `agxWhite: 16.29`, `agxContrast: 1.18`.
  - Load `assets/luts/tropical_cinema.cube` (32³ sRGB display-referred LUT authored for rich tropical turquoise shadows, luminous warm sand, and smooth coral-amber sunset rolloff without crushing night scenes) via `ColorLut.fromCubeAsset` and bind to `scene.postProcess.colorGrading.lut` (`lutBlend: 0.72` daytime/golden hour, easing down to `0.45` at night).
- **Aspect-Aware Filmic Framing & Sun/Moon Guarantee:**
  - Landscape (`aspect >= 1.0`, macOS / stage / inline card): `fovRadiansY: 40°`, `far: 760.0`, target `(0, 3.4, 0)`, slight upward cinematic tilt `polar: -0.02 rad`, orbit distance `~38 m` (fullscreen) / `~34 m` (inline preview).
  - Portrait phones (`aspect < 1.0`, iOS / Android): derive Realistic orbit distance smoothly from viewport aspect ratio (targeting a minimum horizontal world span of `>= 28 m` at the island center, ~52–62 m distance on 9:19.5 phones, updating when viewport aspect changes) so the sculpted cove, dock, wet shoreline, and `฿X` fireworks stay completely uncropped without manual pinching.
  - **Sun & Moon in frame:** Use a slightly lowered Realistic visual solar/lunar peak elevation (`~15.5°` peak vs. `22°` in `Super`) in `sky_path.dart` combined with `polar: -0.02 rad` so the sun disk, god rays, lens flare, and midnight moon sit cleanly inside the `40°` vertical viewport at `10:30` launch, `17:12` golden hour, and `01:30` night.
  - **Fireworks framing:** Adjust `SavingsFireworksRig` blast center/scale when in Realistic or inline mode (e.g., `blastCenter.y = 8.4` and slightly tighter glyph span on narrow/inline viewports) so `฿X` sky fireworks never clip the top or side edges of portrait phones or the 248 px inline chat card.
  - Over-the-shoulder (OTS) camera switches to `42°` FOV in Realistic mode.

### 4.4 Photogrammetry Ground Material & Wet Shoreline Reflections (`island_ground_realistic.fmat`)
- Dedicated material `assets/materials/island_ground_realistic.fmat` (leaving `island_ground.fmat` untouched).
- Stays within **`<= 7` custom samplers** (leaving 9 slots for engine lighting/shadows/planar reflection under Metal's 16-sampler cap), using real 1K CC0 photogrammetry `Texture2D` sets (`mipmaps: true`, repeat):
  1. `sand_albedo` (RGB CC0 coral sand albedo, A height/micro-roughness)
  2. `sand_normal` (CC0 coral sand normal map)
  3. `rock_albedo` (RGB CC0 weathered coastal rock albedo, A height/cavity)
  4. `rock_normal` (CC0 coastal rock normal map)
  5. `grass_albedo` (RGB CC0 coastal grass/turf albedo, A height/roughness)
  6. `shore_map` (same-frame `ShorePersistencePass` wet/foam/footprint map)
  7. `masks_cloud` (combined linear map: R = rock cracks/grass normal micro-detail, G = foam/speckle, B = caustics, A = cloud shadow coverage — or `masks` + `cloud_map` if packing `grass_normal` analytically; builder picks cleanest <= 7-slot packing).
- **Height-blended splatting:** Blends grass, dry/wet sand, rock, and seabed using each biome's height channel (`max(h_i + weight_i)` sharp blend) so beach sand naturally fills rock crevices and turf borders look crisp.
- **Triplanar rock mapping:** On steep slopes (`slope > 0.35`), blends XZ/XY/ZY rock samples weighted by `abs(geometric_normal)` to eliminate cliff texture stretching.
- **Mirror-wet shoreline:** Declares `engine_inputs: [planar_reflection]`. Where `swash_film > 0` near `seaY` (fading smoothly out above `seaY + 0.45 m`), blends `planar_reflection` with Schlick Fresnel + subtle wet-sand normal ripple distortion so wet beach sand reflects palms, clouds, and sunset at zero extra capture cost.

### 4.5 Prebaked Cloud Sky & Sweeping Cloud Shadows
- Bake one seamless 256×256 RGBA8 cloud texture on a background isolate (`R`: primary cumulus density, `G`: crisp billowing Worley edge detail, `B`: high-altitude cirrus wisps, `A`: macro cloud-coverage modulation) with `mipmaps: true`.
- `assets/materials/island_sky_realistic.fmat` replaces the 6-tap procedural hash noise with 3 cheap texture taps (base cumulus + sun-offset self-shadow tap + high cirrus layer), Henyey-Greenstein forward-scatter silver lining, warm sunset belly under-glow, and crisp horizon atmospheric scatter.
- `island_ground_realistic.fmat` and `assets/materials/ocean_realistic.fmat` sample the scrolling cloud map in world XZ (sun-projected offset) to modulate direct sunlight subtly (`~0.72–1.0`, fading out during rain/night), casting soft drifting cloud shadows across the dunes, beach, and turquoise ocean.

### 4.6 Hybrid Mid-Poly Coastal Hero Assets + Real CC0 PBR Textures
- **Decided approach (Partner Option 1):** Author clean, mobile-optimal mid-poly tropical geometry in code (unit-testable pure Dart `MeshData` builders, instanced via `InstancedMesh` for minimal draw calls) wrapped in **real 1K CC0 photogrammetry PBR textures** downloaded from Poly Haven / AmbientCG (albedo + normal + roughness/AO, mipmapped), plus lightweight CC0 models where they fit cleanly without hurting mobile FPS.
- **Hero assets in `RealisticRig`:**
  1. **Feathered Coconut Palms:** Gracefully curved tapered segmented trunks wrapped in real CC0 Poly Haven **Palm Tree Bark** PBR albedo/normal maps + arched multi-layered **`AlphaMode.mask` feathered palm fronds** (detailed pinnate frond albedo/alpha + normal map) + coconut clusters under the crown, animated smoothly via `foliage_sway_realistic.fmat` (wind bend, leaflet flutter, backlit subsurface translucency, wet darkening in rain).
  2. **Sculpted Coastal Boulders & Cliff Outcrops:** 2–3 distinct mid-poly displaced volcanic/limestone rock meshes (`shadowStatic = true`) dressed in real CC0 Poly Haven **Coastal Rock** PBR albedo/normal/roughness maps with moss-on-top & wet-base coastal shader grounding.
  3. **Weathered Wooden Beach Pier / Dock:** Static coastal pier (`shadowStatic = true`) extending from the crescent sandy cove into the shallow turquoise lagoon — weathered plank deck, vertical timber pilings, mooring rope bollards, and 2 warm coastal dock lanterns (HDR emissive + bloom at dusk/night; zero extra shadow-casting lights) dressed in real CC0 Poly Haven **Weathered Wood Planks** PBR maps.
  4. **Moored Wooden Skiff & Coastal Buoys:** Mid-poly wooden fishing skiff and realistic maritime buoys dressed in weathered painted wood PBR maps riding `WaterSurfaceComponent` waves (replacing the brown `CuboidGeometry` crates).
  5. **Distant Horizon Archipelago:** 4–5 low-poly (~150–250 tris each, `shadowCastingMode = off`, `frustumCulled = false`) volcanic/tropical island silhouettes at `r = 140–360 m` blended seamlessly into the horizon haze (with a subtle warm distant beacon pinpoint at night).
- **Obstacle Sync:** Update `physicsWorld` obstacles cleanly when entering/leaving Realistic mode so physics balls bounce accurately off Realistic palm trunks, coastal rocks, and dock pilings.

### 4.7 Multi-Species Instanced Coastal Foliage Understory
- Keep total instanced foliage count within the existing ~2,600–2,800 budget (continuing to respect `grassSelector` dynamic quality thinning on Android/iOS):
  1. **Coastal Turf Grass** (~1,500 tufts): Refined multi-blade tapered geometry across interior grassy slopes.
  2. **Dune Sea Oats** (~650 tufts): Taller arching golden-green dune blades with seed-head tips clustered along the sand-to-turf dune ridge.
  3. **Tropical Ferns / Palmetto Understory** (~450 clusters): Crossed `AlphaMode.mask` textured fern fronds (real CC0 fern texture or crisp botanical alpha card with backlit translucency) tucked around palm trunk bases, coastal boulders, and dock posts to hide mesh-to-terrain seams.

### 4.8 UI & GenUI Integration
- **`_ModeSelector` ([scene_app.dart](file:///Users/pikmin/Documents/flutter_genui_mascot/lib/three_d/island/scene_app.dart)):** 4 compact pill tabs (`⚡ Normal`, `🔥 Ultra`, `💎 Super`, `🌅 Realistic`) sized to stay crisp on mobile screens without crowding the HUD.
- **`_Readout`:** Displays `🌅 Mode: Realistic (...)` with warm gold accent and subtitle `AgX+LUT · PBR shore · cloud shadows`.
- **GenUI Inline Card ([savings_island_inline_3d.dart](file:///Users/pikmin/Documents/flutter_genui_mascot/lib/three_d/island/savings_island_inline_3d.dart)):** Boots `IslandQuality.superUltraRealistic`, updates top-right badge to `REALISTIC 3D` and fallback text accordingly.
- **GenUI Fullscreen (`IslandSceneScreen`):** Defaults to `IslandQuality.superUltraRealistic` whenever `widget.savingsData != null` (unless overridden by `SCENE_QUALITY`).

---

## 5. Calls Made by Us vs. Left to the Builder

### Calls Made (For Partner Review)
- **Inner clearing leveling:** Keep `r <= 3.6 m` gently graded near `y = 0` so campfire, savings cloth banner, and coin pile stay crisp and legible on stage.
- **Aspect-aware portrait framing & fireworks fit:** Automatically widen orbit distance on portrait phones (`aspect < 1.0`) and adjust `฿X` fireworks elevation/scale in Realistic & inline modes so nothing crops on mobile or inside the 248 px chat card.
- **Sun/moon in frame + sunward cove orientation:** Use a slight upward camera tilt (`polar: -0.02 rad`, `target.y: 3.4`) and `~15.5°` visual peak solar/lunar arc in Realistic mode so the sun/moon stay inside the `40°` frame at morning, golden hour, and midnight; orient the crescent cove & wooden dock along `azimuth +15°..+45°` so sun-tracking orbit azimuth showcases the dock & cove beautifully at both `10:30` morning and `17:12` golden hour.
- **Existing character kept in Phase 1:** `character.glb` stays untouched in Phase 1 (realistic human protagonist is Phase 2).
- **Dock lanterns emissive-only:** Night dock lanterns use HDR emissive + bloom rather than extra shadow-casting point lights, protecting mobile Vulkan FPS.
- **Mode pill labels:** `🌅 Realistic` in `_ModeSelector` and `REALISTIC 3D` badge on the inline GenUI card.

### Left to the Builder
- Specific Poly Haven / AmbientCG CC0 texture IDs downloaded at 1K resolution and stored under `assets/textures/realistic/` (credited in `assets/textures/CREDITS.txt`).
- Exact <= 7-sampler packing layout in `island_ground_realistic.fmat`.
- Exact `.cube` LUT generation script/values and per-time-of-day `lutBlend` curve.
- Exact dune/cove/headland mathematical profile in `IslandTerrain.realistic()`, dock coordinates (clear of campfire clearing and beach trail), and horizon island azimuths.
- Verification suite: `flutter analyze`, `flutter test`, and macOS/mobile visual + FPS check comparing `Super` vs. `Realistic` across noon, golden hour, night, and rain.
