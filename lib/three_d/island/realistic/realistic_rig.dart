/// GPU scene rig for `IslandQuality.superUltraRealistic` (Phase 1).
///
/// Built lazily on first entry to Realistic mode, running all CPU-heavy
/// texture baking, terrain/ocean/hero meshing, and foliage scattering on
/// background isolates via [compute] while loading the 9 mipmapped CC0 1K
/// photogrammetry textures, 32³ `.cube` tropical film LUT, and dedicated
/// `*_realistic.fmat` shaders in parallel.
///
/// Key engineering contracts:
/// * **Shared co-planar reflection capture (`kRealisticReflectionGroupId = 0`):**
///   Both [oceanNode] and [terrainReflectorAnchor] sit at `y = seaY` with
///   matching `reflectionGroupId: kRealisticReflectionGroupId` so wet beach
///   sand mirrors the sky, palms, and sunset using the ocean's single
///   offscreen capture (zero extra reflection pass!). [terrainNode] sits at
///   local `(0, -seaY, 0)` under [terrainReflectorAnchor] with default render
///   layers so the island itself still reflects into the ocean.
/// * **Hybrid mid-poly coastal hero props:** 15 feathered coconut palms
///   (3 instanced batches: Early-Z opaque bark trunk & non-shadow/no-reflect
///   coconuts via `bark_sway_realistic.fmat`, plus `alpha_to_coverage` fronds
///   via `foliage_sway_realistic.fmat`), 20 stratified coastal boulders
///   (3 instanced batches, `shadowStatic`), a weathered wooden pier/dock with
///   dusk/night HDR emissive lanterns (zero extra shadow-casting lights), 2
///   moored wooden skiffs + 2 coastal buoys dynamically heaving and pitching on
///   [waterSurface], and a 5-island distant horizon archipelago with subtle
///   night beacons.
/// * **3-species Early-Z coastal foliage understory:** turf grass, golden dune
///   sea oats, and sculpted tropical ferns (`grass.fmat`, zero `discard`)
///   ordered via [distributedOrder] and thinned dynamically via
///   [grassSelector].
library;

import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter_scene/gpu.dart' show SamplerAddressMode;
import 'package:flutter_scene/kit.dart' show WaterSurfaceComponent;
import 'package:flutter_scene/scene.dart';
import 'package:gen_ui/three_d/island/realistic/realistic_geometry.dart';
import 'package:gen_ui/three_d/island/realistic/realistic_layout.dart';
import 'package:gen_ui/three_d/island/realistic/realistic_terrain.dart';
import 'package:gen_ui/three_d/island/realistic/realistic_textures.dart';
import 'package:gen_ui/three_d/island/render/wind.dart';
import 'package:gen_ui/three_d/island/super_ultra/grass_draw_policy.dart';
import 'package:gen_ui/three_d/island/super_ultra/island_terrain.dart';
import 'package:gen_ui/three_d/island/super_ultra/marine_life.dart';
import 'package:gen_ui/three_d/island/super_ultra/ocean_waves.dart';
import 'package:gen_ui/three_d/island/super_ultra/procedural_textures.dart';
import 'package:gen_ui/three_d/island/super_ultra/shore_persistence_pass.dart';
import 'package:gen_ui/three_d/island/super_ultra/super_ultra_rig.dart'
    show kMoonDiscRadius, kSunDiscRadius, kSuperUltraNoReflectLayer;
import 'package:gen_ui/three_d/island/water_bump.dart';
import 'package:vector_math/vector_math.dart' as vm;

/// Shared `PlanarReflectorComponent.reflectionGroupId` binding [oceanNode] and
/// [terrainReflectorAnchor] to ONE co-planar offscreen capture at `y = seaY`.
const int kRealisticReflectionGroupId = 0;

/// GPU assembly and per-frame driver for Super Ultra Realistic Island Mode.
class RealisticRig {
  RealisticRig({
    required this.seaY,
    required this.campfireBase,
    required this.playerPosition,
    required this.campfireIntensity,
  });

  final double seaY;
  final vm.Vector3 campfireBase;
  final vm.Vector3 Function() playerPosition;
  final double Function() campfireIntensity;

  /// The CPU twin of the 6-wave GPU Gerstner ocean surface.
  final WaterSurfaceComponent waterSurface =
      WaterSurfaceComponent(waves: superUltraWaves());

  final Node root = Node(name: 'realistic');
  late final Node terrainReflectorAnchor;
  late final Node terrainNode;
  late final Node oceanNode;
  late final Node simpleSeaNode;
  late final Node propsRoot;
  late final Node palmsNode;
  late final Node rocksNode;
  late final Node dockNode;
  late final Node horizonIslandsNode;
  late final Node foliageRoot;

  late final RealisticIslandTerrain terrain;
  late final RealisticWorldLayout layout;
  late final MarineLifeRig marineLife;

  late final PreprocessedSky sky;
  late final PreprocessedSky _lightingSky;
  late final Skybox skybox;
  late final SkyEnvironment skyEnvironment;
  late final ColorLut colorLut;

  late final PreprocessedMaterial _ground;
  late final PreprocessedMaterial _ocean;
  late final PreprocessedMaterial _simpleSea;
  late final PreprocessedMaterial _horizonMat;
  late final PreprocessedMaterial _palmTrunkMat;
  late final PreprocessedMaterial _palmFrondMat;
  late final PreprocessedMaterial _palmCoconutMat;
  late final PreprocessedMaterial _turfMat;
  late final PreprocessedMaterial _seaOatsMat;
  late final PreprocessedMaterial _fernGrassMat;
  late final MaterialGroup _foliageGroup;

  late final PhysicallyBasedMaterial _boulderMat;
  late final PhysicallyBasedMaterial _dockWoodMat;
  late final PhysicallyBasedMaterial _dockLanternMat;
  late final PhysicallyBasedMaterial _horizonBeaconMat;

  late final PlanarReflectorComponent _oceanReflector;
  late final PlanarReflectorComponent _terrainReflector;

  final List<_FloatingVessel> _vessels = <_FloatingVessel>[];
  final List<Node> _horizonBeaconNodes = <Node>[];

  ShorePersistencePass? _shorePass;
  Scene? _mountedScene;

  ShorePersistencePass? get shorePersistencePass => _shorePass;

  /// Quality tier callback read per draw by [grassSelector] across all 3
  /// coastal foliage species.
  QualityLevel Function() grassLevel = () => QualityLevel.high;

  /// When true, draws every foliage tuft regardless of [grassLevel].
  bool grassFullDensity = false;

  int _totalFoliageTufts = 0;
  int get totalFoliageTufts => _totalFoliageTufts;

  double _oceanTime = 0.0;
  double _time = 0.0;
  double _weather = 0.0;
  double _night = 0.0;
  double _dockLanternBaseEmissive = 0.12;

  bool _seaEnabled = true;
  bool _planarReflectionEnabled = true;
  bool _foliageEnabled = true;
  bool _windEnabled = true;

  Future<void>? _building;
  bool _built = false;

  bool get isBuilt => _built;
  bool get isMounted => root.parent != null;

  /// True when planar reflection capture is effectively active (both the full
  /// sea and the planar reflection toggle are enabled).
  bool get isPlanarReflectionEffective =>
      _seaEnabled && _planarReflectionEnabled;

