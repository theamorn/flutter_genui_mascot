/// Pure-Dart coastal world layout and 3-species understory foliage scatter for
/// `IslandQuality.superUltraRealistic`.
///
/// Decoupled from `realistic_terrain.dart` and `flutter_gpu` via callback
/// parameters (and optional [RealisticTerrainQuery]) so it compiles and tests
/// cleanly in headless `flutter test`.
library;

import 'dart:math' as math;

import 'package:gen_ui/three_d/island/ball_physics.dart';
import 'package:gen_ui/three_d/island/super_ultra/procedural_textures.dart'
    show TileableNoise;
import 'package:gen_ui/three_d/island/super_ultra/rain_collision.dart';
import 'package:vector_math/vector_math.dart' as vm;

/// Lightweight read-only query interface satisfied by any sculpted island
/// terrain adapter.
abstract interface class RealisticTerrainQuery {
  double height(double x, double z);
  double shorelineRadius(double theta);
  double rockiness(double theta);
  double dirtMask(double x, double z);
  double duneMask(double x, double z);
  double get seaLevel;
}

/// One placed hero prop or floating maritime vessel in the realistic island.
class RealisticPropPlacement {
  const RealisticPropPlacement({
    required this.kind,
    required this.position,
    required this.yaw,
    required this.scale,
    this.variant = 0,
  });

  /// `'palm'`, `'rock'`, `'dock'`, `'skiff'`, or `'buoy'`.
  final String kind;
  final vm.Vector3 position;
  final double yaw;
  final double scale;
  final int variant;
}

/// Instanced `(transform, rgbaTint)` arrays for the 3 realistic coastal
/// foliage species.
class RealisticFoliageScatter {
  const RealisticFoliageScatter({
    required this.turf,
    required this.seaOats,
    required this.ferns,
  });

  /// Interior coastal lawn turf tufts (`~1,450`).
  final List<(vm.Matrix4, vm.Vector4)> turf;

  /// Taller golden coastal sea-oat tufts on sand dunes (`~620`).
  final List<(vm.Matrix4, vm.Vector4)> seaOats;

  /// Broad-leaf tropical fern clusters tucked around trunks, boulders & dock
  /// shore posts to conceal mesh-to-ground seams (`~420`).
  final List<(vm.Matrix4, vm.Vector4)> ferns;

  int get totalTufts => turf.length + seaOats.length + ferns.length;
}

/// Complete deterministic hero prop, pier, watercraft, collision obstacle, and
/// rain-collider layout for `IslandQuality.superUltraRealistic`.
class RealisticWorldLayout {
  const RealisticWorldLayout({
    required this.palms,
    required this.rocks,
    required this.dock,
    required this.boats,
    required this.obstacles,
    required this.rainProps,
    this.buoys = const <RealisticPropPlacement>[],
  });

  final List<RealisticPropPlacement> palms;
  final List<RealisticPropPlacement> rocks;
  final RealisticPropPlacement dock;
  final List<RealisticPropPlacement> boats;
  final List<RealisticPropPlacement> buoys;
  final List<IslandObstacle> obstacles;
  final List<RainProp> rainProps;
}

/// Campfire centre shared across `IslandScene` and `IslandTerrain`.
const double _kCampfireX = 0.0;
const double _kCampfireZ = -0.45;

/// Super Ultra flagpole anchor kept clear of tall trunks and boulders.
const double _kFlagpoleX = -1.0;
const double _kFlagpoleZ = 8.6;

/// Inner campfire + GenUI clearing keep-out radius for hero props.
const double _kPropClearingRadius = 3.85;

/// Inner campfire + GenUI clearing keep-out radius for foliage scatter.
const double _kFoliageClearingRadius = 3.65;

