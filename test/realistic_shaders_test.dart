import 'dart:convert';
import 'dart:io';
import 'dart:isolate';

import 'package:flutter_scene/src/fmat/fmat_ast.dart';
import 'package:flutter_scene/src/fmat/fmat_emitter.dart';
import 'package:flutter_scene/src/fmat/fmat_parser.dart';
import 'package:flutter_scene/src/fmat/runtime_compile.dart';
import 'package:flutter_test/flutter_test.dart';

const _realisticShaderPaths = <String>[
  'assets/materials/island_ground_realistic.fmat',
  'assets/materials/island_sky_realistic.fmat',
  'assets/materials/ocean_realistic.fmat',
  'assets/materials/foliage_sway_realistic.fmat',
  'assets/materials/bark_sway_realistic.fmat',
  'assets/materials/horizon_island.fmat',
];

const _legacyShaderPaths = <String>[
  'assets/materials/island_ground.fmat',
  'assets/materials/island_sky.fmat',
  'assets/materials/ocean.fmat',
  'assets/materials/foliage_sway.fmat',
];

Uri? _findImpellerC() {
  final executableName = Platform.isWindows ? 'impellerc.exe' : 'impellerc';
  final hostDirs = <String>[
    if (Platform.isMacOS) ...<String>['darwin-arm64', 'darwin-x64'],
    if (Platform.isLinux) ...<String>['linux-x64', 'linux-arm64'],
    if (Platform.isWindows) ...<String>['windows-x64', 'windows-arm64'],
  ];

  final roots = <Directory>[];
  final flutterRootEnv = Platform.environment['FLUTTER_ROOT'];
  if (flutterRootEnv != null && flutterRootEnv.isNotEmpty) {
    roots.add(Directory(flutterRootEnv));
  }
  var dir = File(Platform.resolvedExecutable).parent.absolute;
  for (var i = 0; i < 8; i++) {
    roots.add(dir);
    final parent = dir.parent;
    if (parent.path == dir.path) break;
    dir = parent;
  }

  for (final root in roots) {
    final sibling = File('${root.path}${Platform.pathSeparator}$executableName');
    if (sibling.existsSync()) return sibling.uri;
    for (final host in hostDirs) {
      for (final prefix in const <String>[
        'bin/cache/artifacts/engine',
        'cache/artifacts/engine',
        'artifacts/engine',
        'engine',
      ]) {
        final candidate = File(
          '${root.path}/$prefix/$host/$executableName',
        );
        if (candidate.existsSync()) return candidate.uri;
      }
    }
  }
  return null;
}

Future<Uri?> _findFlutterSceneShaderIncludeDir() async {
  try {
    final uri = await Isolate.resolvePackageUri(
      Uri.parse('package:flutter_scene/scene.dart'),
    );
    if (uri != null) {
      final dir = Directory.fromUri(uri.resolve('../shaders/'));
      if (dir.existsSync()) return dir.uri;
    }
  } on UnsupportedError {
    // Fall back to reading .dart_tool/package_config.json below.
  }

  final config = File('.dart_tool/package_config.json');
  if (!config.existsSync()) return null;
  final json = jsonDecode(config.readAsStringSync()) as Map<String, Object?>;
  final packages = (json['packages'] as List<Object?>).cast<Map<String, Object?>>();
  for (final pkg in packages) {
    if (pkg['name'] != 'flutter_scene') continue;
    final root = pkg['rootUri'] as String;
    final resolved = config.uri.resolve(root.endsWith('/') ? root : '$root/');
    final dir = Directory.fromUri(resolved.resolve('shaders/'));
    if (dir.existsSync()) return dir.uri;
  }
  return null;
}