  /// Evaluates the Realistic ocean wave surface at world XZ [at] using the
  /// latest [oceanTime] supplied to [tick].
  ({vm.Vector3 displacement, vm.Vector3 normal}) sampleWater(vm.Vector2 at) =>
      waterSurface.evaluateAt(at, _oceanTime);

  /// Builds all meshes, textures, LUT, shaders, and scene nodes on first call;
  /// subsequent calls return the same future.
  Future<void> ensureBuilt() => _building ??= _build();

  Future<void> _build() async {
    final stopwatch = Stopwatch()..start();

    // 1. Kick off all CPU-heavy baking, terrain/ocean meshing, hero geometry,
    //    layout, foliage scatter, and spatial ordering on background isolates.
    final bakedTexturesFuture = compute(generateRealisticBakedTextures, 7);
    final terrainMeshFuture = seaY == -1.35
        ? compute(buildRealisticTerrainMeshData, 5)
        : compute(_buildRealisticTerrainMeshWithSeaY, (5, seaY));
    final oceanMeshFuture = compute(buildRealisticOceanMeshDataIsolate, 192);
    final simpleSeaMeshFuture =
        compute(_buildRealisticSimpleSeaMeshIsolate, (5, seaY));
    final ripplePixelsFuture = compute(_wavePixels, 256);
    final heroBundleFuture =
        compute(_buildRealisticHeroBundleIsolate, (5, seaY));

    // 2. Load all 9 mipmapped CC0 photogrammetry textures, the 32³ film LUT,
    //    and all `.fmat` materials/skies concurrently with the isolates.
    const repeatSampling = TextureSampling(
      mipmaps: true,
      addressMode: SamplerAddressMode.repeat,
    );
    final cc0TexturesFuture = Future.wait<Texture2D>(<Future<Texture2D>>[
      Texture2D.fromAsset(
        kRealisticSandAlbedoAsset,
        content: TextureContent.color,
        sampling: repeatSampling,
      ),
      Texture2D.fromAsset(
        kRealisticSandNormalAsset,
        content: TextureContent.normal,
        sampling: repeatSampling,
      ),
      Texture2D.fromAsset(
        kRealisticRockAlbedoAsset,
        content: TextureContent.color,
        sampling: repeatSampling,
      ),
      Texture2D.fromAsset(
        kRealisticRockNormalAsset,
        content: TextureContent.normal,
        sampling: repeatSampling,
      ),
      Texture2D.fromAsset(
        kRealisticGrassAlbedoAsset,
        content: TextureContent.color,
        sampling: repeatSampling,
      ),
      Texture2D.fromAsset(
        kRealisticBarkAlbedoAsset,
        content: TextureContent.color,
        sampling: repeatSampling,
      ),
      Texture2D.fromAsset(
        kRealisticBarkNormalAsset,
        content: TextureContent.normal,
        sampling: repeatSampling,
      ),
      Texture2D.fromAsset(
        kRealisticWoodAlbedoAsset,
        content: TextureContent.color,
        sampling: repeatSampling,
      ),
      Texture2D.fromAsset(
        kRealisticWoodNormalAsset,
        content: TextureContent.normal,
        sampling: repeatSampling,
      ),
    ]);
    final lutFuture = ColorLut.fromCubeAsset(kRealisticCinemaLutAsset);
    final materialsFuture =
        Future.wait<PreprocessedMaterial>(<Future<PreprocessedMaterial>>[
      loadFmatMaterial('assets/materials/island_ground_realistic.fmat'),
      loadFmatMaterial('assets/materials/ocean_realistic.fmat'),
      loadFmatMaterial('assets/materials/ocean_simple.fmat'),
      loadFmatMaterial('assets/materials/horizon_island.fmat'),
      loadFmatMaterial('assets/materials/bark_sway_realistic.fmat'),
      loadFmatMaterial('assets/materials/foliage_sway_realistic.fmat'),
      loadFmatMaterial('assets/materials/bark_sway_realistic.fmat'),
      loadFmatMaterial('assets/materials/grass.fmat'),
      loadFmatMaterial('assets/materials/grass.fmat'),
      loadFmatMaterial('assets/materials/grass.fmat'),
    ]);
    final skiesFuture = Future.wait<PreprocessedSky>(<Future<PreprocessedSky>>[
      loadFmatSky('assets/materials/island_sky_realistic.fmat'),
      loadFmatSky('assets/materials/island_sky_realistic.fmat'),
    ]);

    final cc0 = await cc0TexturesFuture;
    final sandAlbedo = cc0[0];
    final sandNormal = cc0[1];
    final rockAlbedo = cc0[2];
    final rockNormal = cc0[3];
    final grassAlbedo = cc0[4];
    final barkAlbedo = cc0[5];
    final barkNormal = cc0[6];
    final woodAlbedo = cc0[7];
    final woodNormal = cc0[8];

    colorLut = await lutFuture;

    final mats = await materialsFuture;
    _ground = mats[0];
    _ocean = mats[1];
    _simpleSea = mats[2];
    _horizonMat = mats[3];
    _palmTrunkMat = mats[4];
    _palmFrondMat = mats[5];
    _palmCoconutMat = mats[6];
    _fernGrassMat = mats[7];
    _turfMat = mats[8];
    _seaOatsMat = mats[9];

    final skies = await skiesFuture;
    sky = skies[0];
    _lightingSky = skies[1];

    final baked = await bakedTexturesFuture;
    final ripplePixels = await ripplePixelsFuture;

    // 3. Upload procedural mipmapped textures with exact wrap & content modes.
    final cloudMap = _upload(baked.cloudMap, TextureContent.data);
    final masksCloud = _upload(baked.masksCloud, TextureContent.data);
    final palmFrondAlbedo =
        _upload(baked.palmFrondAlbedo, TextureContent.color, clamp: true);
    final palmFrondNormal =
        _upload(baked.palmFrondNormal, TextureContent.normal, clamp: true);
    final rippleNormal = _upload(
      PixelImage(ripplePixels, 256, 256),
      TextureContent.normal,
    );

    // 4. Bind sky cloud atlas & construct Skybox + SkyEnvironment.
    for (final target in <PreprocessedSky>[sky, _lightingSky]) {
      target.parameters
        ..setTexture(
          'cloud_map',
          cloudMap.gpuTexture,
          sampler: cloudMap.sampledSampler,
        )
        ..setVec4('ground_color', vm.Vector4(0.08, 0.12, 0.16, 1.0))
        ..setVec4('cloud_params', vm.Vector4(0.0085, 0.0042, 1.0, 0.0));
    }
    skybox = Skybox(sky);
    skyEnvironment = SkyEnvironment(
      _lightingSky,
      refresh: SkyEnvironmentRefresh.manual,
      faceResolution: 64,
      equirectWidth: 256,
    );

    // 5. Realistic terrain + same-frame RenderStage.beforeScene ShorePersistencePass.
    terrain = RealisticIslandTerrain(seed: 5, seaLevel: seaY);
    final isApple = defaultTargetPlatform == TargetPlatform.iOS ||
        defaultTargetPlatform == TargetPlatform.macOS;
    final shorePass = ShorePersistencePass(
      terrain: terrain,
      seaY: seaY,
      oceanTime: () => _oceanTime,
      weather: () => _weather,
      playerPosition: playerPosition,
      resolution: isApple ? 128 : 64,
      minUploadInterval: isApple ? (1.0 / 30.0) : 0.10,
    );
    _shorePass = shorePass;

    // 6. Bind exact uniforms & 7 custom samplers on island_ground_realistic.fmat.
    _ground.parameters
      ..setFloat('time', 0.0)
      ..setVec4('water', vm.Vector4(seaY, 0.65, 1.0, 0.0))
      ..setVec4('caustic_light', vm.Vector4(1.0, 1.0, 1.0, 0.0))
      ..setVec4('shore_bounds', vm.Vector4(kShoreMapHalfExtent, 1.0, 0.0, 0.0))
      ..setVec4('cloud_params', vm.Vector4(0.014, 0.008, 0.28, 0.011))
      ..setVec4('sun_dir', vm.Vector4(0.4, 0.5, 0.6, 0.0))
      ..setTexture(
        'sand_albedo',
        sandAlbedo.gpuTexture,
        sampler: sandAlbedo.sampledSampler,
      )
      ..setTexture(
        'sand_normal',
        sandNormal.gpuTexture,
        sampler: sandNormal.sampledSampler,
      )
      ..setTexture(
        'rock_albedo',
        rockAlbedo.gpuTexture,
        sampler: rockAlbedo.sampledSampler,
      )
      ..setTexture(
        'rock_normal',
        rockNormal.gpuTexture,
        sampler: rockNormal.sampledSampler,
      )
      ..setTexture(
        'grass_albedo',
        grassAlbedo.gpuTexture,
        sampler: grassAlbedo.sampledSampler,
      )
      ..setTexture(
        'shore_map',
        shorePass.texture.gpuTexture,
        sampler: shorePass.texture.sampledSampler,
      )
      ..setTexture(
        'masks_cloud',
        masksCloud.gpuTexture,
        sampler: masksCloud.sampledSampler,
      );

    // 7. Bind exact uniforms & samplers on ocean_realistic.fmat & ocean_simple.fmat.
    final packed = packOceanWaves(waterSurface.waves);
    _ocean.parameters
      ..setFloat('time', 0.0)
      ..setMat4('wave_shape', packed.shape)
      ..setMat4('wave_motion', packed.motion)
      ..setVec4('wave_shape_4', packed.shape4)
      ..setVec4('wave_motion_4', packed.motion4)
      ..setVec4('wave_shape_5', packed.shape5)
      ..setVec4('wave_motion_5', packed.motion5)
      ..setVec4('fade', vm.Vector4(80.0, 180.0, 400.0, 475.0))
      ..setVec4('shore_bounds', vm.Vector4(kShoreMapHalfExtent, 1.0, 0.0, 0.0))
      ..setVec4('cloud_params', vm.Vector4(0.014, 0.008, 0.26, 0.011))
      ..setTexture(
        'ripple_normal',
        rippleNormal.gpuTexture,
        sampler: rippleNormal.sampledSampler,
      )
      ..setTexture(
        'foam_texture',
        masksCloud.gpuTexture,
        sampler: masksCloud.sampledSampler,
      )
      ..setTexture(
        'shore_map',
        shorePass.texture.gpuTexture,
        sampler: shorePass.texture.sampledSampler,
      )
      ..setTexture(
        'cloud_map',
        cloudMap.gpuTexture,
        sampler: cloudMap.sampledSampler,
      );

    _simpleSea.parameters
      ..setFloat('time', 0.0)
      ..setMat4('wave_shape', packed.shape)
      ..setMat4('wave_motion', packed.motion)
      ..setVec4('wave_shape_4', packed.shape4)
      ..setVec4('wave_motion_4', packed.motion4)
      ..setVec4('wave_shape_5', packed.shape5)
      ..setVec4('wave_motion_5', packed.motion5)
      ..setVec4('fade', vm.Vector4(80.0, 180.0, 400.0, 475.0))
      ..setVec4('seabed', vm.Vector4(0.55, 0.5, 0.36, kSimpleSeaDepthScale))
      ..setTexture(
        'ripple_normal',
        rippleNormal.gpuTexture,
        sampler: rippleNormal.sampledSampler,
      )
      ..setTexture(
        'foam_texture',
        masksCloud.gpuTexture,
        sampler: masksCloud.sampledSampler,
      );

    // 8. Build terrain + ocean sharing ONE co-planar PlanarReflectorComponent
    //    at y = seaY (reflectionGroupId: kRealisticReflectionGroupId).
    final terrainData = await terrainMeshFuture;
    terrainNode = Node(
      name: 'real_terrain',
      mesh: Mesh(MeshGeometry.fromMeshData(terrainData), _ground),
    )
      ..position = vm.Vector3(0.0, -seaY, 0.0)
      ..shadowStatic = true;

    final reflOn = isPlanarReflectionEffective;
    _terrainReflector = PlanarReflectorComponent(
      resolutionScale: 0.5,
      layerMask: kRenderLayerAll & ~kSuperUltraNoReflectLayer,
      reflectionGroupId: kRealisticReflectionGroupId,
    )..enabled = reflOn;

    terrainReflectorAnchor = Node(name: 'real_terrain_reflector_anchor')
      ..position = vm.Vector3(0.0, seaY, 0.0)
      ..addComponent(_terrainReflector)
      ..add(terrainNode);

    final oceanData = await oceanMeshFuture;
    _oceanReflector = PlanarReflectorComponent(
      resolutionScale: 0.5,
      layerMask: kRenderLayerAll & ~kSuperUltraNoReflectLayer,
      reflectionGroupId: kRealisticReflectionGroupId,
    )..enabled = reflOn;

    oceanNode = Node(
      name: 'real_ocean',
      mesh: Mesh(MeshGeometry.fromMeshData(oceanData), _ocean),
    )
      ..position = vm.Vector3(0.0, seaY, 0.0)
      ..shadowCastingMode = ShadowCastingMode.off
      ..frustumCulled = false
      ..layers = kSuperUltraNoReflectLayer
      ..addComponent(_oceanReflector);

    final simpleSeaData = await simpleSeaMeshFuture;
    simpleSeaNode = Node(
      name: 'real_simple_sea',
      mesh: Mesh(MeshGeometry.fromMeshData(simpleSeaData), _simpleSea),
    )
      ..position = vm.Vector3(0.0, seaY, 0.0)
      ..shadowCastingMode = ShadowCastingMode.off
      ..frustumCulled = false
      ..layers = kSuperUltraNoReflectLayer;

    // 9. Assemble hybrid mid-poly coastal hero props & horizon archipelago.
    final bundle = await heroBundleFuture;
    layout = bundle.layout;
    propsRoot = Node(name: 'real_props');

    // 9a. Coconut palms (15 instances across 3 InstancedMesh batches).
    final trunkHeight = bundle.palmParts.trunkHeight;
    _palmTrunkMat.parameters
      ..setVec4('base_color', vm.Vector4(1.0, 1.0, 1.0, 1.0))
      ..setVec4('sway', vm.Vector4(trunkHeight, 0.36, 0.0, 1.0))
      ..setVec4('surface', vm.Vector4(0.88, 0.0, 0.0, 1.15))
      ..setTexture(
        'albedo_map',
        barkAlbedo.gpuTexture,
        sampler: barkAlbedo.sampledSampler,
      )
      ..setTexture(
        'normal_map',
        barkNormal.gpuTexture,
        sampler: barkNormal.sampledSampler,
      );

    _palmFrondMat.parameters
      ..setVec4('base_color', vm.Vector4(1.0, 1.0, 1.0, 1.0))
      ..setVec4('sway', vm.Vector4(trunkHeight, 0.36, 0.065, 1.0))
      ..setVec4('surface', vm.Vector4(0.52, 1.0, 0.42, 0.95))
      ..setTexture(
        'albedo_map',
        palmFrondAlbedo.gpuTexture,
        sampler: palmFrondAlbedo.sampledSampler,
      )
      ..setTexture(
        'normal_map',
        palmFrondNormal.gpuTexture,
        sampler: palmFrondNormal.sampledSampler,
      );

    _palmCoconutMat.parameters
      ..setVec4('base_color', vm.Vector4(1.0, 1.0, 1.0, 1.0))
      ..setVec4('sway', vm.Vector4(trunkHeight, 0.36, 0.01, 1.0))
      ..setVec4('surface', vm.Vector4(0.72, 0.5, 0.0, 0.0));

    final trunkBatch = InstancedMesh(
      geometry: MeshGeometry.fromMeshData(bundle.palmParts.trunk),
      material: _palmTrunkMat,
      cullInstances: false,
    );
    final frondBatch = InstancedMesh(
      geometry: MeshGeometry.fromMeshData(bundle.palmParts.fronds),
      material: _palmFrondMat,
      cullInstances: false,
    );
    final coconutBatch = InstancedMesh(
      geometry: MeshGeometry.fromMeshData(bundle.palmParts.coconuts),
      material: _palmCoconutMat,
      cullInstances: false,
    );
    for (final palm in layout.palms) {
      final xform = vm.Matrix4.compose(
        palm.position,
        vm.Quaternion.axisAngle(vm.Vector3(0.0, 1.0, 0.0), palm.yaw),
        vm.Vector3.all(palm.scale),
      );
      trunkBatch.addInstance(xform);
      frondBatch.addInstance(xform);
      coconutBatch.addInstance(xform);
    }
    final coconutsNode = Node(name: 'real_palm_coconuts')
      ..shadowCastingMode = ShadowCastingMode.off
      ..layers = kSuperUltraNoReflectLayer
      ..addComponent(InstancedMeshComponent(coconutBatch));
    palmsNode = Node(name: 'real_palms')
      ..addComponent(InstancedMeshComponent(trunkBatch))
      ..addComponent(InstancedMeshComponent(frondBatch))
      ..add(coconutsNode);
    propsRoot.add(palmsNode);

    // 9b. Coastal boulders (20 instances across 3 variants, shadowStatic).
    _boulderMat = PhysicallyBasedMaterial(
      baseColorTexture: rockAlbedo,
      normalTexture: rockNormal,
    )
      ..normalScale = 1.1
      ..metallicFactor = 0.0
      ..roughnessFactor = 0.82;

    final rockBatches = <InstancedMesh>[
      for (var v = 0; v < 3; v++)
        InstancedMesh(
          geometry: MeshGeometry.fromMeshData(bundle.boulders[v]),
          material: _boulderMat,
          cullInstances: false,
        ),
    ];
    for (final rock in layout.rocks) {
      final variant = rock.variant.abs() % 3;
      rockBatches[variant].addInstance(
        vm.Matrix4.compose(
          rock.position,
          vm.Quaternion.axisAngle(vm.Vector3(0.0, 1.0, 0.0), rock.yaw),
          vm.Vector3.all(rock.scale),
        ),
      );
    }
    rocksNode = Node(name: 'real_rocks')..shadowStatic = true;
    for (final batch in rockBatches) {
      if (batch.instanceCount > 0) {
        rocksNode.addComponent(InstancedMeshComponent(batch));
      }
    }
    propsRoot.add(rocksNode);

    // 9c. Weathered wooden pier/dock with ropes & dusk/night emissive lanterns.
    _dockWoodMat = PhysicallyBasedMaterial(
      baseColorTexture: woodAlbedo,
      normalTexture: woodNormal,
    )
      ..normalScale = 1.05
      ..metallicFactor = 0.0
      ..roughnessFactor = 0.80;

    final dockRopeMat = PhysicallyBasedMaterial()
      ..baseColorFactor = vm.Vector4(0.52, 0.42, 0.28, 1.0)
      ..vertexColorWeight = 0.0
      ..metallicFactor = 0.0
      ..roughnessFactor = 0.94;

    _dockLanternMat = PhysicallyBasedMaterial()
      ..baseColorFactor = vm.Vector4(0.95, 0.84, 0.60, 1.0)
      ..emissiveFactor = vm.Vector4(1.0, 0.64, 0.22, 1.0)
      ..emissiveStrength = _dockLanternBaseEmissive
      ..metallicFactor = 0.0
      ..roughnessFactor = 0.20;

    final dockWoodNode = Node(
      name: 'real_dock_wood',
      mesh: Mesh(MeshGeometry.fromMeshData(bundle.dockParts.wood), _dockWoodMat),
    )..shadowStatic = true;
    final dockRopeNode = Node(
      name: 'real_dock_ropes',
      mesh: Mesh(MeshGeometry.fromMeshData(bundle.dockParts.ropes), dockRopeMat),
    )
      ..shadowCastingMode = ShadowCastingMode.off
      ..layers = kSuperUltraNoReflectLayer;
    final dockLanternNode = Node(
      name: 'real_dock_lanterns',
      mesh: Mesh(
        MeshGeometry.fromMeshData(bundle.dockParts.lanternGlass),
        _dockLanternMat,
      ),
    )..shadowCastingMode = ShadowCastingMode.off;

    dockNode = Node(name: 'real_dock')
      ..position = layout.dock.position.clone()
      ..rotation =
          vm.Quaternion.axisAngle(vm.Vector3(0.0, 1.0, 0.0), layout.dock.yaw)
      ..shadowStatic = true
      ..add(dockWoodNode)
      ..add(dockRopeNode)
      ..add(dockLanternNode);
    propsRoot.add(dockNode);

    // 9d. Moored wooden skiffs & coastal buoys dynamically riding waves.
    final skiffHullGeo = MeshGeometry.fromMeshData(bundle.skiffParts.hull);
    final skiffTrimGeo = MeshGeometry.fromMeshData(bundle.skiffParts.trim);
    final skiffHullMat = PhysicallyBasedMaterial(
      baseColorTexture: woodAlbedo,
      normalTexture: woodNormal,
    )
      ..normalScale = 1.0
      ..metallicFactor = 0.0
      ..roughnessFactor = 0.72;
    final skiffTrimTealMat = PhysicallyBasedMaterial()
      ..baseColorFactor = vm.Vector4(0.92, 0.98, 1.0, 1.0)
      ..metallicFactor = 0.0
      ..roughnessFactor = 0.58;
    final skiffTrimIvoryMat = PhysicallyBasedMaterial()
      ..baseColorFactor = vm.Vector4(1.0, 0.96, 0.88, 1.0)
      ..metallicFactor = 0.0
      ..roughnessFactor = 0.62;

    for (var i = 0; i < layout.boats.length; i++) {
      final boat = layout.boats[i];
      final hullChild = Node(
        name: 'real_skiff_${i}_hull',
        mesh: Mesh(skiffHullGeo, skiffHullMat),
      )..shadowCastingMode = ShadowCastingMode.off;
      final trimChild = Node(
        name: 'real_skiff_${i}_trim',
        mesh: Mesh(
          skiffTrimGeo,
          boat.variant.isEven ? skiffTrimTealMat : skiffTrimIvoryMat,
        ),
      )..shadowCastingMode = ShadowCastingMode.off;
      final skiffNode = Node(name: 'real_skiff_$i')
        ..position = boat.position.clone()
        ..rotation =
            vm.Quaternion.axisAngle(vm.Vector3(0.0, 1.0, 0.0), boat.yaw)
        ..scale = vm.Vector3.all(boat.scale)
        ..shadowCastingMode = ShadowCastingMode.off
        ..add(hullChild)
        ..add(trimChild);
      propsRoot.add(skiffNode);
      _vessels.add(
        _FloatingVessel(
          node: skiffNode,
          anchorX: boat.position.x,
          anchorZ: boat.position.z,
          baseYaw: boat.yaw,
          draftOffset: 0.02,
          tiltScale: 0.55,
          surgeScale: 0.32,
          phase: i * 1.9 + 0.4,
        ),
      );
    }

    final buoyGeo = MeshGeometry.fromMeshData(bundle.buoyMesh);
    final buoyMatPrimary = PhysicallyBasedMaterial()
      ..baseColorFactor = vm.Vector4(1.0, 1.0, 1.0, 1.0)
      ..metallicFactor = 0.06
      ..roughnessFactor = 0.50;
    final buoyMatWeathered = PhysicallyBasedMaterial()
      ..baseColorFactor = vm.Vector4(0.88, 0.96, 0.98, 1.0)
      ..metallicFactor = 0.06
      ..roughnessFactor = 0.58;

    for (var i = 0; i < layout.buoys.length; i++) {
      final buoy = layout.buoys[i];
      final buoyNode = Node(
        name: 'real_buoy_$i',
        mesh: Mesh(
          buoyGeo,
          buoy.variant.isEven ? buoyMatPrimary : buoyMatWeathered,
        ),
      )
        ..position = buoy.position.clone()
        ..rotation =
            vm.Quaternion.axisAngle(vm.Vector3(0.0, 1.0, 0.0), buoy.yaw)
        ..scale = vm.Vector3.all(buoy.scale)
        ..shadowCastingMode = ShadowCastingMode.off;
      propsRoot.add(buoyNode);
      _vessels.add(
        _FloatingVessel(
          node: buoyNode,
          anchorX: buoy.position.x,
          anchorZ: buoy.position.z,
          baseYaw: buoy.yaw,
          draftOffset: 0.04,
          tiltScale: 0.78,
          surgeScale: 0.42,
          phase: i * 2.4 + 1.3,
        ),
      );
    }

    // 9e. Distant horizon archipelago + 2 warm HDR night beacon spheres.
    horizonIslandsNode = Node(
      name: 'real_horizon_islands',
      mesh: Mesh(MeshGeometry.fromMeshData(bundle.horizonMesh), _horizonMat),
    )
      ..shadowCastingMode = ShadowCastingMode.off
      ..frustumCulled = false;

    _horizonBeaconMat = PhysicallyBasedMaterial()
      ..baseColorFactor = vm.Vector4(1.0, 0.86, 0.50, 1.0)
      ..emissiveFactor = vm.Vector4(1.0, 0.68, 0.24, 1.0)
      ..emissiveStrength = 0.0
      ..metallicFactor = 0.0
      ..roughnessFactor = 0.25;

    final beaconGeo = SphereGeometry(radius: 0.65, segments: 10, rings: 8);
    for (var i = 0; i < horizonBeaconPositions.length; i++) {
      final beaconNode = Node(
        name: 'real_horizon_beacon_$i',
        mesh: Mesh(beaconGeo, _horizonBeaconMat),
      )
        ..position = horizonBeaconPositions[i].clone()
        ..shadowCastingMode = ShadowCastingMode.off
        ..frustumCulled = false
        ..visible = false;
      horizonIslandsNode.add(beaconNode);
      _horizonBeaconNodes.add(beaconNode);
    }

    // 10. 3-species Early-Z instanced coastal foliage understory (`turf`,
    //     `seaOats`, `ferns`) — all running `grass.fmat` with zero `discard`.
    final turfBatch = _buildFoliageBatch(
      meshData: bundle.turfMesh,
      material: _turfMat,
      instances: bundle.orderedTurf,
    );
    final seaOatsBatch = _buildFoliageBatch(
      meshData: bundle.seaOatMesh,
      material: _seaOatsMat,
      instances: bundle.orderedSeaOats,
    );
    final fernBatch = _buildFoliageBatch(
      meshData: bundle.fernMesh,
      material: _fernGrassMat,
      instances: bundle.orderedFerns,
    );
    _totalFoliageTufts = bundle.orderedTurf.length +
        bundle.orderedSeaOats.length +
        bundle.orderedFerns.length;

    final turfNode = Node(name: 'real_turf')
      ..shadowCastingMode = ShadowCastingMode.off
      ..layers = kSuperUltraNoReflectLayer
      ..addComponent(InstancedMeshComponent(turfBatch));
    final seaOatsNode = Node(name: 'real_sea_oats')
      ..shadowCastingMode = ShadowCastingMode.off
      ..layers = kSuperUltraNoReflectLayer
      ..addComponent(InstancedMeshComponent(seaOatsBatch));
    final fernsNode = Node(name: 'real_ferns')
      ..shadowCastingMode = ShadowCastingMode.off
      ..layers = kSuperUltraNoReflectLayer
      ..addComponent(InstancedMeshComponent(fernBatch));

    foliageRoot = Node(name: 'real_foliage')
      ..add(turfNode)
      ..add(seaOatsNode)
      ..add(fernsNode);

    _foliageGroup = MaterialGroup(<PreprocessedMaterial>[
      _turfMat,
      _seaOatsMat,
      _fernGrassMat,
      _palmTrunkMat,
      _palmFrondMat,
      _palmCoconutMat,
    ]);

    // 11. Realistic MarineLifeRig aligned with the sculpted Realistic cove.
    marineLife = MarineLifeRig(
      terrain: terrain,
      seaY: seaY,
      playerPosition: playerPosition,
      layerMask: kSuperUltraNoReflectLayer,
    );

    // 12. Assemble root hierarchy according to active feature toggles.
    root
      ..add(terrainReflectorAnchor)
      ..add(propsRoot)
      ..add(horizonIslandsNode)
      ..add(marineLife.root)
      ..add(_seaEnabled ? oceanNode : simpleSeaNode);
    if (_foliageEnabled) {
      root.add(foliageRoot);
    }

    _built = true;
    _updateFloatingVessels(0.0);
    _applyWindUniforms();

    debugPrint(
      'realistic: built in ${stopwatch.elapsedMilliseconds} ms '
      '(${terrainData.triangleCount} terrain tris, '
      '${oceanData.triangleCount} sea tris, '
      '${layout.palms.length} palms, ${layout.rocks.length} rocks, '
      '$_totalFoliageTufts foliage tufts)',
    );
  }

