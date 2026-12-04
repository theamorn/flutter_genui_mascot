import 'dart:math' as math;
import 'dart:typed_data';

import 'package:a2ui_core/a2ui_core.dart';
import 'package:a2ui_flutter/a2ui_flutter.dart';
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_scene/scene.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gen_ui/catalog.dart';
import 'package:gen_ui/three_d/island/ball_physics.dart';
import 'package:gen_ui/three_d/island/island_scene.dart';
import 'package:gen_ui/three_d/island/realistic/realistic_framing.dart';
import 'package:gen_ui/three_d/island/realistic/realistic_layout.dart';
import 'package:gen_ui/three_d/island/realistic/realistic_rig.dart';
import 'package:gen_ui/three_d/island/realistic/realistic_terrain.dart';
import 'package:gen_ui/three_d/island/savings_banner.dart';
import 'package:gen_ui/three_d/island/savings_island_inline_3d.dart';
import 'package:gen_ui/three_d/island/scene_app.dart';
import 'package:gen_ui/three_d/island/super_ultra/rain_collision.dart';
import 'package:gen_ui/three_d/island/tap_to_move.dart';
import 'package:vector_math/vector_math.dart' as vm;

void main() {
  group('IslandQuality 4-mode contract & scene state helpers', () {
    test('IslandQuality.values exposes all 4 quality tiers in order', () {
      expect(
        IslandQuality.values,
        equals(const <IslandQuality>[
          IslandQuality.normal,
          IslandQuality.ultra,
          IslandQuality.superUltra,
          IslandQuality.superUltraRealistic,
        ]),
      );
      expect(
        IslandQuality.values.asNameMap()['superUltraRealistic'],
        equals(IslandQuality.superUltraRealistic),
      );
    });

    test('IslandQuality capability helpers stay consistent across all 4 tiers', () {
      expect(IslandQuality.normal.isUltraMode, isFalse);
      expect(IslandQuality.normal.isSuperUltra, isFalse);
      expect(IslandQuality.normal.isRealistic, isFalse);

      expect(IslandQuality.ultra.isUltraMode, isTrue);
      expect(IslandQuality.ultra.isSuperUltra, isFalse);
      expect(IslandQuality.ultra.isRealistic, isFalse);

      expect(IslandQuality.superUltra.isUltraMode, isTrue);
      expect(IslandQuality.superUltra.isSuperUltra, isTrue);
      expect(IslandQuality.superUltra.isRealistic, isFalse);

      expect(IslandQuality.superUltraRealistic.isUltraMode, isTrue);
      expect(IslandQuality.superUltraRealistic.isSuperUltra, isTrue);
      expect(IslandQuality.superUltraRealistic.isRealistic, isTrue);
    });
  });

  group('GenUI inline & fullscreen Realistic 3D UI integration', () {
    testWidgets(
      'SavingsIslandInline3DView renders REALISTIC 3D badge and fallback cleanly',
      (tester) async {
        await tester.pumpWidget(
          const MaterialApp(
            home: Scaffold(
              body: SavingsIslandInline3DView(
                data: SavingsIslandData(
                  goalName: 'Phuket Trip',
                  savedAmount: 14000,
                  targetAmount: 20000,
                  message: 'GREAT PACE! 🌴',
                ),
                celebrationNonce: 0,
              ),
            ),
          ),
        );
        await tester.pump(const Duration(milliseconds: 100));

        expect(find.byKey(const Key('savings_island_inline_3d')), findsOneWidget);
        expect(find.text('REALISTIC 3D'), findsOneWidget);
        expect(find.text('SUPER ULTRA'), findsNothing);
        expect(find.textContaining('REALISTIC 3D ISLAND'), findsOneWidget);
      },
    );

    testWidgets(
      'SavingsIsland3DWidget catalog card renders REALISTIC 3D badge cleanly',
      (tester) async {
        final processor = MessageProcessor<ComponentImplementation>(
          catalogs: [storyCatalog],
          defaultVersion: A2uiProtocolVersion.v1_0,
        );
        addTearDown(processor.model.dispose);

        processor.processMessages([
          {
            'version': '1.0',
            'createSurface': {
              'surfaceId': 'realistic_island_card',
              'catalogId': kStoryCatalogId,
              'components': [
                {
                  'id': 'root',
                  'component': 'SavingsIsland3DWidget',
                  'goalName': 'PHUKET TRIP',
                  'savedAmount': 16500,
                  'targetAmount': 20000,
                  'message': 'CONGRATZ! 🎆',
                },
              ],
            },
          },
        ]);

        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: SingleChildScrollView(
                padding: const EdgeInsets.all(16),
                child: A2uiSurface(
                  surface: processor.model.getSurface('realistic_island_card')!,
                ),
              ),
            ),
          ),
        );
        await tester.pump(const Duration(milliseconds: 100));

        expect(find.byKey(const Key('savings_island_inline_3d')), findsOneWidget);
        expect(find.text('REALISTIC 3D'), findsOneWidget);
        expect(find.text('SAVING ฿16,500 / ฿20,000'), findsOneWidget);
      },
    );

    testWidgets(
      'IslandSceneScreen mounts cleanly in headless widget test',
      (tester) async {
        await tester.pumpWidget(
          const MaterialApp(
            home: IslandSceneScreen(
              savingsData: SavingsIslandData(
                goalName: 'Phuket Trip',
                savedAmount: 10000,
                targetAmount: 20000,
              ),
            ),
          ),
        );
        await tester.pump(const Duration(milliseconds: 100));
        expect(find.byType(IslandSceneScreen), findsOneWidget);
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'IslandModeSelector renders all 4 quality pills without overflow on narrow phones',
      (tester) async {
        tester.view.physicalSize = const Size(375, 812);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        final tapped = <IslandQuality>[];
        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: Padding(
                padding: const EdgeInsets.all(14),
                child: IslandModeSelector(
                  quality: IslandQuality.superUltraRealistic,
                  buildingSuperUltra: false,
                  buildingRealistic: false,
                  onModeChanged: tapped.add,
                ),
              ),
            ),
          ),
        );
        await tester.pump();

        expect(find.text('⚡ Normal'), findsOneWidget);
        expect(find.text('🔥 Ultra'), findsOneWidget);
        expect(find.text('💎 Super'), findsOneWidget);
        expect(find.text('🌅 Realistic'), findsOneWidget);
        expect(tester.takeException(), isNull);

        await tester.tap(find.text('⚡ Normal'));
        await tester.tap(find.text('🔥 Ultra'));
        await tester.tap(find.text('💎 Super'));
        await tester.tap(find.text('🌅 Realistic'));
        await tester.pump();

        expect(
          tapped,
          equals(const <IslandQuality>[
            IslandQuality.normal,
            IslandQuality.ultra,
            IslandQuality.superUltra,
            IslandQuality.superUltraRealistic,
          ]),
        );

        // Building Realistic feedback label.
        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: Padding(
                padding: const EdgeInsets.all(14),
                child: IslandModeSelector(
                  quality: IslandQuality.superUltra,
                  buildingSuperUltra: false,
                  buildingRealistic: true,
                  onModeChanged: (_) {},
                ),
              ),
            ),
          ),
        );
        await tester.pump();
        expect(find.text('🌅 Build…'), findsOneWidget);
        expect(tester.takeException(), isNull);
      },
    );
  });

  group('Review Focus #5: Round-trip heightfield reset (Realistic <-> Flat)', () {
    test(
      'WalkerMotion, NpcSteeringMotion, and BallPhysicsWorld transition cleanly from sculpted dunes back to y = 0',
      () {
        const seaLevel = IslandDimensions.seaY;
        final terrain = RealisticIslandTerrain(seed: 5, seaLevel: seaLevel);
        final layout = buildRealisticWorldLayout(
          heightAt: terrain.height,
          shorelineRadius: terrain.shorelineRadius,
          rockiness: terrain.rockiness,
          dirtMask: terrain.dirtMask,
          seaLevel: seaLevel,
        );

        // Locate an elevated point on the rocky headland bluff inside walkableRadius.
        final bluffX = 8.3 * math.cos(kRealisticBluffAngle);
        final bluffZ = 8.3 * math.sin(kRealisticBluffAngle);
        final bluffH = terrain.height(bluffX, bluffZ);
        expect(bluffH, greaterThan(0.75));

        // Locate an elevated coastal dune point inside walkableRadius.
        final duneX = 8.1 * math.cos(1.65);
        final duneZ = 8.1 * math.sin(1.65);
        final duneH = terrain.height(duneX, duneZ);
        expect(duneH, greaterThan(0.15));

        // 1. WalkerMotion climbs onto sculpted bluff, then returns cleanly to flat y = 0.
        final walker = WalkerMotion(
          position: vm.Vector3(0.0, 0.0, 1.1),
          speed: 2.5,
          groundY: IslandDimensions.groundY,
          groundHeightAt: terrain.height,
          seaLevel: seaLevel,
        );
        walker.moveTo(vm.Vector3(bluffX, bluffH, bluffZ));
        for (var i = 0; i < 160; i++) {
          walker.advance(0.05);
        }
        expect(
          walker.position.y,
          closeTo(terrain.height(walker.position.x, walker.position.z), 0.02),
        );
        expect(walker.position.y, greaterThan(0.75));

        // Switch back to flat mode (matching IslandScene._syncSuperUltra / _syncRealistic).
        walker.groundHeightAt = null;
        if (walker.verticalVelocity <= 0.0) {
          walker.position.y = walker.currentGroundY;
        }
        expect(walker.currentGroundY, equals(0.0));
        expect(walker.position.y, equals(0.0));
        walker.moveTo(vm.Vector3(2.0, 0.0, 2.0));
        walker.advance(0.05);
        expect(walker.position.y, equals(0.0));

        // 2. NpcSteeringMotion traverses elevated dune, then resets cleanly to flat y = 0.
        final npc = NpcSteeringMotion(
          position: vm.Vector3(2.0, 0.0, 2.0),
          groundY: IslandDimensions.groundY,
          groundHeightAt: terrain.height,
        );
        npc.moveTo(vm.Vector3(duneX, 0.0, duneZ));
        for (var i = 0; i < 160; i++) {
          npc.advance(
            0.05,
            playerPosition: vm.Vector3(-8.0, 0.0, -8.0),
            walkableRadius: IslandDimensions.walkableRadius,
            campfire: vm.Vector3(
              IslandDimensions.campfireX,
              IslandDimensions.groundY,
              IslandDimensions.campfireZ,
            ),
            campfireAvoidRadius: 1.4,
          );
        }
        expect(npc.position.y, greaterThan(0.12));

        npc
          ..groundHeightAt = null
          ..snapToGround();
        expect(npc.currentGroundY, equals(0.0));
        expect(npc.position.y, equals(0.0));

        // 3. BallPhysicsWorld swaps to Realistic heightfield + obstacles, then restores flat + default obstacles.
        final world = BallPhysicsWorld(
          groundY: IslandDimensions.groundY,
          groundHeightAt: terrain.height,
          obstacles: layout.obstacles,
        );
        world.balls.add(
          PhysicsBall(
            position: vm.Vector3(bluffX, bluffH + 1.5, bluffZ),
            velocity: vm.Vector3.zero(),
            radius: 0.32,
            groundY: IslandDimensions.groundY,
          ),
        );
        for (var i = 0; i < 160; i++) {
          world.update(0.033);
        }
        final ball = world.balls.single;
        final landedH = terrain.height(ball.position.x, ball.position.z);
        expect(ball.position.y, closeTo(landedH + ball.radius, 0.03));
        expect(ball.position.y, greaterThan(0.7 + ball.radius));

        // Leave Realistic mode: restore default obstacles, clear heightfield & snap balls.
        world.obstacles
          ..clear()
          ..addAll(IslandObstacle.defaultObstacles());
        world
          ..groundHeightAt = null
          ..snapBallsToGround();
        expect(world.obstacles.length, equals(IslandObstacle.defaultObstacles().length));
        expect(ball.position.y, closeTo(IslandDimensions.groundY + ball.radius, 1e-6));

        for (var i = 0; i < 20; i++) {
          world.update(0.033);
        }
        expect(ball.position.y, closeTo(IslandDimensions.groundY + ball.radius, 1e-4));
      },
    );
  });

  group('Final Review Fix Wave regressions', () {
    testWidgets(
      'SavingsIslandInline3DView and IslandSceneScreen handle data updates and unmount disposal cleanly',
      (tester) async {
        // Mount SavingsIslandInline3DView, trigger a savings update crossing
        // >75% and a celebrationNonce bump, then unmount cleanly.
        await tester.pumpWidget(
          const MaterialApp(
            home: Scaffold(
              body: SavingsIslandInline3DView(
                data: SavingsIslandData(
                  goalName: 'Phuket Trip',
                  savedAmount: 10000,
                  targetAmount: 20000,
                  message: 'GREAT PACE! 🌴',
                ),
                celebrationNonce: 0,
              ),
            ),
          ),
        );
        await tester.pump(const Duration(milliseconds: 60));

        await tester.pumpWidget(
          const MaterialApp(
            home: Scaffold(
              body: SavingsIslandInline3DView(
                data: SavingsIslandData(
                  goalName: 'Phuket Trip',
                  savedAmount: 18500,
                  targetAmount: 20000,
                  message: 'CONGRATZ! 🎆',
                ),
                celebrationNonce: 1,
              ),
            ),
          ),
        );
        await tester.pump(const Duration(milliseconds: 60));
        expect(find.text('REALISTIC 3D'), findsOneWidget);
        expect(find.text('SAVING ฿18,500 / ฿20,000'), findsOneWidget);

        // Unmount inline view cleanly (verifies dispose() cleans timers & scene).
        await tester.pumpWidget(const MaterialApp(home: Scaffold()));
        await tester.pump(const Duration(milliseconds: 60));
        expect(tester.takeException(), isNull);

        // Mount and immediately unmount IslandSceneScreen to verify lifecycle
        // disposal while async _boot() runs.
        await tester.pumpWidget(
          const MaterialApp(
            home: IslandSceneScreen(
              savingsData: SavingsIslandData(
                goalName: 'Phuket Trip',
                savedAmount: 16000,
                targetAmount: 20000,
              ),
            ),
          ),
        );
        await tester.pump(const Duration(milliseconds: 30));
        await tester.pumpWidget(const MaterialApp(home: Scaffold()));
        await tester.pump(const Duration(milliseconds: 60));
        expect(tester.takeException(), isNull);
      },
    );

    test(
      'In-place aspect dolly and clamped polar exit avoid controller detachment and ~8 deg overshoot',
      () {
        final target = vm.Vector3(0.0, 3.4, 0.0);
        final landscapeFraming = computeRealisticOrbitFraming(
          aspectRatio: 16.0 / 9.0,
          inlinePreview: false,
        );
        final portraitFraming = computeRealisticOrbitFraming(
          aspectRatio: 393.0 / 852.0,
          inlinePreview: false,
        );

        final controller = OrbitCameraController(
          target: target,
          distance: landscapeFraming.distance,
          azimuth: 0.4,
          polar: landscapeFraming.polar,
          minDistance: landscapeFraming.minDistance,
          maxDistance: landscapeFraming.maxDistance,
          minPolar: -0.06,
          maxPolar: 1.15,
          panSpeed: 0.0,
          smoothing: 0.45,
        );
        final cameraNode = Node(name: 'test_cam')
          ..addComponent(
            CameraComponent(
              projection: PerspectiveProjection(
                fovRadiansY: landscapeFraming.fovDegrees * vm.degrees2Radians,
                near: 0.15,
                far: landscapeFraming.farPlane,
              ),
            ),
          )
          ..addComponent(controller);
        controller.update(0.0);

        // In-place portrait aspect update mutates distance limits & dollies
        // smoothly on the exact same attached controller instance.
        controller
          ..minDistance = portraitFraming.minDistance
          ..maxDistance = portraitFraming.maxDistance
          ..dollyBy(
            computeInPlaceDollyAmount(
              currentDistance: controller.distance,
              targetDistance: portraitFraming.distance,
              dollySpeed: controller.dollySpeed,
            ),
          );
        for (var i = 0; i < 120; i++) {
          controller.update(0.05);
        }
        expect(
          identical(
            cameraNode.getComponent<OrbitCameraController>(),
            controller,
          ),
          isTrue,
        );
        expect(controller.distance, closeTo(portraitFraming.distance, 0.05));

        // Exiting Realistic (polar = -0.02) to Normal/Ultra (minPolar = 0.12,
        // wantPolar = 0.62): clamping starting polar to [minPolar, maxPolar]
        // before orbitBy(0, wantPolar - polar) eliminates the ~0.14 rad overshoot.
        const minPolar = 0.12;
        const maxPolar = 1.15;
        const wantPolar = 0.62;
        final clampedStartPolar = clampOrbitStartPolar(
          rawPolar: landscapeFraming.polar,
          minPolar: minPolar,
          maxPolar: maxPolar,
        );
        expect(clampedStartPolar, equals(minPolar));
        final exitTarget = vm.Vector3(0.0, 0.2, 0.0);
        final exitOrbit = OrbitCameraController(
          target: exitTarget,
          distance: 40.0,
          azimuth: 0.4,
          polar: clampedStartPolar,
          minDistance: 20.0,
          maxDistance: 70.0,
          minPolar: minPolar,
          maxPolar: maxPolar,
          panSpeed: 0.0,
          smoothing: 0.18,
        )..orbitBy(0.0, wantPolar - clampedStartPolar);
        final exitNode = Node(name: 'exit_cam')
          ..addComponent(CameraComponent())
          ..addComponent(exitOrbit);
        for (var i = 0; i < 120; i++) {
          exitOrbit.update(0.05);
        }
        final offset = exitNode.position - exitTarget;
        final settledPolar =
            math.asin((offset.y / offset.length).clamp(-1.0, 1.0));
        expect(settledPolar, closeTo(wantPolar, 1e-3));
      },
    );

    testWidgets(
      'ValueListenableBuilder rebinds CameraControls when orbitListenable updates & SavingsIslandInline3DView rebuilds cleanly',
      (tester) async {
        final orbitA = OrbitCameraController(distance: 38.0);
        final orbitB = OrbitCameraController(distance: 58.0);
        final notifier = ValueNotifier<OrbitCameraController>(orbitA);
        addTearDown(notifier.dispose);

        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: Column(
                children: [
                  SizedBox(
                    height: 120,
                    child: ValueListenableBuilder<OrbitCameraController>(
                      valueListenable: notifier,
                      builder: (context, controller, child) => CameraControls(
                        controller: controller,
                        autofocus: false,
                        child: child!,
                      ),
                      child: const SizedBox.expand(),
                    ),
                  ),
                  const SavingsIslandInline3DView(
                    data: SavingsIslandData(
                      goalName: 'Phuket Trip',
                      savedAmount: 12000,
                      targetAmount: 20000,
                      message: 'GREAT PACE! 🌴',
                    ),
                    celebrationNonce: 0,
                  ),
                ],
              ),
            ),
          ),
        );
        await tester.pump();

        expect(
          tester.widget<CameraControls>(find.byType(CameraControls)).controller,
          same(orbitA),
        );

        // Simulate _reframeCamera() swapping the OrbitCameraController.
        notifier.value = orbitB;
        await tester.pump();

        expect(
          tester.widget<CameraControls>(find.byType(CameraControls)).controller,
          same(orbitB),
        );
        expect(find.byKey(const Key('savings_island_inline_3d')), findsOneWidget);
        expect(tester.takeException(), isNull);
      },
    );

    test(
      'RealisticRig couples planar reflection state to seaEnabled and unmounts cleanly',
      () {
        final rig = RealisticRig(
          seaY: IslandDimensions.seaY,
          campfireBase: vm.Vector3(
            IslandDimensions.campfireX,
            IslandDimensions.groundY,
            IslandDimensions.campfireZ,
          ),
          playerPosition: vm.Vector3.zero,
          campfireIntensity: () => 0.0,
        );

        expect(rig.isBuilt, isFalse);
        expect(rig.isMounted, isFalse);
        expect(rig.isPlanarReflectionEffective, isTrue);

        rig.setSeaEnabled(false);
        expect(rig.isPlanarReflectionEffective, isFalse);

        rig.setSeaEnabled(true);
        expect(rig.isPlanarReflectionEffective, isTrue);

        rig.setPlanarReflectionEnabled(false);
        expect(rig.isPlanarReflectionEffective, isFalse);

        // Toggling sea off and on while planarReflection is off keeps it off.
        rig.setSeaEnabled(false);
        rig.setSeaEnabled(true);
        expect(rig.isPlanarReflectionEffective, isFalse);

        rig.setPlanarReflectionEnabled(true);
        expect(rig.isPlanarReflectionEffective, isTrue);

        // Unmounting resets sky flash safely even when unbuilt.
        rig.unmount();
        expect(rig.isMounted, isFalse);
      },
    );

    test(
      'Rain collision testBelow includes collider.grid.maxHeight over sculpted Realistic headland',
      () {
        const seaLevel = IslandDimensions.seaY;
        final terrain = RealisticIslandTerrain(seed: 5, seaLevel: seaLevel);
        const halfSize = 14.0;
        const resolution = 0.5;
        final samples = (2 * halfSize / resolution).round() + 1;
        final heights = Float32List(samples * samples);
        for (var iz = 0; iz < samples; iz++) {
          final z = -halfSize + iz * resolution;
          for (var ix = 0; ix < samples; ix++) {
            final x = -halfSize + ix * resolution;
            heights[iz * samples + ix] = terrain.height(x, z);
          }
        }
        final grid = RainHeightGrid(
          heights: heights,
          resolution: resolution,
          halfSize: halfSize,
          outside: seaLevel - 3.0,
        );
        final collider = RainCollider(
          grid: grid,
          seaLevel: seaLevel,
          props: const <RainProp>[],
        );
        final dynamics = RainDynamics();

        expect(collider.propTop, equals(0.0));
        expect(collider.grid.maxHeight, greaterThan(0.75));

        final testBelow = math.max(
              math.max(collider.propTop, collider.grid.maxHeight),
              dynamics.highestPoint,
            ) +
            0.3;
        final bluffX = 8.3 * math.cos(kRealisticBluffAngle);
        final bluffZ = 8.3 * math.sin(kRealisticBluffAngle);
        final bluffH = grid.heightAt(bluffX, bluffZ);
        expect(bluffH, greaterThan(0.75));
        expect(testBelow, greaterThan(bluffH));

        final hit = collider.test(bluffX, bluffH - 0.02, bluffZ, dynamics);
        expect(hit, isNotNull);
        expect(hit!.surface, equals(RainSurface.ground));
      },
    );
  });
}