/// Generates the complete realistic island prop layout:
/// * 15 curved coconut palms framing the crescent cove, dunes & headland
///   (outside `r > 3.8 m` clearing, off trail, grounded at `heightAt - 0.08`).
/// * 20 coastal boulders (`variant` 0..2) clustering on the rocky headland
///   (`rockiness > 0.35`) and framing the sandy cove flanks (`heightAt - 0.12`).
/// * 1 weathered wooden pier rooted on the sunward cove beach (`coveAngle`)
///   extending radially out into the lagoon (`deckY ≈ seaLevel + 0.65`).
/// * 2 moored wooden skiffs + 2 coastal buoys floating outside the waterline
///   (`r = shore + 3.5..6.5 m`, one skiff moored beside the pier).
/// * Matching [IslandObstacle] hulls and [RainProp] entries.
RealisticWorldLayout buildRealisticWorldLayout({
  required double Function(double x, double z) heightAt,
  required double Function(double theta) shorelineRadius,
  required double Function(double theta) rockiness,
  required double Function(double x, double z) dirtMask,
  required double seaLevel,
  double coveAngle = 0.52,
}) {
  final rng = math.Random(2026);

  // ---- 1. Wooden pier / dock anchored on the sunward crescent cove beach ----
  final dockShore = shorelineRadius(coveAngle);
  final cosCove = math.cos(coveAngle);
  final sinCove = math.sin(coveAngle);

  // Walk slightly shoreward from the waterline so the dock ramp meets dry sand
  // cleanly while the deck sits right around seaLevel + 0.65 m.
  var dockAnchorR = math.max(7.8, dockShore - 1.45);
  var bestDiff = double.infinity;
  final targetSandY = seaLevel + 0.52;
  for (var r = dockShore - 0.45; r >= math.max(7.2, dockShore - 3.8); r -= 0.12) {
    final y = heightAt(cosCove * r, sinCove * r);
    if (y < seaLevel + 0.18 || y > seaLevel + 0.78) continue;
    final diff = (y - targetSandY).abs();
    if (diff < bestDiff) {
      bestDiff = diff;
      dockAnchorR = r;
    }
  }
  final dockX = cosCove * dockAnchorR;
  final dockZ = sinCove * dockAnchorR;
  final sandAtDock = heightAt(dockX, dockZ);
  final deckY = math.max(seaLevel + 0.65, math.min(seaLevel + 0.82, sandAtDock + 0.14));
  // Local +Z points radially outward along (cosCove, 0, sinCove).
  final dockYaw = math.atan2(cosCove, sinCove);

  final dock = RealisticPropPlacement(
    kind: 'dock',
    position: vm.Vector3(dockX, deckY, dockZ),
    yaw: dockYaw,
    scale: 1.0,
    variant: 0,
  );

  // Compute world positions of the 2 shoreward dock bollard posts (local ±0.76, 0, 0.45).
  final cosDock = math.cos(dockYaw);
  final sinDock = math.sin(dockYaw);
  vm.Vector2 dockLocalToWorldXZ(double lx, double lz) => vm.Vector2(
        dockX + lx * cosDock + lz * sinDock,
        dockZ - lx * sinDock + lz * cosDock,
      );
  final dockPostLeft = dockLocalToWorldXZ(-0.76, 0.45);
  final dockPostRight = dockLocalToWorldXZ(0.76, 0.45);

  bool inDockCorridor(double x, double z) {
    final r = math.sqrt(x * x + z * z);
    if (r < 6.8) return false;
    final theta = math.atan2(z, x);
    return _angleDiff(theta, coveAngle) < 0.18;
  }

  bool nearFlagpole(double x, double z) {
    final dx = x - _kFlagpoleX;
    final dz = z - _kFlagpoleZ;
    return dx * dx + dz * dz < 1.45 * 1.45;
  }

  bool inClearingOrTrail(double x, double z) {
    final r2 = x * x + z * z;
    if (r2 <= _kPropClearingRadius * _kPropClearingRadius) return true;
    final cDx = x - _kCampfireX;
    final cDz = z - _kCampfireZ;
    if (cDx * cDx + cDz * cDz <= _kPropClearingRadius * _kPropClearingRadius) {
      return true;
    }
    return dirtMask(x, z) > 0.14;
  }

  // ---- 2. 15 graceful coconut palms framing the cove, dunes & headland ----
  final palms = <RealisticPropPlacement>[];
  const targetPalms = 15;

  // Curated scenic azimuths & shoreline inset fractions:
  //   * Two signature leaning pairs framing the cove & pier entrance
  //   * Sweeping coastal dune grove around east/south/west arc
  //   * Sheltered backdrop palms behind the headland crest
  final palmSeeds = <(double angleOffsetFromCove, double insetFromShore, double scale)>[
    (0.24, 2.35, 1.06), // Right cove pier sentinel
    (-0.25, 2.45, 1.12), // Left cove pier sentinel
    (0.46, 3.15, 0.94), // Outer right cove dune
    (-0.48, 3.05, 0.98), // Outer left cove dune
    (0.84, 2.85, 1.08),
    (1.22, 3.60, 0.92),
    (1.58, 2.95, 1.14),
    (2.02, 3.70, 0.96),
    (2.42, 4.35, 1.04),
    (2.86, 4.55, 0.90), // Behind bluff inner shoulder
    (-2.92, 4.40, 1.08),
    (-2.40, 3.85, 0.88),
    (-1.90, 3.10, 1.12),
    (-1.38, 3.55, 0.96),
    (-0.88, 3.25, 1.02),
    // Extra fallback ring candidates in case a trail/bluff rejects a primary slot.
    (0.64, 4.75, 0.92),
    (1.78, 4.80, 1.00),
    (-1.62, 4.75, 0.94),
    (-0.66, 4.65, 1.04),
    (2.65, 5.20, 0.88),
  ];

  bool tryAddPalm(double theta, double r, double scale, double minSpacing) {
    final x = math.cos(theta) * r;
    final z = math.sin(theta) * r;
    if (inClearingOrTrail(x, z)) return false;
    if (inDockCorridor(x, z) || nearFlagpole(x, z)) return false;
    final y = heightAt(x, z);
    if (y < seaLevel + 0.50) return false;
    for (final existing in palms) {
      final dx = x - existing.position.x;
      final dz = z - existing.position.z;
      if (dx * dx + dz * dz < minSpacing * minSpacing) return false;
    }
    // Lean naturally outward toward the sea (trunk local +X bends along
    // (cos(yaw), 0, -sin(yaw)), so yaw = -theta leans radially outward!).
    final yaw = -theta + (rng.nextDouble() - 0.5) * 0.58;
    palms.add(
      RealisticPropPlacement(
        kind: 'palm',
        position: vm.Vector3(x, y - 0.08, z),
        yaw: yaw,
        scale: scale,
        variant: palms.length % 3,
      ),
    );
    return true;
  }

  for (final (dTheta, inset, scale) in palmSeeds) {
    if (palms.length >= targetPalms) break;
    final baseTheta = _wrapAngle(coveAngle + dTheta);
    final shore = shorelineRadius(baseTheta);
    final baseR = (shore - inset).clamp(_kPropClearingRadius + 0.65, shore - 1.9);
    if (tryAddPalm(baseTheta, baseR, scale, 2.35)) continue;
    // Small radial/angular local nudge if primary spot clips trail or flagpole.
    var placed = false;
    for (final da in const <double>[0.12, -0.12, 0.22, -0.22]) {
      for (final dr in const <double>[-0.8, 0.7, -1.6]) {
        final t = _wrapAngle(baseTheta + da);
        final sr = shorelineRadius(t);
        final rr = (baseR + dr).clamp(_kPropClearingRadius + 0.65, sr - 1.9);
        if (tryAddPalm(t, rr, scale, 2.25)) {
          placed = true;
          break;
        }
      }
      if (placed) break;
    }
  }

  // Deterministic ring fill fallback if a custom terrain callback has wide trails.
  var palmFillAttempts = 0;
  while (palms.length < targetPalms && palmFillAttempts < 260) {
    palmFillAttempts++;
    final theta = rng.nextDouble() * math.pi * 2.0 - math.pi;
    final shore = shorelineRadius(theta);
    final r = _kPropClearingRadius +
        0.7 +
        rng.nextDouble() * math.max(1.5, shore - _kPropClearingRadius - 2.6);
    final scale = 0.86 + rng.nextDouble() * 0.30;
    tryAddPalm(theta, r, scale, 1.95);
  }

  // ---- 3. 20 sculpted coastal boulders (headland cluster + cove flanks) ----
  final rocks = <RealisticPropPlacement>[];
  const targetRocks = 20;
  const targetHeadlandRocks = 12;

  bool tryAddRock({
    required double x,
    required double z,
    required double scale,
    required int variant,
    required double minRockSpacing,
    required double minPalmSpacing,
  }) {
    if (inClearingOrTrail(x, z)) return false;
    if (inDockCorridor(x, z) || nearFlagpole(x, z)) return false;
    final y = heightAt(x, z);
    if (y < seaLevel + 0.14) return false;
    for (final p in palms) {
      final dx = x - p.position.x;
      final dz = z - p.position.z;
      if (dx * dx + dz * dz < minPalmSpacing * minPalmSpacing) return false;
    }
    for (final r in rocks) {
      final dx = x - r.position.x;
      final dz = z - r.position.z;
      if (dx * dx + dz * dz < minRockSpacing * minRockSpacing) return false;
    }
    rocks.add(
      RealisticPropPlacement(
        kind: 'rock',
        position: vm.Vector3(x, y - 0.12, z),
        yaw: rng.nextDouble() * math.pi * 2.0,
        scale: scale,
        variant: variant % 3,
      ),
    );
    return true;
  }

  // Discover rocky headland arc dynamically from the `rockiness` callback.
  final rockyAngles = <double>[];
  for (var i = 0; i < 96; i++) {
    final theta = -math.pi + (i / 96.0) * math.pi * 2.0;
    if (rockiness(theta) > 0.35) {
      rockyAngles.add(theta);
    }
  }

  // 3a. Headland volcanic/limestone bluff outcrops + nested talus boulders.
  var headlandPlaced = 0;
  var headlandAttempts = 0;
  while (headlandPlaced < targetHeadlandRocks &&
      rockyAngles.isNotEmpty &&
      headlandAttempts < 280) {
    headlandAttempts++;
    final theta = rockyAngles[rng.nextInt(rockyAngles.length)] +
        (rng.nextDouble() - 0.5) * 0.08;
    final shore = shorelineRadius(theta);
    final isLarge = headlandPlaced < 6;
    final r = isLarge
        ? (shore - 4.4 + rng.nextDouble() * 3.0)
            .clamp(_kPropClearingRadius + 0.8, shore - 0.7)
        : (shore - 3.6 + rng.nextDouble() * 2.8)
            .clamp(_kPropClearingRadius + 0.6, shore - 0.5);
    final x = math.cos(theta) * r;
    final z = math.sin(theta) * r;
    final scale = isLarge
        ? 0.88 + rng.nextDouble() * 0.48
        : 0.46 + rng.nextDouble() * 0.36;
    if (tryAddRock(
      x: x,
      z: z,
      scale: scale,
      variant: headlandPlaced % 3,
      minRockSpacing: isLarge ? 1.55 : 0.95,
      minPalmSpacing: 1.35,
    )) {
      headlandPlaced++;
    }
  }

  // 3b. Cove flank & shoreline framing boulders (framing both sides of the
  // sandy crescent cove and beach shoulders).
  final coveFlankSeeds = <(double dTheta, double inset, double scale, int variant)>[
    (0.42, 1.15, 0.96, 0), // Right cove rocky point
    (0.50, 1.75, 0.62, 2), // Right cove companion rock
    (-0.44, 1.25, 0.92, 0), // Left cove rocky point
    (-0.53, 1.85, 0.58, 2), // Left cove companion rock
    (1.05, 1.90, 0.86, 1),
    (1.68, 2.20, 0.74, 2),
    (-1.12, 1.85, 0.84, 1),
    (-1.68, 2.10, 0.68, 0),
    (2.15, 2.30, 0.78, 1),
    (-0.78, 2.40, 0.56, 2),
  ];

  for (final (dTheta, inset, scale, variant) in coveFlankSeeds) {
    if (rocks.length >= targetRocks) break;
    final theta = _wrapAngle(coveAngle + dTheta);
    final shore = shorelineRadius(theta);
    final r = (shore - inset).clamp(_kPropClearingRadius + 0.7, shore - 0.45);
    tryAddRock(
      x: math.cos(theta) * r,
      z: math.sin(theta) * r,
      scale: scale,
      variant: variant,
      minRockSpacing: 1.0,
      minPalmSpacing: 1.25,
    );
  }

  // Deterministic fill fallback to ensure 18..22 rocks even on atypical callbacks.
  var rockFillAttempts = 0;
  while (rocks.length < targetRocks && rockFillAttempts < 240) {
    rockFillAttempts++;
    final theta = rng.nextDouble() * math.pi * 2.0 - math.pi;
    final shore = shorelineRadius(theta);
    final r = (shore - 4.2 + rng.nextDouble() * 3.4)
        .clamp(_kPropClearingRadius + 0.7, shore - 0.55);
    tryAddRock(
      x: math.cos(theta) * r,
      z: math.sin(theta) * r,
      scale: 0.52 + rng.nextDouble() * 0.55,
      variant: rocks.length % 3,
      minRockSpacing: 1.0,
      minPalmSpacing: 1.25,
    );
  }

  // ---- 4. 2 moored wooden skiffs + 2 coastal buoys floating outside beach ----
  RealisticPropPlacement placeFloating({
    required String kind,
    required double theta,
    required double outsideShore,
    required double yaw,
    required double scale,
    required int variant,
  }) {
    final shore = shorelineRadius(theta);
    final r = shore + outsideShore.clamp(3.6, 6.4);
    return RealisticPropPlacement(
      kind: kind,
      position: vm.Vector3(math.cos(theta) * r, seaLevel, math.sin(theta) * r),
      yaw: yaw,
      scale: scale,
      variant: variant,
    );
  }

  final boats = <RealisticPropPlacement>[
    // Skiff 0: moored right alongside the seaward pier head in the cove!
    placeFloating(
      kind: 'skiff',
      theta: _wrapAngle(coveAngle - 0.16),
      outsideShore: 4.15,
      yaw: dockYaw + 0.34,
      scale: 1.0,
      variant: 0,
    ),
    // Skiff 1: peacefully anchored off the opposite cove flank.
    placeFloating(
      kind: 'skiff',
      theta: _wrapAngle(coveAngle + 0.66),
      outsideShore: 5.25,
      yaw: dockYaw - 0.92,
      scale: 0.94,
      variant: 1,
    ),
  ];

  final buoys = <RealisticPropPlacement>[
    // Buoy 0: cove channel marker outside the pier mouth.
    placeFloating(
      kind: 'buoy',
      theta: _wrapAngle(coveAngle + 0.24),
      outsideShore: 5.85,
      yaw: 0.4,
      scale: 1.0,
      variant: 0,
    ),
    // Buoy 1: coastal reef warning marker off the rocky headland.
    placeFloating(
      kind: 'buoy',
      theta: _wrapAngle(coveAngle + math.pi - 0.36),
      outsideShore: 4.75,
      yaw: 1.9,
      scale: 0.96,
      variant: 1,
    ),
  ];

  // ---- 5. Matching physics obstacles & rain collision props ----
  final obstacles = <IslandObstacle>[
    const IslandObstacle(
      name: 'campfire',
      x: _kCampfireX,
      z: _kCampfireZ,
      radius: 0.55,
    ),
    for (var i = 0; i < palms.length; i++)
      IslandObstacle(
        name: 'realistic_palm_$i',
        x: palms[i].position.x,
        z: palms[i].position.z,
        radius: 0.38 * palms[i].scale,
      ),
    for (var i = 0; i < rocks.length; i++)
      IslandObstacle(
        name: 'realistic_rock_$i',
        x: rocks[i].position.x,
        z: rocks[i].position.z,
        radius: 0.52 * rocks[i].scale,
      ),
    IslandObstacle(
      name: 'realistic_dock_post_0',
      x: dockPostLeft.x,
      z: dockPostLeft.y,
      radius: 0.28,
    ),
    IslandObstacle(
      name: 'realistic_dock_post_1',
      x: dockPostRight.x,
      z: dockPostRight.y,
      radius: 0.28,
    ),
  ];

  final rainProps = <RainProp>[
    const RainProp('campfire', _kCampfireX, _kCampfireZ, 1.0),
    for (final p in palms)
      RainProp('palm', p.position.x, p.position.z, p.scale * 4.1),
    for (final r in rocks)
      RainProp(
        r.scale >= 0.72 ? 'rockLarge' : 'rockSmall',
        r.position.x,
        r.position.z,
        r.scale >= 0.72 ? r.scale * 2.1 : r.scale * 2.8,
      ),
  ];

  return RealisticWorldLayout(
    palms: palms,
    rocks: rocks,
    dock: dock,
    boats: boats,
    buoys: buoys,
    obstacles: obstacles,
    rainProps: rainProps,
  );
}