  InstancedMesh _buildFoliageBatch({
    required MeshData meshData,
    required PreprocessedMaterial material,
    required List<(vm.Matrix4, vm.Vector4)> instances,
  }) {
    final batch = InstancedMesh(
      geometry: MeshGeometry.fromMeshData(meshData),
      material: material,
    )..drawSelector = grassSelector(
        total: instances.length,
        level: () => grassLevel(),
        full: () => grassFullDensity,
      );
    for (final (transform, tint) in instances) {
      batch.addInstance(transform, color: tint);
    }
    return batch;
  }

  Texture2D _upload(
    PixelImage image,
    TextureContent content, {
    bool clamp = false,
  }) {
    return Texture2D.fromPixels(
      image.pixels,
      image.width,
      image.height,
      content: content,
      sampling: TextureSampling(
        mipmaps: true,
        addressMode:
            clamp ? SamplerAddressMode.clampToEdge : SamplerAddressMode.repeat,
      ),
    );
  }

  /// Mounts the Realistic rig and its [RenderStage.beforeScene] shore
  /// persistence pass onto [scene].
  void mount(Scene scene) {
    if (!_built) {
      return;
    }
    if (root.parent == null) {
      scene.add(root);
      _mountedScene = scene;
      final pass = _shorePass;
      if (pass != null) {
        scene.addRenderPass(pass);
      }
    }
  }

