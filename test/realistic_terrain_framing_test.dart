import 'dart:math' as math;

import 'package:flutter_scene/kit.dart' show DayNightCycleComponent;
import 'package:flutter_test/flutter_test.dart';
import 'package:gen_ui/three_d/island/ball_physics.dart';
import 'package:gen_ui/three_d/island/realistic/realistic_framing.dart';
import 'package:gen_ui/three_d/island/realistic/realistic_terrain.dart';
import 'package:gen_ui/three_d/island/super_ultra/island_terrain.dart';
import 'package:gen_ui/three_d/island/super_ultra/marine_life.dart';
import 'package:gen_ui/three_d/island/super_ultra/rain_collision.dart';
import 'package:gen_ui/three_d/island/super_ultra/shore_persistence_pass.dart';
import 'package:gen_ui/three_d/island/super_ultra/sky_path.dart';
import 'package:gen_ui/three_d/island/tap_to_move.dart';
import 'package:vector_math/vector_math.dart' as vm;

void main() {
  group('RealisticIslandTerrain sculpting & compatibility', () {
    const seaLevel = -1.35;
    final terrain = RealisticIslandTerrain(seed: 5, seaLevel: seaLevel);

    test('inner clearing (r <= 3.6 m) stays gently graded near y = 0', () {
      for (var r = 0.0; r <= kRealisticClearingRadius; r += 0.45) {
        for (var i = 0; i < 24; i++) {
          final theta = (i / 24.0) * 2.0 * math.pi;
          final x = r * math.cos(theta);
          final z = r * math.sin(theta);
          final h = terrain.height(x, z);
          expect(h.isFinite, isTrue);
          expect(
            h.abs(),
            lessThanOrEqualTo(0.04),
            reason: 'Clearing height at ($x, $z) r=$r was $h',
          );
        }
      }
      // Campfire point itself sits almost flat at y = 0.
      expect(
        terrain.height(IslandTerrain.campfire.x, IslandTerrain.campfire.y).abs(),
        lessThanOrEqualTo(0.02),
      );
    });

    test('crescent sandy cove around kRealisticCoveAngle is sandy & gentle', () {
      for (var dTheta = -0.35; dTheta <= 0.35; dTheta += 0.07) {
        final theta = kRealisticCoveAngle + dTheta;
        expect(
          terrain.rockiness(theta),
          lessThan(0.15),
          reason: 'Cove at theta=$theta should be sandy',
        );
        final shore = terrain.shorelineRadius(theta);
        expect(shore, inInclusiveRange(10.5, 14.8));
        // Waterline matches seaLevel smoothly.
        final x = shore * math.cos(theta);
        final z = shore * math.sin(theta);
        expect(terrain.height(x, z), closeTo(seaLevel, 0.03));
        // Cove sand has negligible exposed rock.
        for (var r = 10.0; r <= 14.0; r += 1.0) {
          expect(
            terrain.rockMask(r * math.cos(theta), r * math.sin(theta)),
            lessThan(0.15),
          );
        }
      }
    });

    test('headland around kRealisticBluffAngle rises to a rocky bluff', () {
      var maxHeight = double.negativeInfinity;
      var maxRockAtPeak = 0.0;
      for (var dTheta = -0.3; dTheta <= 0.3; dTheta += 0.05) {
        final theta = kRealisticBluffAngle + dTheta;
        for (var r = 6.0; r <= 12.5; r += 0.25) {
          final x = r * math.cos(theta);
          final z = r * math.sin(theta);
          final h = terrain.height(x, z);
          if (h > maxHeight) {
            maxHeight = h;
            maxRockAtPeak = terrain.rockMask(x, z);
          }
        }
      }
      expect(maxHeight, inInclusiveRange(0.85, 1.55));
      expect(maxRockAtPeak, greaterThan(0.6));
      expect(terrain.rockiness(kRealisticBluffAngle), greaterThan(0.75));
    });

    test('coastal dune ridge (r = 6.5..10.5 m) has positive relief and duneMask', () {
      // Sample angles clearly away from cove (+0.52), bluff (-2.35), and trail (-0.92).
      final duneAngles = <double>[1.65, 2.25, -0.15];
      var peakDuneHeight = 0.0;
      var peakDuneMask = 0.0;
      for (final theta in duneAngles) {
        var angleMaxH = double.negativeInfinity;
        var angleMaxMask = 0.0;
        for (var r = 6.5; r <= 10.5; r += 0.25) {
          final x = r * math.cos(theta);
          final z = r * math.sin(theta);
          final h = terrain.height(x, z);
          final mask = terrain.duneMask(x, z);
          if (h > angleMaxH) angleMaxH = h;
          if (mask > angleMaxMask) angleMaxMask = mask;
          expect(mask, inInclusiveRange(0.0, 1.0));
        }
        expect(angleMaxH, inInclusiveRange(0.15, 0.58));
        expect(angleMaxMask, greaterThan(0.4));
        peakDuneHeight = math.max(peakDuneHeight, angleMaxH);
        peakDuneMask = math.max(peakDuneMask, angleMaxMask);
      }
      expect(peakDuneHeight, inInclusiveRange(0.20, 0.56));
      expect(peakDuneMask, greaterThan(0.55));
      // Inner clearing must have zero duneMask.
      expect(terrain.duneMask(0.0, 0.0), equals(0.0));
      expect(terrain.duneMask(2.0, 1.5), equals(0.0));
    });

    test('buildRealisticTerrainMeshData encodes rock/dirt in R/G with valid normals', () {
      final mesh = buildRealisticTerrainMeshData(5);
      expect(mesh.vertexCount, greaterThan(10000));
      expect(mesh.colors, isNotNull);
      expect(mesh.normals, isNotNull);

      var sawElevatedBluffVertex = false;
      var sawRockColor = false;
      var sawDirtColor = false;
      for (var i = 0; i < mesh.vertexCount; i++) {
        final y = mesh.positions[i * 3 + 1];
        final r = mesh.colors![i * 4];
        final g = mesh.colors![i * 4 + 1];
        final a = mesh.colors![i * 4 + 3];
        expect(y.isFinite, isTrue);
        expect(r, inInclusiveRange(0.0, 1.0));
        expect(g, inInclusiveRange(0.0, 1.0));
        expect(a, closeTo(1.0, 1e-5));
        if (y > 0.8) sawElevatedBluffVertex = true;
        if (r > 0.6) sawRockColor = true;
        if (g > 0.6) sawDirtColor = true;
      }
      expect(sawElevatedBluffVertex, isTrue);
      expect(sawRockColor, isTrue);
      expect(sawDirtColor, isTrue);
    });

    test('buildRealisticOceanMeshDataIsolate extends past horizon islands (>= 475 m)', () {
      final ocean = buildRealisticOceanMeshDataIsolate(128);
      expect(ocean.vertexCount, greaterThan(5000));
      var maxRadius = 0.0;
      for (var i = 0; i < ocean.vertexCount; i++) {
        final x = ocean.positions[i * 3];
        final y = ocean.positions[i * 3 + 1];
        final z = ocean.positions[i * 3 + 2];
        expect(y, closeTo(0.0, 1e-6));
        final r = math.sqrt(x * x + z * z);
        if (r > maxRadius) maxRadius = r;
        // Authored +Y up normals for ocean shader.
        expect(ocean.normals![i * 3], closeTo(0.0, 1e-6));
        expect(ocean.normals![i * 3 + 1], closeTo(1.0, 1e-6));
        expect(ocean.normals![i * 3 + 2], closeTo(0.0, 1e-6));
      }
      expect(maxRadius, greaterThanOrEqualTo(475.0));
      expect(maxRadius, closeTo(kRealisticOceanOuterRadius, 1e-3));
    });

    test('seamless compatibility with ShorePersistenceField and MarineLifeSimulation', () {
      final shore = ShorePersistenceField(
        terrain: terrain,
        seaY: seaLevel,
        resolution: 64,
      );
      expect(shore.activeCoastalCells, greaterThan(150));

      final marine = MarineLifeSimulation(
        terrain: terrain,
        seaY: seaLevel,
        starfishCount: 20,
        fishCount: 24,
      );
      expect(marine.starfish.length, greaterThanOrEqualTo(12));
      expect(marine.fish, hasLength(24));
    });
  });

  group('Review Focus #2: Rain collision on elevated dunes & bluffs', () {
    test('RainCollider catches drops on elevated rocky bluff (y > 0.5 m)', () {
      const seaLevel = -1.35;
      final terrain = RealisticIslandTerrain(seed: 5, seaLevel: seaLevel);
      final grid = buildRealisticRainHeightGrid(seaLevel);
      expect(grid.maxHeight, greaterThan(0.8));

      // Locate peak bluff point.
      var bestX = 0.0;
      var bestZ = 0.0;
      var bestH = double.negativeInfinity;
      for (var r = 6.5; r <= 11.5; r += 0.25) {
        final x = r * math.cos(kRealisticBluffAngle);
        final z = r * math.sin(kRealisticBluffAngle);
        final h = terrain.height(x, z);
        if (h > bestH) {
          bestH = h;
          bestX = x;
          bestZ = z;
        }
      }
      expect(bestH, greaterThan(0.85));

      final collider = RainCollider(
        grid: grid,
        seaLevel: seaLevel,
        props: const <RainProp>[],
      );
      final dynamics = RainDynamics();

      // Drop well above bluff still falls freely.
      expect(collider.test(bestX, bestH + 0.5, bestZ, dynamics), isNull);

      // Drop just below bluff surface (still well above y = 0.05!) hits ground!
      final dropY = bestH - 0.05;
      expect(dropY, greaterThan(0.5));
      final hit = collider.test(bestX, dropY, bestZ, dynamics);
      expect(hit, isNotNull);
      expect(hit!.surface, equals(RainSurface.ground));
      expect(hit.y, closeTo(bestH, 0.08));
    });

    test('RainCollider offsets prop shapes by terrain baseY on bluff and cove flank', () {
      const seaLevel = -1.35;
      final grid = buildRealisticRainHeightGrid(seaLevel);

      // Locate an elevated volcanic bluff point (baseY > 0.8 m).
      var bluffX = 0.0;
      var bluffZ = 0.0;
      var bluffBaseY = double.negativeInfinity;
      for (var r = 6.5; r <= 11.5; r += 0.25) {
        final x = r * math.cos(kRealisticBluffAngle);
        final z = r * math.sin(kRealisticBluffAngle);
        final h = grid.heightAt(x, z);
        if (h > bluffBaseY) {
          bluffBaseY = h;
          bluffX = x;
          bluffZ = z;
        }
      }
      expect(bluffBaseY, greaterThan(0.8));

      // Locate a sloped cove-flank beach point (seaLevel < baseY < -0.4 m).
      var coveX = 0.0;
      var coveZ = 0.0;
      var coveBaseY = double.infinity;
      for (var r = 8.5; r <= 14.0; r += 0.25) {
        final x = r * math.cos(kRealisticCoveAngle);
        final z = r * math.sin(kRealisticCoveAngle);
        final h = grid.heightAt(x, z);
        if (h < -0.4 && h > seaLevel + 0.2) {
          coveBaseY = h;
          coveX = x;
          coveZ = z;
          break;
        }
      }
      expect(coveBaseY, lessThan(-0.4));
      expect(coveBaseY, greaterThan(seaLevel));

      final collider = RainCollider(
        grid: grid,
        seaLevel: seaLevel,
        props: <RainProp>[
          RainProp('rockLarge', bluffX, bluffZ, 1.0),
          RainProp('rockLarge', coveX, coveZ, 1.0),
        ],
      );
      final dynamics = RainDynamics();

      // Elevated bluff boulder hits as RainSurface.prop above the bluff terrain.
      expect(collider.propTop, closeTo(bluffBaseY + 0.26, 1e-4));
      expect(collider.test(bluffX, bluffBaseY + 0.50, bluffZ, dynamics), isNull);
      final bluffHit = collider.test(bluffX, bluffBaseY + 0.15, bluffZ, dynamics);
      expect(bluffHit, isNotNull);
      expect(bluffHit!.surface, equals(RainSurface.prop));
      expect(bluffHit.y, closeTo(bluffBaseY + 0.26, 1e-4));

      // Cove-flank boulder (baseY < -0.4 m) must NOT trigger a floating mid-air
      // splash at y = 0.1 m, and must still collide cleanly on its lowered top.
      expect(collider.test(coveX, 0.1, coveZ, dynamics), isNull);
      final coveHit = collider.test(coveX, coveBaseY + 0.15, coveZ, dynamics);
      expect(coveHit, isNotNull);
      expect(coveHit!.surface, equals(RainSurface.prop));
      expect(coveHit.y, closeTo(coveBaseY + 0.26, 1e-4));
    });

    test('flat Super Ultra RainHeightGrid preserves maxHeight == 0.0 fast path', () {
      final flatGrid = buildRainHeightGrid(-1.35);
      expect(flatGrid.maxHeight, equals(0.0));
      final collider = RainCollider(
        grid: flatGrid,
        seaLevel: -1.35,
        props: const <RainProp>[],
      );
      expect(collider.test(0.0, 0.06, 0.0, RainDynamics()), isNull);
      final hit = collider.test(0.0, -0.02, 0.0, RainDynamics());
      expect(hit, isNotNull);
      expect(hit!.surface, equals(RainSurface.ground));
    });
  });

  group('Review Focus #3 & #4: Aspect-aware framing, fireworks fit & sky elevation', () {
    test('landscape framing uses exact 40° FOV and spec orbit distances', () {
      final desktop = computeRealisticOrbitFraming(
        aspectRatio: 16.0 / 9.0,
        inlinePreview: false,
      );
      expect(desktop.fovDegrees, equals(kRealisticOrbitFovDegrees));
      expect(desktop.distance, equals(38.0));
      expect(desktop.polar, closeTo(-0.02, 1e-6));
      expect(desktop.target.y, closeTo(3.4, 1e-6));
      expect(desktop.farPlane, equals(kRealisticFarPlane));
      expect(desktop.minDistance, equals(16.0));
      expect(desktop.maxDistance, equals(96.0));

      final inline = computeRealisticOrbitFraming(
        aspectRatio: 340.0 / 248.0,
        inlinePreview: true,
      );
      expect(inline.fovDegrees, equals(40.0));
      expect(inline.distance, equals(34.0));
      expect(inline.farPlane, equals(760.0));
    });

    test('portrait phone framing widens distance so horizontal span >= 28 m', () {
      const iphoneAspect = 393.0 / 852.0;
      final portrait = computeRealisticOrbitFraming(
        aspectRatio: iphoneAspect,
        inlinePreview: false,
      );
      expect(portrait.distance, inInclusiveRange(52.0, 68.0));
      expect(portrait.distance, lessThan(portrait.maxDistance));

      final horizontalSpan =
          2.0 *
          portrait.distance *
          math.tan(portrait.fovDegrees * math.pi / 360.0) *
          iphoneAspect;
      expect(horizontalSpan, greaterThanOrEqualTo(28.0));

      // Camera eye stays safely above sea level even at widened distance.
      final eyeY = portrait.target.y + portrait.distance * math.sin(portrait.polar);
      expect(eyeY, greaterThan(0.0));
    });

    test('fireworks layout fits inside vertical & horizontal frustum on portrait and inline', () {
      void assertFitsFrustum({
        required double aspect,
        required bool inlinePreview,
        required String label,
      }) {
        final framing = computeRealisticOrbitFraming(
          aspectRatio: aspect,
          inlinePreview: inlinePreview,
        );
        final fw = computeRealisticFireworksLayout(
          aspectRatio: aspect,
          inlinePreview: inlinePreview,
        );
        expect(fw.textHalfWidth, greaterThan(2.5), reason: label);
        expect(fw.textHalfHeight, greaterThan(2.0), reason: label);

        // Verify across 16 orbit azimuths around the full 360° circle.
        for (var i = 0; i < 16; i++) {
          final az = (i / 16.0) * 2.0 * math.pi;
          final cosP = math.cos(framing.polar);
          final sinP = math.sin(framing.polar);
          final eye =
              framing.target +
              vm.Vector3(-math.sin(az) * cosP, sinP, -math.cos(az) * cosP) *
                  framing.distance;
          final forward = (framing.target - eye).normalized();
          final right = forward.cross(vm.Vector3(0, 1, 0)).normalized();
          final up = right.cross(forward).normalized();

          // Check against BOTH actual framing FOV and nominal 40° FOV.
          for (final fovDeg in <double>[
            framing.fovDegrees,
            kRealisticOrbitFovDegrees,
          ]) {
            final tanHalfY = math.tan(fovDeg * math.pi / 360.0);
            final tanHalfX = tanHalfY * aspect;
            for (final sx in const <double>[-1.0, 1.0]) {
              for (final sy in const <double>[-1.0, 1.0]) {
                final corner =
                    fw.blastCenter +
                    right * (sx * fw.textHalfWidth) +
                    up * (sy * fw.textHalfHeight);
                final rel = corner - eye;
                final depth = rel.dot(forward);
                expect(depth, greaterThan(1.0), reason: label);
                final ndcX = (rel.dot(right) / (depth * tanHalfX)).abs();
                final ndcY = (rel.dot(up) / (depth * tanHalfY)).abs();
                expect(
                  ndcX,
                  lessThan(0.92),
                  reason: '$label corner ($sx,$sy) at az=$az fov=$fovDeg clipped X (ndcX=$ndcX)',
                );
                expect(
                  ndcY,
                  lessThan(0.92),
                  reason: '$label corner ($sx,$sy) at az=$az fov=$fovDeg clipped Y (ndcY=$ndcY)',
                );
              }
            }
          }
        }
      }

      assertFitsFrustum(
        aspect: 393.0 / 852.0,
        inlinePreview: false,
        label: 'iPhone portrait 393x852',
      );
      assertFitsFrustum(
        aspect: 340.0 / 248.0,
        inlinePreview: true,
        label: 'Inline chat card 340x248',
      );
      assertFitsFrustum(
        aspect: 16.0 / 9.0,
        inlinePreview: false,
        label: 'Desktop landscape 16:9',
      );
    });

    test('sun (10:30, 12:00, 17:12) and moon (01:30) stay cleanly inside 40° top frustum', () {
      final landscape = computeRealisticOrbitFraming(
        aspectRatio: 16.0 / 9.0,
        inlinePreview: false,
      );
      // Camera looks slightly up by -polar (+0.02 rad = +1.15°).
      final topFrustumElevDeg =
          (-landscape.polar * 180.0 / math.pi) + landscape.fovDegrees * 0.5;
      expect(topFrustumElevDeg, closeTo(21.15, 0.05));

      final dayNight = DayNightCycleComponent(
        latitude: kRealisticSunLatitude,
        applyLightingToTarget: false,
      );
      for (final hour in <double>[10.5, 12.0, 17.2]) {
        dayNight.timeOfDay = hour;
        final elevDeg = elevationOf(dayNight.sunDirection) * 180.0 / math.pi;
        expect(
          elevDeg,
          greaterThan(0.0),
          reason: 'Sun at $hour h should be above horizon',
        );
        expect(
          elevDeg,
          lessThanOrEqualTo(16.5),
          reason: 'Sun at $hour h ($elevDeg°) must sit comfortably below top edge',
        );
        expect(elevDeg, lessThan(topFrustumElevDeg - 4.0));
      }

      final transitMoon = realisticMoonDirectionFor(kMoonTransitHour);
      expect(transitMoon.length, closeTo(1.0, 1e-6));
      final moonElevDeg = elevationOf(transitMoon) * 180.0 / math.pi;
      expect(moonElevDeg, closeTo(14.5, 0.05));
      expect(moonElevDeg, lessThan(topFrustumElevDeg - 5.0));
    });

    test('realisticLutBlendFor eases smoothly across day, night, and rain', () {
      final clearDay = realisticLutBlendFor(night: 0.0, rain: 0.0);
      final clearNight = realisticLutBlendFor(night: 1.0, rain: 0.0);
      final heavyRainDay = realisticLutBlendFor(night: 0.0, rain: 1.0);
      final heavyRainNight = realisticLutBlendFor(night: 1.0, rain: 1.0);

      expect(clearDay, closeTo(0.72, 0.02));
      expect(clearNight, closeTo(0.45, 0.02));
      expect(heavyRainDay, closeTo(0.55, 0.02));
      expect(heavyRainNight, closeTo(0.45, 0.02));
      expect(clearDay, greaterThan(heavyRainDay));
      expect(heavyRainDay, greaterThan(clearNight));
    });
  });

  group('Review Focus #5: NPC & BallPhysics heightfield round-trip grounding', () {
    test('NpcSteeringMotion follows sculpted dunes and cleanly returns to y = 0', () {
      final terrain = RealisticIslandTerrain(seed: 5, seaLevel: -1.35);
      // Pick an elevated dune point inside walkableRadius (9.0 m).
      final duneX = 8.2 * math.cos(1.65);
      final duneZ = 8.2 * math.sin(1.65);
      final duneH = terrain.height(duneX, duneZ);
      expect(duneH, greaterThan(0.15));

      final npc = NpcSteeringMotion(
        position: vm.Vector3(2.0, 0.0, 2.0),
        groundY: 0.0,
        groundHeightAt: terrain.height,
      );
      npc.moveTo(vm.Vector3(duneX, 0.0, duneZ));
      for (var i = 0; i < 160; i++) {
        npc.advance(
          0.05,
          playerPosition: vm.Vector3(-8.0, 0.0, -8.0),
          walkableRadius: 9.0,
          campfire: vm.Vector3(0.0, 0.0, -0.45),
          campfireAvoidRadius: 1.2,
        );
      }
      expect(
        npc.position.y,
        closeTo(terrain.height(npc.position.x, npc.position.z), 1e-4),
      );
      expect(npc.position.y, greaterThan(0.12));

      // Leave Realistic mode: clear heightfield callback and snap back to flat y = 0.
      npc.groundHeightAt = null;
      npc.snapToGround();
      expect(npc.currentGroundY, equals(0.0));
      expect(npc.position.y, equals(0.0));

      // Moving afterwards stays strictly on flat y = 0.
      npc.moveTo(vm.Vector3(4.0, 0.0, 3.0));
      npc.advance(
        0.05,
        playerPosition: vm.Vector3(-8.0, 0.0, -8.0),
        walkableRadius: 9.0,
        campfire: vm.Vector3(0.0, 0.0, -0.45),
        campfireAvoidRadius: 1.2,
      );
      expect(npc.position.y, equals(0.0));
    });

    test('BallPhysicsWorld grounds balls on elevated dunes and resets cleanly to y = 0', () {
      final terrain = RealisticIslandTerrain(seed: 5, seaLevel: -1.35);
      // Bluff/dune elevated coordinate inside islandRimRadius (9.9 m).
      final hillX = 8.4 * math.cos(kRealisticBluffAngle);
      final hillZ = 8.4 * math.sin(kRealisticBluffAngle);
      final hillH = terrain.height(hillX, hillZ);
      expect(hillH, greaterThan(0.8));

      final world = BallPhysicsWorld(
        groundY: 0.0,
        groundHeightAt: terrain.height,
        obstacles: const <IslandObstacle>[],
      );
      world.balls.add(
        PhysicsBall(
          position: vm.Vector3(hillX, hillH + 2.0, hillZ),
          velocity: vm.Vector3.zero(),
          radius: 0.32,
          groundY: 0.0,
        ),
      );

      // Settle ball under gravity onto the sculpted bluff.
      for (var i = 0; i < 160; i++) {
        world.update(0.033);
      }
      final ball = world.balls.single;
      expect(ball.position.y, closeTo(hillH + ball.radius, 0.02));

      // Switch back to flat Super/Ultra/Normal mode: clear callback & snap.
      world.groundHeightAt = null;
      world.snapBallsToGround();
      expect(ball.position.y, closeTo(0.0 + ball.radius, 1e-6));

      // Stepping afterwards keeps ball resting on flat y = 0.
      for (var i = 0; i < 20; i++) {
        world.update(0.033);
      }
      expect(ball.position.y, closeTo(0.0 + ball.radius, 1e-4));
    });
  });
}
