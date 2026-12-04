import 'dart:io';
import 'dart:math' as math;

import 'package:flutter_scene/kit.dart' show WaterSurfaceComponent;
import 'package:flutter_test/flutter_test.dart';
import 'package:gen_ui/three_d/island/super_ultra/island_terrain.dart';
import 'package:gen_ui/three_d/island/super_ultra/marine_life.dart';
import 'package:gen_ui/three_d/island/super_ultra/ocean_waves.dart';
import 'package:gen_ui/three_d/island/super_ultra/procedural_textures.dart';
import 'package:gen_ui/three_d/island/super_ultra/shore_persistence_pass.dart';
import 'package:gen_ui/three_d/island/tap_to_move.dart';
import 'package:vector_math/vector_math.dart' as vm;

void main() {
  group('flutter_scene 0.24.6 Texture2DArray biome layers', () {
    test('generates 4 distinct, non-flat RGBA8 biome layers', () {
      final layers = generateBiomeAlbedoLayers(size: 64, seed: 31);
      expect(layers, hasLength(4));

      final means = <List<double>>[];
      for (final layer in layers) {
        expect(layer.width, 64);
        expect(layer.height, 64);
        expect(layer.pixels.length, 64 * 64 * 4);

        double sumR = 0, sumG = 0, sumB = 0, sumA = 0;
        var minLum = 255.0;
        var maxLum = 0.0;
        for (var i = 0; i < layer.pixels.length; i += 4) {
          final r = layer.pixels[i].toDouble();
          final g = layer.pixels[i + 1].toDouble();
          final b = layer.pixels[i + 2].toDouble();
          final a = layer.pixels[i + 3].toDouble();
          sumR += r;
          sumG += g;
          sumB += b;
          sumA += a;
          final lum = 0.299 * r + 0.587 * g + 0.114 * b;
          if (lum < minLum) minLum = lum;
          if (lum > maxLum) maxLum = lum;
        }
        final n = 64 * 64;
        means.add([sumR / n, sumG / n, sumB / n, sumA / n]);
        // Each layer must carry real micro-detail variance (not flat solid).
        expect(maxLum - minLum, greaterThan(12.0));
        // Roughness alpha stays within realistic PBR range (0.40..1.00).
        expect(sumA / n / 255.0, inInclusiveRange(0.40, 0.99));
      }

      // Grass layer (0) is green-dominant.
      expect(means[kBiomeLayerGrass][1], greaterThan(means[kBiomeLayerGrass][0]));
      expect(means[kBiomeLayerGrass][1], greaterThan(means[kBiomeLayerGrass][2]));

      // Coral sand layer (1) is warm golden (R > G > B) and brighter than rock.
      expect(means[kBiomeLayerSand][0], greaterThan(means[kBiomeLayerSand][1]));
      expect(means[kBiomeLayerSand][1], greaterThan(means[kBiomeLayerSand][2]));
      expect(means[kBiomeLayerSand][0], greaterThan(means[kBiomeLayerRock][0] * 1.6));
    });

    test('generateSuperUltraTextures includes biomeAlbedos in isolate set', () {
      final set = generateSuperUltraTextures(7);
      expect(set.biomeAlbedos, hasLength(4));
      expect(set.biomeAlbedos.first.width, 128);
      expect(set.biomeAlbedos.first.pixels.length, 128 * 128 * 4);
    });
  });

  group('flutter_scene 0.24.6 RenderStage.beforeScene shore persistence', () {
    test('deposits and exponentially retains wet sand & beach foam along coast', () {
      const seaY = -1.35;
      final terrain = IslandTerrain(seed: 5, seaLevel: seaY);
      final field = ShorePersistenceField(
        terrain: terrain,
        seaY: seaY,
        resolution: 96,
      );

      expect(field.activeCoastalCells, greaterThan(400));

      // Step through one full swash cycle (~4.2 s) so waves wash up the beach.
      for (var i = 0; i < 84; i++) {
        field.step(
          0.05,
          oceanTime: i * 0.05,
          weather: 0.0,
          playerPosition: vm.Vector3.zero(),
        );
      }

      // Inspect coastline ring around shorelineRadius(0) to confirm wet & foam
      // persistence channels were populated and written into RGBA8 pixels.
      final shoreR = terrain.shorelineRadius(0.0);
      var peakWet = 0.0;
      var peakFoam = 0.0;
      for (var dr = -1.5; dr <= 1.0; dr += 0.25) {
        final s = field.sampleAt(shoreR + dr, 0.0);
        peakWet = math.max(peakWet, s.wet);
        peakFoam = math.max(peakFoam, s.foam);
      }
      expect(peakWet, greaterThan(0.45));
      expect(peakFoam, greaterThan(0.20));

      // Verify pixel buffer carries non-zero R/G and full alpha.
      var nonZeroR = 0;
      var nonZeroG = 0;
      for (var i = 0; i < field.pixels.length; i += 4) {
        if (field.pixels[i] > 20) nonZeroR++;
        if (field.pixels[i + 1] > 15) nonZeroG++;
        expect(field.pixels[i + 3], 255);
      }
      expect(nonZeroR, greaterThan(100));
      expect(nonZeroG, greaterThan(40));
    });

    test('player wading stamps persistent wake & splash that fades smoothly', () {
      const seaY = -1.35;
      final terrain = IslandTerrain(seed: 5, seaLevel: seaY);
      final field = ShorePersistenceField(
        terrain: terrain,
        seaY: seaY,
        resolution: 96,
      );

      final shoreX = terrain.shorelineRadius(0.0) - 0.3;
      final shorePos = vm.Vector3(shoreX, seaY + 0.1, 0.0);

      field.step(
        0.05,
        oceanTime: 1.0,
        weather: 0.0,
        playerPosition: shorePos,
      );
      final stamped = field.sampleAt(shoreX, 0.0);
      expect(stamped.wake, greaterThan(0.75));
      expect(stamped.foam, greaterThan(0.40));

      // Move player away and advance 1.5 s — wake should still linger but decay.
      for (var i = 0; i < 30; i++) {
        field.step(
          0.05,
          oceanTime: 1.05 + i * 0.05,
          weather: 0.0,
          playerPosition: vm.Vector3.zero(),
        );
      }
      final decayed = field.sampleAt(shoreX, 0.0);
      expect(decayed.wake, lessThan(stamped.wake));
      expect(decayed.wake, greaterThan(0.20));
    });
  });

  group('flutter_scene 0.24.6 manifest & shader asset contracts', () {
    test('pubspec strips unused lighting_features while keeping AO and point shadows', () {
      final pubspec = File('pubspec.yaml').readAsStringSync();
      expect(pubspec, contains('lighting_features:'));
      expect(pubspec, contains('flutter_scene_lighting_features:'));
      expect(pubspec, contains('irradiance_field: false'));
      expect(pubspec, contains('rect_area_lights: false'));
      expect(pubspec, contains('environment_blending: true'));
      expect(pubspec, contains('parallax_reflection: false'));
      expect(pubspec, contains('ambient_occlusion: true'));
      expect(pubspec, contains('point_shadows: true'));
    });

    test('island_ground.fmat & ocean.fmat declare sampler2DArray and shore_map', () {
      final ground = File('assets/materials/island_ground.fmat').readAsStringSync();
      final ocean = File('assets/materials/ocean.fmat').readAsStringSync();
      expect(ground, contains('type: sampler2DArray, name: biome_albedo'));
      expect(ground, contains('type: sampler2d, name: shore_map'));
      expect(ocean, contains('type: sampler2d, name: shore_map'));
    });
  });

  group('Beach & shallow-ocean wading', () {
    test('clampToWalkableShore allows wading into shallow water but blocks deep sea', () {
      const seaY = -1.35;
      final terrain = IslandTerrain(seed: 5, seaLevel: seaY);
      final shoreR = terrain.shorelineRadius(0.0);

      // Tapping far out in deep sea pulls cleanly to the shallow wading edge.
      final clamped = clampToWalkableShore(
        vm.Vector3(shoreR + 12.0, seaY, 0.0),
        heightAt: terrain.height,
        seaLevel: seaY,
        maxWadingDepth: 0.56,
      );
      final clampedR = math.sqrt(clamped.x * clamped.x + clamped.z * clamped.z);
      expect(clampedR, greaterThan(shoreR + 0.5));
      expect(clamped.y, greaterThanOrEqualTo(seaY - 0.58));
      expect(clamped.y, lessThan(seaY));
    });

    test('WalkerMotion smoothly descends beach slope into shallow water with drag', () {
      const seaY = -1.35;
      final terrain = IslandTerrain(seed: 5, seaLevel: seaY);
      final shoreR = terrain.shorelineRadius(0.0);
      final walker = WalkerMotion(
        position: vm.Vector3(9.0, 0.0, 0.0),
        speed: 2.0,
        groundHeightAt: terrain.height,
        seaLevel: seaY,
      );

      final wadeTarget = clampToWalkableShore(
        vm.Vector3(shoreR + 4.0, seaY, 0.0),
        heightAt: terrain.height,
        seaLevel: seaY,
      );
      walker.moveTo(wadeTarget);

      for (var i = 0; i < 120; i++) {
        walker.advance(0.05);
      }

      expect(walker.isWading, isTrue);
      expect(walker.waterDepth, greaterThan(0.15));
      expect(walker.waterDepth, lessThanOrEqualTo(0.60));
      expect(walker.position.y, closeTo(terrain.height(walker.position.x, walker.position.z), 0.02));
    });

    test('intersectHeightfield hits sloped beach below flat y=0 plane', () {
      const seaY = -1.35;
      final terrain = IslandTerrain(seed: 5, seaLevel: seaY);
      final shoreR = terrain.shorelineRadius(0.0);
      final ray = vm.Ray.originDirection(
        vm.Vector3(shoreR, 8.0, 0.0),
        vm.Vector3(0.0, -1.0, 0.0),
      );
      final hit = intersectHeightfield(ray, heightAt: terrain.height);
      expect(hit, isNotNull);
      expect(hit!.x, closeTo(shoreR, 0.05));
      expect(hit.y, closeTo(seaY, 0.08));
    });
  });

  group('Shallow seabed starfish & swimming shore fish', () {
    test('places seabed starfish and animates 4 schools of shore fish with scatter', () {
      const seaY = -1.35;
      final terrain = IslandTerrain(seed: 5, seaLevel: seaY);
      final sim = MarineLifeSimulation(
        terrain: terrain,
        seaY: seaY,
        starfishCount: 28,
        fishCount: 42,
      );

      expect(sim.starfish.length, greaterThanOrEqualTo(20));
      for (final s in sim.starfish) {
        final bedY = terrain.height(s.position.x, s.position.z);
        expect(s.position.y, closeTo(bedY + 0.025, 0.02));
        expect(s.position.y, inInclusiveRange(seaY - 1.75, seaY + 0.30));
      }

      expect(sim.fish, hasLength(42));
      final firstFish = sim.fish.first;
      final initialPos = firstFish.position.clone();
      for (var i = 0; i < 20; i++) {
        sim.step(0.05, playerPosition: vm.Vector3.zero());
      }
      expect((firstFish.position - initialPos).length, greaterThan(0.15));
      // Every fish swims strictly between the seabed and below the sea surface.
      for (final f in sim.fish) {
        final bedY = terrain.height(f.position.x, f.position.z);
        expect(f.position.y, greaterThanOrEqualTo(bedY + 0.10));
        expect(f.position.y, lessThan(seaY));
      }

      // Wading player right beside a fish triggers gentle scatter reaction.
      final targetFish = sim.fish[5];
      final beforeScatter = targetFish.scatterOffset;
      final wadingPos = vm.Vector3(
        targetFish.position.x,
        seaY - 0.25,
        targetFish.position.z,
      );
      for (var i = 0; i < 8; i++) {
        sim.step(0.05, playerPosition: wadingPos);
      }
      expect(targetFish.scatterOffset, greaterThan(beforeScatter + 0.1));

      // Seagrass, coral reef heads, beach wrack, and expanding wading ripples are live.
      expect(sim.coralHeads.length, greaterThanOrEqualTo(12));
      expect(sim.seagrass.length, greaterThanOrEqualTo(36));
      expect(sim.beachWrack.length, greaterThanOrEqualTo(24));
      final wrackKinds = sim.beachWrack.map((w) => w.kind).toSet();
      expect(wrackKinds, containsAll(BeachWrackKind.values));
      final activeRipples = sim.wadingRipples.where((r) => r.active).toList();
      expect(activeRipples, isNotEmpty);
      expect(activeRipples.first.currentRadius, greaterThan(0.16));
      expect(activeRipples.first.alpha, greaterThan(0.0));

      // Moving while wading kicks up ballistic water splash droplets.
      for (var i = 0; i < 6; i++) {
        sim.step(
          0.05,
          playerPosition: vm.Vector3(
            wadingPos.x + i * 0.12,
            seaY - 0.25,
            wadingPos.z,
          ),
        );
      }
      final activeSplashes = sim.wadingSplashes.where((s) => s.active).toList();
      expect(activeSplashes, isNotEmpty);
      expect(activeSplashes.first.position.y, greaterThan(seaY));

      // Daytime tropical butterflies flutter during clear day and sleep at night/rain.
      expect(sim.butterflies, hasLength(14));
      expect(sim.butterflyActivity, closeTo(1.0, 1e-6));
      final b0Start = sim.butterflies.first.position.clone();
      for (var i = 0; i < 10; i++) {
        sim.step(0.05, playerPosition: vm.Vector3.zero());
      }
      expect((sim.butterflies.first.position - b0Start).length, greaterThan(0.1));
      sim.setEnvironment(night: 0.8, weather: 0.0);
      expect(sim.butterflyActivity, equals(0.0));
      sim.setEnvironment(night: 0.0, weather: 0.6);
      expect(sim.butterflyActivity, equals(0.0));
    });
  });

  group('6-wave Gerstner ocean & hyper-realism shader contracts', () {
    test('packed 6-wave GPU Gerstner displacement matches CPU WaterSurfaceComponent', () {
      final waves = superUltraWaves();
      expect(waves, hasLength(kOceanWaveCount));
      expect(kOceanWaveCount, equals(6));

      final packed = packOceanWaves(waves);
      final surface = WaterSurfaceComponent(waves: waves);
      for (final p in <vm.Vector2>[
        vm.Vector2(4.2, -9.5),
        vm.Vector2(-15.0, 12.3),
        vm.Vector2(22.1, 18.7),
      ]) {
        for (final t in <double>[0.0, 1.37, 5.82]) {
          final gpu = oceanDisplacementFromPacked(packed, p, t);
          final cpu = surface.evaluateAt(p, t).displacement;
          expect(gpu.x, closeTo(cpu.x, 1e-4));
          expect(gpu.y, closeTo(cpu.y, 1e-4));
          expect(gpu.z, closeTo(cpu.z, 1e-4));
        }
      }
    });

    test('hyper-realism shaders declare clouds, 6 waves, rock/bark PBR, and sea spray', () {
      final sky = File('assets/materials/island_sky.fmat').readAsStringSync();
      final ocean = File('assets/materials/ocean.fmat').readAsStringSync();
      final simpleSea = File('assets/materials/ocean_simple.fmat').readAsStringSync();
      final foliage = File('assets/materials/foliage_sway.fmat').readAsStringSync();
      expect(sky, contains('CumulusClouds'));
      expect(ocean, contains('wave_shape_5'));
      expect(ocean, contains('sun_glitter'));
      expect(ocean, contains('sea_spray'));
      expect(simpleSea, contains('wave_shape_5'));
      expect(foliage, contains('is_rock'));
      expect(foliage, contains('palm_ring'));
    });
  });
}