  /// Detaches the Realistic rig and removes its shore persistence pass.
  void unmount() {
    setSkyFlash(vm.Vector3(0.0, 1.0, 0.0), 0.0);
    final pass = _shorePass;
    if (pass != null) {
      _mountedScene?.removeRenderPass(pass);
    }
    _mountedScene = null;
    if (root.parent != null) {
      root.detach();
    }
  }

  /// Toggles between full refractive/reflective [oceanNode] and opaque
  /// [simpleSeaNode] (for the Effects menu Sea switch). Disabling the sea also
  /// disables planar reflection capture so neither ocean nor wet beach runs
  /// an offscreen reflection pass.
  void setSeaEnabled(bool on) {
    _seaEnabled = on;
    if (!_built) {
      return;
    }
    _setMountedChild(oceanNode, on);
    _setMountedChild(simpleSeaNode, !on);
    _syncPlanarReflectors();
  }

  /// Toggles planar reflection capture on BOTH co-planar reflectors
  /// ([oceanNode] and [terrainReflectorAnchor]) so turning it off skips the
  /// offscreen reflection capture completely.
  void setPlanarReflectionEnabled(bool on) {
    _planarReflectionEnabled = on;
    if (!_built) {
      return;
    }
    _syncPlanarReflectors();
  }