/// Distributes `~2,490` total coastal foliage instances (strictly `<= 2,800`)
/// across 3 species, all grounded at exact `heightAt(x, z)`, strictly dry
/// (`y > seaLevel + 0.30`), and strictly outside the campfire/GenUI clearing
/// and dirt trail:
/// * `turf` (`~1,450`): interior grassy lawn tufts
/// * `seaOats` (`~620`): golden arching coastal dune sea oats (`duneMask > 0.25`)
/// * `ferns` (`~420`): broad-leaf tropical fern clusters tucked in tight rings
///   (`r = 0.35..1.15 m`) around [seamAnchors] (palm trunks, boulders, dock) to
///   seamlessly conceal mesh-to-terrain transitions.
RealisticFoliageScatter scatterRealisticFoliage({
  required double Function(double x, double z) heightAt,
  required double Function(double x, double z) dirtMask,
  required double Function(double x, double z) duneMask,
  required List<IslandObstacle> obstacles,
  required List<RealisticPropPlacement> seamAnchors,
  required double seaLevel,
}) {
  final noise = TileableNoise(19);
  final rng = math.Random(73);
  final minDryY = seaLevel + 0.31;

  bool isBlockedByClearingOrTrail(double x, double z, {double maxDirt = 0.14}) {
    final r2 = x * x + z * z;
    if (r2 <= _kFoliageClearingRadius * _kFoliageClearingRadius) return true;
    final cDx = x - _kCampfireX;
    final cDz = z - _kCampfireZ;
    if (cDx * cDx + cDz * cDz <= 2.45 * 2.45) return true;
    return dirtMask(x, z) > maxDirt;
  }

  bool isBlockedByObstacle(double x, double z, {double pad = 0.14}) {
    for (final obstacle in obstacles) {
      final dx = x - obstacle.x;
      final dz = z - obstacle.z;
      final keepOut = obstacle.radius + pad;
      if (dx * dx + dz * dz < keepOut * keepOut) return true;
    }
    return false;
  }

  vm.Quaternion terrainTilt(double x, double z, double strength) {
    const eps = 0.22;
    final hx = heightAt(x + eps, z) - heightAt(x - eps, z);
    final hz = heightAt(x, z + eps) - heightAt(x, z - eps);
    final n = vm.Vector3(-hx * strength, 2.0 * eps, -hz * strength)..normalize();
    final up = vm.Vector3(0, 1, 0);
    final dot = up.dot(n).clamp(-1.0, 1.0);
    if (dot > 0.999) return vm.Quaternion.identity();
    final axis = up.cross(n)..normalize();
    return vm.Quaternion.axisAngle(axis, math.acos(dot));
  }

  // ---- 1. Coastal Turf Grass (~1,450 tufts across interior grassy zones) ----
  const turfTarget = 1450;
  final turfCandidates = <(vm.Matrix4, vm.Vector4)>[];
  const turfSpacing = 0.33;
  const scanExtent = 13.8;

  for (var gz = -scanExtent; gz <= scanExtent; gz += turfSpacing) {
    for (var gx = -scanExtent; gx <= scanExtent; gx += turfSpacing) {
      final x = gx + (rng.nextDouble() - 0.5) * turfSpacing * 0.92;
      final z = gz + (rng.nextDouble() - 0.5) * turfSpacing * 0.92;
      final roll = rng.nextDouble();
      final pick = rng.nextDouble();
      final yaw = rng.nextDouble() * math.pi * 2.0;

      if (isBlockedByClearingOrTrail(x, z, maxDirt: 0.12)) continue;
      final y = heightAt(x, z);
      if (y <= seaLevel + 0.50) continue; // Stay off wet/lower sandy beach.
      if (isBlockedByObstacle(x, z, pad: 0.14)) continue;

      final dune = duneMask(x, z);
      // Thin turf softly on dense sea-oat dune crests so species transition
      // organically.
      final duneAllowance = 1.0 - _smoothstep(0.45, 0.85, dune) * 0.72;
      final r = math.sqrt(x * x + z * z);
      // Gentle feathered fade right outside the clearing perimeter.
      final clearingEdge = _smoothstep(_kFoliageClearingRadius, 4.45, r);
      final clumping = 0.5 +
          0.5 * noise.fbm(x / 46.0 + 0.5, z / 46.0 + 0.5, period: 6, octaves: 2);
      final prob = (_smoothstep(0.18, 0.60, clumping) + 0.18) *
          duneAllowance *
          (0.45 + 0.55 * clearingEdge);
      if (roll > prob) continue;

      final scale = (0.64 + 0.56 * pick) * (0.76 + 0.36 * clumping);
      final dryness = _smoothstep(
        0.42,
        0.78,
        0.5 + 0.5 * noise.fbm(x / 20.0 + 0.3, z / 20.0 + 0.7, period: 4, octaves: 2),
      );
      final shade = 0.82 + 0.32 * pick;
      final tint = vm.Vector4(
        (1.0 + 0.42 * dryness) * shade,
        (1.0 + 0.06 * dryness) * shade,
        (1.0 - 0.28 * dryness) * shade,
        1.0,
      );
      final rot = vm.Quaternion.axisAngle(vm.Vector3(0, 1, 0), yaw);
      turfCandidates.add((
        vm.Matrix4.compose(
          vm.Vector3(x, y, z),
          rot,
          vm.Vector3.all(scale),
        ),
        tint,
      ));
    }
  }

  final turf = _selectUpTo(turfCandidates, turfTarget, rng);

  // ---- 2. Golden Coastal Sea Oats (~620 tufts along sand-to-turf dunes) ----
  const oatTarget = 620;
  final oatCandidates = <(vm.Matrix4, vm.Vector4)>[];
  const oatSpacing = 0.27;

  void scanOats(double spacing, {required double probBoost}) {
    for (var gz = -scanExtent; gz <= scanExtent; gz += spacing) {
      for (var gx = -scanExtent; gx <= scanExtent; gx += spacing) {
        final x = gx + (rng.nextDouble() - 0.5) * spacing * 0.92;
        final z = gz + (rng.nextDouble() - 0.5) * spacing * 0.92;
        final roll = rng.nextDouble();
        final pick = rng.nextDouble();
        final yaw = rng.nextDouble() * math.pi * 2.0;

        if (isBlockedByClearingOrTrail(x, z, maxDirt: 0.14)) continue;
        final y = heightAt(x, z);
        if (y <= minDryY) continue;
        final dune = duneMask(x, z);
        if (dune <= 0.25) continue;
        if (isBlockedByObstacle(x, z, pad: 0.12)) continue;

        final clump = 0.5 +
            0.5 * noise.fbm(x / 18.0 + 0.15, z / 18.0 + 0.65, period: 5, octaves: 2);
        final prob = (dune * 0.85 + 0.15) * (0.45 + 0.65 * clump) * probBoost;
        if (roll > prob) continue;

        final scale = (0.76 + 0.46 * pick) * (0.78 + 0.34 * dune);
        final gold = 0.88 + 0.24 * pick;
        final tint = vm.Vector4(
          1.08 * gold,
          1.00 * gold,
          0.78 * gold,
          1.0,
        );
        final tilt = terrainTilt(x, z, 0.35);
        final spin = vm.Quaternion.axisAngle(vm.Vector3(0, 1, 0), yaw);
        oatCandidates.add((
          vm.Matrix4.compose(
            vm.Vector3(x, y, z),
            tilt * spin,
            vm.Vector3.all(scale),
          ),
          tint,
        ));
      }
    }
  }

  scanOats(oatSpacing, probBoost: 1.0);
  if (oatCandidates.length < 520) {
    scanOats(0.22, probBoost: 1.35);
  }
  final seaOats = _selectUpTo(oatCandidates, oatTarget, rng);

  // ---- 3. Tropical Fern Clusters (~420 tucked tightly around seamAnchors) ----
  const fernTarget = 420;
  final ferns = <(vm.Matrix4, vm.Vector4)>[];

  if (seamAnchors.isNotEmpty) {
    final perAnchor = (fernTarget / seamAnchors.length).ceil().clamp(6, 18);
    for (final anchor in seamAnchors) {
      final ax = anchor.position.x;
      final az = anchor.position.z;
      // Compute anchor inner skirt radius so ferns hug tightly without burying
      // inside a trunk or boulder core.
      final double minR;
      final double maxR;
      switch (anchor.kind) {
        case 'palm':
          minR = 0.36;
          maxR = 1.08;
        case 'rock':
          minR = math.max(0.42, 0.56 * anchor.scale);
          maxR = math.min(1.15, minR + 0.62);
        case 'dock':
          minR = 0.48;
          maxR = 1.15;
        default:
          minR = 0.38;
          maxR = 1.10;
      }

      var placedForAnchor = 0;
      var attempts = 0;
      while (placedForAnchor < perAnchor &&
          attempts < perAnchor * 6 &&
          ferns.length < fernTarget + 40) {
        attempts++;
        final angle = (placedForAnchor / perAnchor) * math.pi * 2.0 +
            (rng.nextDouble() - 0.5) * 0.72;
        final dist = minR + rng.nextDouble() * math.max(0.18, maxR - minR);
        final x = ax + math.cos(angle) * dist;
        final z = az + math.sin(angle) * dist;

        if (isBlockedByClearingOrTrail(x, z, maxDirt: 0.16)) continue;
        final y = heightAt(x, z);
        if (y <= minDryY) continue;

        final scale = 0.68 + rng.nextDouble() * 0.48;
        final shade = 0.78 + rng.nextDouble() * 0.30;
        final tint = vm.Vector4(
          0.90 * shade,
          1.04 * shade,
          0.80 * shade,
          1.0,
        );
        final tilt = terrainTilt(x, z, 0.72);
        final spin = vm.Quaternion.axisAngle(
          vm.Vector3(0, 1, 0),
          rng.nextDouble() * math.pi * 2.0,
        );
        ferns.add((
          vm.Matrix4.compose(
            vm.Vector3(x, y, z),
            tilt * spin,
            vm.Vector3.all(scale),
          ),
          tint,
        ));
        placedForAnchor++;
      }
    }
  }

  final finalFerns = _selectUpTo(ferns, fernTarget, rng);

  // Final hard budget guard (never exceed 2,800 total tufts).
  const maxTotal = 2800;
  final total = turf.length + seaOats.length + finalFerns.length;
  if (total > maxTotal) {
    final excess = total - maxTotal;
    final trimmedTurf = turf.sublist(0, math.max(0, turf.length - excess));
    return RealisticFoliageScatter(
      turf: trimmedTurf,
      seaOats: seaOats,
      ferns: finalFerns,
    );
  }

  return RealisticFoliageScatter(
    turf: turf,
    seaOats: seaOats,
    ferns: finalFerns,
  );
}

List<T> _selectUpTo<T>(List<T> items, int limit, math.Random rng) {
  if (items.length <= limit) return items;
  // Deterministic Fisher-Yates prefix shuffle so subsampling stays spatially uniform.
  final copy = List<T>.of(items);
  for (var i = 0; i < limit; i++) {
    final j = i + rng.nextInt(copy.length - i);
    final tmp = copy[i];
    copy[i] = copy[j];
    copy[j] = tmp;
  }
  return copy.sublist(0, limit);
}

double _wrapAngle(double angle) {
  var a = angle % (2.0 * math.pi);
  if (a > math.pi) a -= 2.0 * math.pi;
  if (a < -math.pi) a += 2.0 * math.pi;
  return a;
}

double _angleDiff(double a, double b) => _wrapAngle(a - b).abs();

double _smoothstep(double edge0, double edge1, double x) {
  final t = ((x - edge0) / (edge1 - edge0)).clamp(0.0, 1.0);
  return t * t * (3.0 - 2.0 * t);
}