void main() {
  group('Realistic .fmat shaders — parse, emit & cross-platform safety', () {
    test('all 6 realistic .fmat files exist, parse, and emit clean GLSL', () {
      for (final path in _realisticShaderPaths) {
        final file = File(path);
        expect(file.existsSync(), isTrue, reason: 'Missing shader: $path');
        final source = file.readAsStringSync();
        expect(
          source,
          contains('precision highp float;'),
          reason: '$path must declare precision highp float; for Metal/Vulkan parity',
        );

        final parsed = parseFmat(source, fileName: path);
        final fragGlsl = emitFragmentGlsl(parsed);
        expect(fragGlsl, isNotEmpty, reason: 'Empty emitted GLSL for $path');
        expect(fragGlsl, contains('precision highp float;'));

        if (parsed.domain == FmatDomain.sky) {
          expect(fragGlsl, contains('vec3 Sky('));
        } else {
          expect(fragGlsl, contains('void Surface('));
        }

        if (parsed.hasVertexStage) {
          final vertVariants = emitVertexGlsl(parsed);
          expect(vertVariants.keys, containsAll(<String>[
            vertexVariantEntryName(parsed, 'unskinned'),
            vertexVariantEntryName(parsed, 'skinned'),
            vertexVariantEntryName(parsed, 'depth'),
          ]));
          for (final glsl in vertVariants.values) {
            expect(glsl, contains('void Vertex('));
          }
        }

        if (materialHasDepthSurface(parsed)) {
          for (final kind in DepthSurfaceKind.values) {
            final depthGlsl = emitFragmentGlsl(parsed, depthSurface: kind);
            expect(depthGlsl, contains('void Surface('));
            expect(depthGlsl, contains('discard;'));
          }
        }

        final sidecar = buildSidecar(parsed);
        expect(sidecar['name'], equals(parsed.name));
      }
    });

    test('no realistic shader contains reversed numeric smoothstep(hi, lo, x)', () {
      final literalSmoothstep = RegExp(
        r'smoothstep\(\s*(-?\d+(?:\.\d+)?)\s*,\s*(-?\d+(?:\.\d+)?)\s*,',
      );
      for (final path in _realisticShaderPaths) {
        final source = File(path).readAsStringSync();
        for (final match in literalSmoothstep.allMatches(source)) {
          final edge0 = double.parse(match.group(1)!);
          final edge1 = double.parse(match.group(2)!);
          expect(
            edge0,
            lessThan(edge1),
            reason:
                '$path has reversed smoothstep($edge0, $edge1, ...) which is undefined in GLSL ES',
          );
        }
      }
    });

    test('island_ground_realistic.fmat obeys <= 7 sampler Metal limit & contracts', () {
      const path = 'assets/materials/island_ground_realistic.fmat';
      final source = File(path).readAsStringSync();
      final parsed = parseFmat(source, fileName: path);

      expect(parsed.name, equals('IslandGroundRealistic'));
      expect(parsed.domain, equals(FmatDomain.surface));
      expect(parsed.shadingModel, equals(FmatShadingModel.lit));
      expect(parsed.engineInputs, contains('planar_reflection'));

      // Review Focus #1: <= 7 custom samplers so total Metal bindings stay <= 16.
      final samplers = parsed.samplerParameters.map((p) => p.name).toList();
      expect(samplers.length, lessThanOrEqualTo(7));
      expect(
        samplers,
        equals(<String>[
          'sand_albedo',
          'sand_normal',
          'rock_albedo',
          'rock_normal',
          'grass_albedo',
          'shore_map',
          'masks_cloud',
        ]),
      );

      final uniforms = parsed.uniformParameters.map((p) => p.name).toSet();
      expect(
        uniforms,
        containsAll(<String>[
          'time',
          'water',
          'caustic_light',
          'shore_bounds',
          'cloud_params',
          'sun_dir',
        ]),
      );

      // Verify triplanar rock, height-blending, wet shoreline planar reflection,
      // RainRings puddles, caustics, and cloud shadows are implemented.
      expect(source, contains('HeightBlend'));
      expect(source, contains('planar_reflection_info.view_projection'));
      expect(source, contains('planar_reflection_info.params.x'));
      expect(source, contains('RainRings'));
      expect(source, contains('masks_cloud'));
      expect(source, contains('cloud_params'));

      // Verify zero-visual-loss GPU fetch optimizations:
      // gated beach foam lace, single-fetch grass/sand albedo+normal,
      // and single dominant-axis cliff normal fetch.
      expect(source, contains('if (beach_foam_band > 0.001 || shore_persist.g > 0.001)'));
      expect(
        RegExp(r'textureGrad\(\s*grass_albedo\b').allMatches(source).length,
        equals(1),
      );
      expect(
        RegExp(r'textureGrad\(\s*sand_albedo\b').allMatches(source).length,
        equals(1),
      );
      expect(
        RegExp(r'textureGrad\(\s*sand_normal\b').allMatches(source).length,
        equals(1),
      );
      expect(source, contains('abs(geometric.x) >= abs(geometric.z)'));
    });

    test('island_sky_realistic.fmat uses texture cloud_map without ValueNoise2 clouds', () {
      const path = 'assets/materials/island_sky_realistic.fmat';
      final source = File(path).readAsStringSync();
      final parsed = parseFmat(source, fileName: path);

      expect(parsed.name, equals('IslandSkyRealistic'));
      expect(parsed.domain, equals(FmatDomain.sky));

      final uniforms = parsed.uniformParameters.map((p) => p.name).toSet();
      expect(
        uniforms,
        containsAll(<String>[
          'sun_direction',
          'moon_direction',
          'rayleigh',
          'mie',
          'sky_params',
          'ground_color',
          'extras',
          'grade',
          'flash',
          'cloud_params',
        ]),
      );

      final samplers = parsed.samplerParameters.map((p) => p.name).toList();
      expect(samplers, equals(<String>['cloud_map']));
      expect(source, isNot(contains('ValueNoise2')));
      expect(source, contains('texture(cloud_map'));
      expect(source, contains('HenyeyGreensteinPhase'));
    });

    test('ocean_realistic.fmat declares scene/reflection inputs, cloud shadows & 480 m fade', () {
      const path = 'assets/materials/ocean_realistic.fmat';
      final source = File(path).readAsStringSync();
      final parsed = parseFmat(source, fileName: path);

      expect(parsed.name, equals('IslandOceanRealistic'));
      expect(parsed.shadingModel, equals(FmatShadingModel.lit));
      expect(parsed.blending, equals(FmatBlending.alpha));
      expect(parsed.culling, equals(FmatCulling.back));
      expect(parsed.depthWrite, isFalse);
      expect(
        parsed.engineInputs,
        containsAll(<String>['scene_color', 'scene_depth', 'planar_reflection']),
      );
      expect(parsed.hasVertexStage, isTrue);

      final samplers = parsed.samplerParameters.map((p) => p.name).toList();
      expect(
        samplers,
        equals(<String>['ripple_normal', 'foam_texture', 'shore_map', 'cloud_map']),
      );
      // 11 engine samplers (8 lit + scene_color + scene_depth + planar_reflection) + 4 custom <= 16.
      expect(samplers.length + 11, lessThanOrEqualTo(16));

      final fadeParam = parsed.uniformParameters.firstWhere((p) => p.name == 'fade');
      expect(fadeParam.defaultValue, equals(<double>[80.0, 180.0, 400.0, 475.0]));

      final uniforms = parsed.uniformParameters.map((p) => p.name).toSet();
      expect(
        uniforms,
        containsAll(<String>[
          'time',
          'wave_shape',
          'wave_motion',
          'wave_shape_4',
          'wave_motion_4',
          'wave_shape_5',
          'wave_motion_5',
          'fade',
          'shallow_color',
          'deep_color',
          'absorption',
          'water_light',
          'sun_dir',
          'ripple',
          'foam',
          'shore_bounds',
          'cloud_params',
        ]),
      );
    });

    test('foliage_sway_realistic.fmat configures alpha_to_coverage cutout & normal mapping', () {
      const path = 'assets/materials/foliage_sway_realistic.fmat';
      final source = File(path).readAsStringSync();
      final parsed = parseFmat(source, fileName: path);

      expect(parsed.name, equals('FoliageSwayRealistic'));
      expect(parsed.shadingModel, equals(FmatShadingModel.lit));
      expect(parsed.blending, equals(FmatBlending.opaque));
      expect(parsed.culling, equals(FmatCulling.none));
      expect(parsed.alphaToCoverage, isTrue);
      expect(parsed.hasVertexStage, isTrue);
      expect(materialHasDepthSurface(parsed), isTrue);

      final uniforms = parsed.uniformParameters.map((p) => p.name).toSet();
      expect(
        uniforms,
        containsAll(<String>[
          'base_color',
          'wind',
          'sway',
          'surface',
          'sun_dir',
          'sun_color',
        ]),
      );
      final samplers = parsed.samplerParameters.map((p) => p.name).toList();
      expect(samplers, equals(<String>['albedo_map', 'normal_map']));

      expect(source, contains('discard;'));
      expect(source, contains('GetUV0()'));
      expect(source, isNot(contains('GetTexCoord0')));
      expect(source, contains('dFdx('));
      expect(source, contains('dFdy('));
    });

    test('bark_sway_realistic.fmat is 100% opaque Early-Z with back culling & no discard', () {
      const path = 'assets/materials/bark_sway_realistic.fmat';
      final source = File(path).readAsStringSync();
      final parsed = parseFmat(source, fileName: path);
      final emittedFrag = emitFragmentGlsl(parsed);

      expect(parsed.name, equals('BarkSwayRealistic'));
      expect(parsed.shadingModel, equals(FmatShadingModel.lit));
      expect(parsed.blending, equals(FmatBlending.opaque));
      expect(parsed.culling, equals(FmatCulling.back));
      expect(parsed.alphaToCoverage, isFalse);
      expect(parsed.hasVertexStage, isTrue);
      expect(materialHasDepthSurface(parsed), isFalse);

      // Exact same parameter packing as FoliageSwayRealistic for shared MaterialGroup.
      final uniforms = parsed.uniformParameters.map((p) => p.name).toList();
      expect(
        uniforms,
        equals(<String>[
          'base_color',
          'wind',
          'sway',
          'surface',
          'sun_dir',
          'sun_color',
        ]),
      );
      final samplers = parsed.samplerParameters.map((p) => p.name).toList();
      expect(samplers, equals(<String>['albedo_map', 'normal_map']));

      expect(source, contains('precision highp float;'));
      expect(emittedFrag, contains('precision highp float;'));
      expect(source, isNot(contains('discard;')));
      expect(emittedFrag, isNot(contains('discard;')));
      expect(source, contains('GetUV0()'));
      expect(source, isNot(contains('GetTexCoord0')));
      expect(source, contains('dFdx('));
      expect(source, contains('dFdy('));
      expect(source, contains('mode < 0.25'));
      expect(source, contains('vec4(color, 1.0)'));
    });

    test(
      'bark_sway_realistic and island_ground_realistic compile via FmatRuntimeCompiler/impellerc',
      timeout: const Timeout(Duration(minutes: 2)),
      () async {
      final impellerc = _findImpellerC();
      final shaderIncludeDir = await _findFlutterSceneShaderIncludeDir();
      if (impellerc == null || shaderIncludeDir == null) {
        markTestSkipped(
          'impellerc or flutter_scene shaders directory unavailable in test environment',
        );
        return;
      }

      final tempCache = Directory.systemTemp.createTempSync('realistic_fmat_test_');
      addTearDown(() {
        if (tempCache.existsSync()) {
          tempCache.deleteSync(recursive: true);
        }
      });

      final compiler = FmatRuntimeCompiler(
        impellerc: impellerc,
        includeDirectories: <Uri>[shaderIncludeDir],
        cacheDirectory: tempCache,
      );

      for (final (path, expectedName, expectDepthSurface) in const <(String, String, bool)>[
        ('assets/materials/bark_sway_realistic.fmat', 'BarkSwayRealistic', false),
        ('assets/materials/island_ground_realistic.fmat', 'IslandGroundRealistic', false),
      ]) {
        final source = File(path).readAsStringSync();
        final result = await compiler.compile(source, fileName: path);
        expect(result.entryName, equals(expectedName));
        expect(result.shaderBundle.lengthInBytes, greaterThan(0));
        final entrySidecar = result.sidecar[expectedName] as Map<String, Object?>?;
        expect(entrySidecar, isNotNull);
        expect(entrySidecar!.containsKey('depth_surface'), equals(expectDepthSurface));
      }
    });

    test('horizon_island.fmat declares atmospheric horizon scatter & night beacons', () {
      const path = 'assets/materials/horizon_island.fmat';
      final source = File(path).readAsStringSync();
      final parsed = parseFmat(source, fileName: path);

      expect(parsed.name, equals('HorizonIsland'));
      expect(parsed.shadingModel, equals(FmatShadingModel.lit));
      expect(parsed.blending, equals(FmatBlending.opaque));
      expect(parsed.culling, equals(FmatCulling.back));
      expect(parsed.samplerParameters, isEmpty);

      final uniforms = parsed.uniformParameters.map((p) => p.name).toSet();
      expect(
        uniforms,
        equals(<String>{'horizon_fog', 'sun_dir', 'sun_color'}),
      );
    });

    test('existing Super Ultra .fmat shaders remain intact and parse cleanly', () {
      final expectedNames = <String, String>{
        'assets/materials/island_ground.fmat': 'IslandGround',
        'assets/materials/island_sky.fmat': 'IslandSky',
        'assets/materials/ocean.fmat': 'IslandOcean',
        'assets/materials/foliage_sway.fmat': 'FoliageSway',
      };
      for (final path in _legacyShaderPaths) {
        final file = File(path);
        expect(file.existsSync(), isTrue);
        final parsed = parseFmat(file.readAsStringSync(), fileName: path);
        expect(parsed.name, equals(expectedNames[path]));
        expect(emitFragmentGlsl(parsed), isNotEmpty);
      }
      // Verify legacy island_ground still uses Texture2DArray biome_albedo (untouched).
      final legacyGround = parseFmat(
        File('assets/materials/island_ground.fmat').readAsStringSync(),
      );
      expect(
        legacyGround.samplerParameters.any((p) => p.name == 'biome_albedo'),
        isTrue,
      );
    });
  });
}