  void _syncPlanarReflectors() {
    final reflOn = isPlanarReflectionEffective;
    _oceanReflector.enabled = reflOn;
    _terrainReflector.enabled = reflOn;
  }

  /// Toggles the 3-species coastal foliage understory (`turf`, `seaOats`,
  /// `ferns`).
  void setFoliageEnabled(bool on) {
    _foliageEnabled = on;
    if (!_built) {
      return;
    }
    _setMountedChild(foliageRoot, on);
  }

  /// Toggles animated wind bend/flutter across palms, ferns, turf, and dune
  /// sea oats.
  void setWindEnabled(bool on) {
    _windEnabled = on;
    if (!_built) {
      return;
    }
    _applyWindUniforms();
  }

  void _setMountedChild(Node child, bool mounted) {
    if (mounted && child.parent == null) {
      root.add(child);
    } else if (!mounted && child.parent != null) {
      child.detach();
    }
  }

  /// Illuminates the sky's cloud deck around a storm lightning strike.
  void setSkyFlash(vm.Vector3 direction, double flash) {
    if (!_built) {
      return;
    }
    sky.parameters.setVec4(
      'flash',
      vm.Vector4(direction.x, direction.y, direction.z, flash),
    );
  }

  /// Pushes the active time-of-day, weather, and shadow-casting key light into
  /// all Realistic sky, ocean, ground, horizon, foliage, dock lantern, and
  /// marine-life systems.
  void applyLighting({
    required vm.Vector3 sunDirection,
    required vm.Vector3 moonDirection,
    required double night,
    required vm.Vector3 keyDirection,
    required vm.Vector3 keyRadiance,
    required double ambient,
    required double weather,
  }) {
    _weather = weather.clamp(0.0, 1.0);
    _night = night.clamp(0.0, 1.0);
    if (!_built) {
      return;
    }

    final sun = sunDirection.length2 > 1e-10
        ? sunDirection.normalized()
        : vm.Vector3(0.0, 1.0, 0.0);
    final moon = moonDirection.length2 > 1e-10
        ? moonDirection.normalized()
        : vm.Vector3(0.0, 1.0, 0.0);
    final key = keyDirection.length2 > 1e-10
        ? keyDirection.normalized()
        : vm.Vector3(0.0, 1.0, 0.0);

    for (final target in <PreprocessedSky>[sky, _lightingSky]) {
      target.parameters
        ..setVec4(
          'sun_direction',
          vm.Vector4(sun.x, sun.y, sun.z, kSunDiscRadius),
        )
        ..setVec4(
          'moon_direction',
          vm.Vector4(moon.x, moon.y, moon.z, kMoonDiscRadius),
        );
    }
    _lightingSky.parameters
      ..setVec4('sky_params', vm.Vector4(3.0, 0.72, 1.0, _night))
      ..setVec4('mie', vm.Vector4(0.69, 0.73, 0.81, 0.004))
      ..setVec4('grade', vm.Vector4(0.5, 0.9, _weather, 0.0))
      ..setVec4('cloud_params', vm.Vector4(0.0085, 0.0042, 0.85, 0.0));
    sky.parameters
      ..setVec4('rayleigh', vm.Vector4(0.22, 0.41, 0.66, 1.0))
      ..setVec4('sky_params', vm.Vector4(3.0, 0.85, 1.0, _night))
      ..setVec4('mie', vm.Vector4(0.69, 0.73, 0.81, 0.003))
      ..setVec4('grade', vm.Vector4(0.44, 2.8, _weather, 0.0))
      ..setVec4('cloud_params', vm.Vector4(0.0085, 0.0042, 1.0, 0.0));

    _foliageGroup
      ..setVec4('sun_dir', vm.Vector4(key.x, key.y, key.z, _weather))
      ..setVec4(
        'sun_color',
        vm.Vector4(keyRadiance.x, keyRadiance.y, keyRadiance.z, 0.0),
      );

    final elevation = math.max(key.y, 0.0);
    final golden = _smoothstep(-0.04, 0.07, sun.y) *
        (1.0 - _smoothstep(0.14, 0.29, sun.y)) *
        (1.0 - _weather);
    final skyTint = (vm.Vector3(0.55, 0.66, 0.78) * (1.0 - 0.35 * golden) +
            vm.Vector3(0.82, 0.58, 0.38) * (0.35 * golden)) *
        (ambient * 0.9);
    final water = keyRadiance * (0.14 + 0.22 * elevation) + skyTint;

    _ocean.parameters
      ..setVec4('water_light', vm.Vector4(water.x, water.y, water.z, 1.0))
      ..setVec4(
        'sun_dir',
        vm.Vector4(
          key.x,
          key.y,
          key.z,
          (1.0 - _weather) * (1.0 - 0.55 * _night),
        ),
      )
      ..setVec4(
        'ripple',
        vm.Vector4(0.34, 0.06, 0.018 * (1.0 + _weather), _weather),
      )
      ..setVec4('foam', vm.Vector4(0.55, 0.13, 1.0, _night))
      ..setVec4('cloud_params', vm.Vector4(0.014, 0.008, 0.26, 0.011));
    _simpleSea.parameters
        .setVec4('water_light', vm.Vector4(water.x, water.y, water.z, 1.0));

    final caustic =
        keyRadiance * (0.38 + 0.65 * elevation) * (1.0 - 0.85 * _night);
    _ground.parameters
      ..setVec4(
        'caustic_light',
        vm.Vector4(caustic.x, caustic.y, caustic.z, _night),
      )
      ..setVec4(
        'water',
        vm.Vector4(seaY, 0.65 * (1.0 - 0.7 * _weather), 1.0, _weather),
      )
      ..setVec4('sun_dir', vm.Vector4(key.x, key.y, key.z, 0.0))
      ..setVec4('cloud_params', vm.Vector4(0.014, 0.008, 0.28, 0.011));

    // Horizon archipelago atmospheric haze & warm distant night beacons.
    final goldenDay = golden * (1.0 - _night);
    final clearHaze =
        vm.Vector3(0.52, 0.66, 0.80) * (1.0 - _night) * (1.0 - goldenDay) +
            vm.Vector3(0.92, 0.56, 0.34) * goldenDay +
            vm.Vector3(0.018, 0.032, 0.068) * _night;
    final rainHaze = vm.Vector3(0.36, 0.40, 0.45) * (1.0 - _night) +
        vm.Vector3(0.015, 0.022, 0.036) * _night;
    final haze = clearHaze * (1.0 - _weather) + rainHaze * _weather;
    final hazeStrength = (0.58 + 0.30 * _weather).clamp(0.0, 0.92);
    _horizonMat.parameters
      ..setVec4('horizon_fog', vm.Vector4(haze.x, haze.y, haze.z, hazeStrength))
      ..setVec4('sun_dir', vm.Vector4(key.x, key.y, key.z, _night))
      ..setVec4(
        'sun_color',
        vm.Vector4(keyRadiance.x, keyRadiance.y, keyRadiance.z, 0.0),
      );

    final beaconGlow = _smoothstep(0.28, 0.82, _night);
    _horizonBeaconMat.emissiveStrength = 8.5 * beaconGlow;
    final beaconsVisible = beaconGlow > 0.01;
    for (final beacon in _horizonBeaconNodes) {
      beacon.visible = beaconsVisible;
    }

    // Warm coastal pier lantern HDR emissive glow at dusk/night (no extra light).
    final duskGlow = _smoothstep(0.18, 0.78, _night);
    _dockLanternBaseEmissive = 0.12 + 6.8 * duskGlow;
    _dockLanternMat.emissiveStrength = _dockLanternBaseEmissive;

    // Rain-dampened specular gloss on weathered boulders & pier timber.
    _boulderMat.roughnessFactor = 0.82 - 0.34 * _weather;
    _dockWoodMat.roughnessFactor = 0.80 - 0.32 * _weather;

    marineLife.setEnvironment(night: _night, weather: _weather);
  }

  /// Advances shader clocks, foliage wind/player-parting, wave-riding skiffs
  /// & buoys, subtle lantern warmth flicker, and marine life.
  void tick(
    double deltaSeconds, {
    required double oceanTime,
    required double time,
    required double weather,
  }) {
    if (!_built || deltaSeconds <= 0.0) {
      return;
    }
    _oceanTime = oceanTime;
    _time = time;
    _weather = weather.clamp(0.0, 1.0);

    _ocean.parameters.setFloat('time', oceanTime);
    _simpleSea.parameters.setFloat('time', oceanTime);
    _ground.parameters.setFloat('time', oceanTime);
    sky.parameters.setVec4('extras', vm.Vector4(time, 2.2, 1.0, 1.0));

    final player = playerPosition();
    final fireIntensity = campfireIntensity();
    final playerVec = vm.Vector4(player.x, player.y, player.z, 0.85);
    final campfireVec = vm.Vector4(
      campfireBase.x,
      campfireBase.y + 0.35,
      campfireBase.z,
      fireIntensity,
    );

    _turfMat.parameters
      ..setFloat('time', time)
      ..setVec4('player', playerVec)
      ..setVec4('campfire', campfireVec);
    _seaOatsMat.parameters
      ..setFloat('time', time)
      ..setVec4('player', playerVec)
      ..setVec4('campfire', campfireVec);
    _fernGrassMat.parameters
      ..setFloat('time', time)
      ..setVec4('player', playerVec)
      ..setVec4('campfire', campfireVec);

    _applyWindUniforms();
    _updateFloatingVessels(deltaSeconds);

    if (_night > 0.18) {
      final flicker = 1.0 +
          0.045 * math.sin(time * 6.4) +
          0.025 * math.sin(time * 13.7 + 1.1);
      _dockLanternMat.emissiveStrength = _dockLanternBaseEmissive * flicker;
    }

    marineLife.tick(deltaSeconds);
  }

  void _applyWindUniforms() {
    if (_windEnabled) {
      final turfWind = grassWindVector(_weather);
      final oatWind = vm.Vector4(
        turfWind.x * 1.28,
        turfWind.y * 1.28,
        turfWind.z * 0.88,
        0.0,
      );
      final fernWind = vm.Vector4(
        turfWind.x * 0.45,
        turfWind.y * 0.45,
        turfWind.z * 0.72,
        0.0,
      );
      _turfMat.parameters.setVec4('wind', turfWind);
      _seaOatsMat.parameters.setVec4('wind', oatWind);
      _fernGrassMat.parameters.setVec4('wind', fernWind);

      final canopyWind = windFor(weather: _weather, time: _time).shaderParams;
      _palmTrunkMat.parameters.setVec4('wind', canopyWind);
      _palmFrondMat.parameters.setVec4('wind', canopyWind);
      _palmCoconutMat.parameters.setVec4('wind', canopyWind);
    } else {
      final calmGrass = vm.Vector4(0.0, 0.0, 1.0, 0.0);
      final calmCanopy = vm.Vector4(0.0, 0.0, 0.0, _time);
      _turfMat.parameters.setVec4('wind', calmGrass);
      _seaOatsMat.parameters.setVec4('wind', calmGrass);
      _fernGrassMat.parameters.setVec4('wind', calmGrass);
      _palmTrunkMat.parameters.setVec4('wind', calmCanopy);
      _palmFrondMat.parameters.setVec4('wind', calmCanopy);
      _palmCoconutMat.parameters.setVec4('wind', calmCanopy);
    }
  }

  void _updateFloatingVessels(double deltaSeconds) {
    final up = vm.Vector3(0.0, 1.0, 0.0);
    final blend = deltaSeconds <= 0.0
        ? 1.0
        : (1.0 - math.exp(-deltaSeconds * 6.5)).clamp(0.0, 1.0);
    for (final vessel in _vessels) {
      final sample = sampleWater(vm.Vector2(vessel.anchorX, vessel.anchorZ));
      final targetPos = vm.Vector3(
        vessel.anchorX + sample.displacement.x * vessel.surgeScale,
        seaY + sample.displacement.y + vessel.draftOffset,
        vessel.anchorZ + sample.displacement.z * vessel.surgeScale,
      );
      final waveN = sample.normal.length2 > 1e-8
          ? sample.normal.normalized()
          : up;
      final dampedUp = vm.Vector3(
        waveN.x * vessel.tiltScale,
        1.0 + (waveN.y - 1.0) * vessel.tiltScale,
        waveN.z * vessel.tiltScale,
      )..normalize();
      final yawDrift = 0.04 * math.sin(_oceanTime * 0.55 + vessel.phase);
      final yawQuat = vm.Quaternion.axisAngle(up, vessel.baseYaw + yawDrift);
      final tiltQuat = _alignUpTo(dampedUp);
      final targetRot = tiltQuat * yawQuat;

      if (blend >= 0.999) {
        vessel.smoothedPos.setFrom(targetPos);
        vessel.smoothedRot.setFrom(targetRot);
      } else {
        vessel.smoothedPos
          ..x += (targetPos.x - vessel.smoothedPos.x) * blend
          ..y += (targetPos.y - vessel.smoothedPos.y) * blend
          ..z += (targetPos.z - vessel.smoothedPos.z) * blend;
        vessel.smoothedRot = vessel.smoothedRot.slerp(targetRot, blend);
      }
      vessel.node
        ..position = vessel.smoothedPos.clone()
        ..rotation = vessel.smoothedRot.clone();
    }
  }

  static Uint8List _wavePixels(int size) =>
      generateWaveNormalPixels(size: size);
}

// ------------------------------------------------------------------- helpers

class _FloatingVessel {
  _FloatingVessel({
    required this.node,
    required this.anchorX,
    required this.anchorZ,
    required this.baseYaw,
    required this.draftOffset,
    required this.tiltScale,
    required this.surgeScale,
    required this.phase,
  })  : smoothedPos = node.position.clone(),
        smoothedRot = node.rotation.clone();

  final Node node;
  final double anchorX;
  final double anchorZ;
  final double baseYaw;
  final double draftOffset;
  final double tiltScale;
  final double surgeScale;
  final double phase;

  final vm.Vector3 smoothedPos;
  vm.Quaternion smoothedRot;
}

class _RealisticHeroBundle {
  const _RealisticHeroBundle({
    required this.layout,
    required this.palmParts,
    required this.boulders,
    required this.dockParts,
    required this.skiffParts,
    required this.buoyMesh,
    required this.horizonMesh,
    required this.turfMesh,
    required this.seaOatMesh,
    required this.fernMesh,
    required this.orderedTurf,
    required this.orderedSeaOats,
    required this.orderedFerns,
  });

  final RealisticWorldLayout layout;
  final PalmTreeMeshParts palmParts;
  final List<MeshData> boulders;
  final WoodenDockMeshParts dockParts;
  final BoatMeshParts skiffParts;
  final MeshData buoyMesh;
  final MeshData horizonMesh;
  final MeshData turfMesh;
  final MeshData seaOatMesh;
  final MeshData fernMesh;
  final List<(vm.Matrix4, vm.Vector4)> orderedTurf;
  final List<(vm.Matrix4, vm.Vector4)> orderedSeaOats;
  final List<(vm.Matrix4, vm.Vector4)> orderedFerns;
}

MeshData _buildRealisticTerrainMeshWithSeaY((int, double) args) =>
    RealisticIslandTerrain(seed: args.$1, seaLevel: args.$2).buildMesh();

MeshData _buildRealisticSimpleSeaMeshIsolate((int, double) args) =>
    buildSimpleSeaMeshData(
      RealisticIslandTerrain(seed: args.$1, seaLevel: args.$2),
    );

_RealisticHeroBundle _buildRealisticHeroBundleIsolate((int, double) args) {
  final (seed, seaLevel) = args;
  final terrain = RealisticIslandTerrain(seed: seed, seaLevel: seaLevel);
  final layout = buildRealisticWorldLayout(
    heightAt: terrain.height,
    shorelineRadius: terrain.shorelineRadius,
    rockiness: terrain.rockiness,
    dirtMask: terrain.dirtMask,
    seaLevel: seaLevel,
  );
  final seamAnchors = <RealisticPropPlacement>[
    ...layout.palms,
    ...layout.rocks,
    layout.dock,
  ];
  final scatter = scatterRealisticFoliage(
    heightAt: terrain.height,
    dirtMask: terrain.dirtMask,
    duneMask: terrain.duneMask,
    obstacles: layout.obstacles,
    seamAnchors: seamAnchors,
    seaLevel: seaLevel,
  );

  List<(vm.Matrix4, vm.Vector4)> orderInstances(
    List<(vm.Matrix4, vm.Vector4)> raw,
    int orderSeed,
  ) {
    final order = distributedOrder(
      <(double, double)>[
        for (final (transform, _) in raw)
          (transform.getTranslation().x, transform.getTranslation().z),
      ],
      seed: orderSeed,
    );
    return <(vm.Matrix4, vm.Vector4)>[for (final i in order) raw[i]];
  }

  return _RealisticHeroBundle(
    layout: layout,
    palmParts: buildRealisticCoconutPalmParts(seed: 1),
    boulders: <MeshData>[
      buildCoastalBoulderMeshData(variant: 0),
      buildCoastalBoulderMeshData(variant: 1),
      buildCoastalBoulderMeshData(variant: 2),
    ],
    dockParts: buildWoodenDockParts(),
    skiffParts: buildMooredSkiffParts(),
    buoyMesh: buildCoastalBuoyMeshData(),
    horizonMesh: buildHorizonArchipelagoMeshData(seed: 53),
    turfMesh: buildCoastalTurfTuftMeshData(),
    seaOatMesh: buildSeaOatTuftMeshData(),
    fernMesh: buildTropicalFernClusterMeshData(),
    orderedTurf: orderInstances(scatter.turf, 29),
    orderedSeaOats: orderInstances(scatter.seaOats, 31),
    orderedFerns: orderInstances(scatter.ferns, 37),
  );
}

vm.Quaternion _alignUpTo(vm.Vector3 targetUp) {
  final up = vm.Vector3(0.0, 1.0, 0.0);
  final dot = up.dot(targetUp).clamp(-1.0, 1.0);
  if (dot > 0.9999) {
    return vm.Quaternion.identity();
  }
  if (dot < -0.9999) {
    return vm.Quaternion.axisAngle(vm.Vector3(1.0, 0.0, 0.0), math.pi);
  }
  final axis = up.cross(targetUp)..normalize();
  return vm.Quaternion.axisAngle(axis, math.acos(dot));
}

double _smoothstep(double edge0, double edge1, double x) {
  final t = ((x - edge0) / (edge1 - edge0)).clamp(0.0, 1.0);
  return t * t * (3.0 - 2.0 * t);
}
