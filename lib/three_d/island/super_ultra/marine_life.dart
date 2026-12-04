/// Shallow-lagoon marine life, coastal wrack & atmospheric micro-life for
/// Super Ultra:
///   * 28 colorful 5-arm 3D starfish resting on the sandy beach & shallow bed
///   * 42 animated tropical reef fish swimming in 4 schools & darting from feet
///   * 48 swaying underwater seagrass/kelp tufts bending with the shallow surge
///   * 18 sculpted coral reef heads anchoring the turquoise lagoon shelf
///   * 36 high-tide beach wrack props (bleached driftwood, fallen coconuts,
///     pearlescent shells & smooth coral pebbles along the dry/wet border)
///   * 14 pooled expanding 3D wading water ripple rings spawned around ankles
///   * 24 pooled ballistic wading splash droplets kicking up when walking in surf
///   * 14 daytime tropical butterflies fluttering over the sunlit lawn
///
/// Built to respect `flutter_scene-performance`:
///   * Each category collapses into ONE `InstancedMesh` draw call, with
///     `cullInstances: false`, `layers = kSuperUltraNoReflectLayer`, static
///     shadows on starfish/coral/wrack, and zero CPU work on idle pools.
library;

import 'dart:math' as math;

import 'package:flutter_scene/scene.dart';
import 'package:gen_ui/three_d/island/super_ultra/island_terrain.dart';
import 'package:vector_math/vector_math.dart' as vm;

/// One starfish resting on the sandy beach or shallow seabed.
class StarfishPlacement {
  const StarfishPlacement({
    required this.position,
    required this.normal,
    required this.yaw,
    required this.scale,
    required this.color,
  });

  final vm.Vector3 position;
  final vm.Vector3 normal;
  final double yaw;
  final double scale;
  final vm.Vector4 color;
}

/// One underwater seagrass tuft swaying gently on the shallow seabed.
class SeagrassPlacement {
  const SeagrassPlacement({
    required this.position,
    required this.yaw,
    required this.scale,
    required this.phase,
    required this.color,
  });

  final vm.Vector3 position;
  final double yaw;
  final double scale;
  final double phase;
  final vm.Vector4 color;
}

/// One static coral reef cluster resting on the shallow shelf.
class CoralHeadPlacement {
  const CoralHeadPlacement({
    required this.position,
    required this.yaw,
    required this.scale,
    required this.color,
  });

  final vm.Vector3 position;
  final double yaw;
  final double scale;
  final vm.Vector4 color;
}

/// One pooled expanding water ring spawned as the character wades in the ocean.
class WadingRippleRing {
  WadingRippleRing();

  final vm.Vector3 origin = vm.Vector3.zero();
  double age = 0.0;
  double lifetime = 1.25;
  double maxRadius = 1.15;
  bool active = false;

  double get progress => lifetime <= 0 ? 1.0 : (age / lifetime).clamp(0.0, 1.0);
  double get currentRadius => 0.16 + progress * maxRadius;
  double get alpha => active ? (1.0 - progress) * (1.0 - progress) * 0.72 : 0.0;
}

/// One animated tropical fish orbiting the shallow shore shelf.
class ShoreFishAgent {
  ShoreFishAgent({
    required this.schoolIndex,
    required this.orbitAngle,
    required this.angularSpeed,
    required this.baseRadiusOffset,
    required this.depthFraction,
    required this.phase,
    required this.scale,
    required this.color,
  });

  final int schoolIndex;
  double orbitAngle;
  final double angularSpeed;
  final double baseRadiusOffset;
  final double depthFraction;
  final double phase;
  final double scale;
  final vm.Vector4 color;

  /// Dynamic radial offset added when darting away from a wading character.
  double scatterOffset = 0.0;

  final vm.Vector3 position = vm.Vector3.zero();
  double yaw = 0.0;
  double pitch = 0.0;
  double wagRoll = 0.0;
}

/// Kind of high-tide beach wrack prop along the dry/wet sand border.
enum BeachWrackKind { driftwood, coconut, seashell, pebble }

/// One static beach wrack item resting along the high-tide line.
class BeachWrackPlacement {
  const BeachWrackPlacement({
    required this.kind,
    required this.position,
    required this.normal,
    required this.yaw,
    required this.scale,
    required this.color,
  });

  final BeachWrackKind kind;
  final vm.Vector3 position;
  final vm.Vector3 normal;
  final double yaw;
  final vm.Vector3 scale;
  final vm.Vector4 color;
}

/// One pooled ballistic splash droplet launched around wading ankles.
class WadingSplashDroplet {
  WadingSplashDroplet();

  final vm.Vector3 position = vm.Vector3.zero();
  final vm.Vector3 velocity = vm.Vector3.zero();
  double age = 0.0;
  double lifetime = 0.45;
  double radius = 0.035;
  bool active = false;

  double get progress => lifetime <= 0 ? 1.0 : (age / lifetime).clamp(0.0, 1.0);
  double get currentScale => active ? radius * (1.0 - 0.65 * progress) : 0.0;
}

/// One daytime tropical butterfly fluttering over the sunlit island lawn.
class DaytimeButterflyAgent {
  DaytimeButterflyAgent({
    required this.centerX,
    required this.centerZ,
    required this.orbitRadius,
    required this.baseHeight,
    required this.speed,
    required this.phase,
    required this.flapSpeed,
    required this.scale,
    required this.color,
  });

  final double centerX;
  final double centerZ;
  final double orbitRadius;
  final double baseHeight;
  final double speed;
  final double phase;
  final double flapSpeed;
  final double scale;
  final vm.Vector4 color;

  final vm.Vector3 position = vm.Vector3.zero();
  double yaw = 0.0;
  double pitch = 0.0;
  double wingFlap = 1.0;
}

/// Pure-CPU placement & animation kernel for seabed starfish, coral heads,
/// swaying seagrass, high-tide beach wrack, swimming shore fish, physical
/// wading ripples + splash droplets, and daytime tropical butterflies.
class MarineLifeSimulation {
  MarineLifeSimulation({
    required this.terrain,
    required this.seaY,
    int starfishCount = 28,
    int fishCount = 42,
    int seagrassCount = 48,
    int coralCount = 18,
    int wrackCount = 36,
    int ripplePoolSize = 14,
    int splashPoolSize = 24,
    int butterflyCount = 14,
    int seed = 73,
  }) : wadingRipples = List<WadingRippleRing>.generate(
         ripplePoolSize,
         (_) => WadingRippleRing(),
       ),
       wadingSplashes = List<WadingSplashDroplet>.generate(
         splashPoolSize,
         (_) => WadingSplashDroplet(),
       ),
       _splashRng = math.Random(seed + 19) {
    final rng = math.Random(seed);
    starfish = _placeStarfish(starfishCount, rng);
    coralHeads = _placeCoralHeads(coralCount, rng);
    seagrass = _placeSeagrass(seagrassCount, rng);
    beachWrack = _placeBeachWrack(wrackCount, rng);
    fish = _spawnFish(fishCount, rng);
    butterflies = _spawnButterflies(butterflyCount, rng);
    step(0.016, playerPosition: vm.Vector3.zero());
  }

  final IslandTerrain terrain;
  final double seaY;

  late final List<StarfishPlacement> starfish;
  late final List<CoralHeadPlacement> coralHeads;
  late final List<SeagrassPlacement> seagrass;
  late final List<BeachWrackPlacement> beachWrack;
  late final List<ShoreFishAgent> fish;
  final List<WadingRippleRing> wadingRipples;
  final List<WadingSplashDroplet> wadingSplashes;
  late final List<DaytimeButterflyAgent> butterflies;

  final math.Random _splashRng;
  double _clock = 0.0;
  double get clock => _clock;

  double _night = 0.0;
  double _weather = 0.0;

  /// Smooth 0..1 daytime visibility for tropical butterflies (hidden at night
  /// or during rain).
  double get butterflyActivity =>
      ((1.0 - (_night / 0.45)).clamp(0.0, 1.0)) *
      ((1.0 - (_weather / 0.35)).clamp(0.0, 1.0));

  void setEnvironment({required double night, required double weather}) {
    _night = night.clamp(0.0, 1.0);
    _weather = weather.clamp(0.0, 1.0);
  }

  double _rippleCooldown = 0.0;
  double _splashCooldown = 0.0;
  int _nextRippleIndex = 0;
  int _nextSplashIndex = 0;
  final vm.Vector3 _lastRipplePlayerPos = vm.Vector3.zero();
  final vm.Vector3 _prevPlayerPos = vm.Vector3.zero();
  bool _hasLastRipplePos = false;
  bool _hasPrevPlayerPos = false;

  static final List<vm.Vector4> _starfishPalette = <vm.Vector4>[
    vm.Vector4(0.95, 0.30, 0.08, 1.0), // Reef tangerine
    vm.Vector4(0.92, 0.14, 0.24, 1.0), // Coral crimson
    vm.Vector4(0.98, 0.54, 0.12, 1.0), // Sunburst ochre
    vm.Vector4(0.88, 0.22, 0.48, 1.0), // Cushion pink
    vm.Vector4(0.16, 0.44, 0.88, 1.0), // Royal blue sea star
    vm.Vector4(0.76, 0.26, 0.72, 1.0), // Reef violet
  ];

  static final List<vm.Vector4> _coralPalette = <vm.Vector4>[
    vm.Vector4(0.86, 0.36, 0.28, 1.0), // Terracotta staghorn
    vm.Vector4(0.82, 0.26, 0.48, 1.0), // Rose brain coral
    vm.Vector4(0.84, 0.62, 0.22, 1.0), // Mustard boulder coral
    vm.Vector4(0.56, 0.34, 0.76, 1.0), // Lavender reef coral
  ];

  static final List<vm.Vector4> _seagrassPalette = <vm.Vector4>[
    vm.Vector4(0.10, 0.44, 0.22, 1.0),
    vm.Vector4(0.16, 0.52, 0.24, 1.0),
    vm.Vector4(0.08, 0.38, 0.26, 1.0),
  ];

  static final List<vm.Vector4> _fishPalette = <vm.Vector4>[
    vm.Vector4(1.00, 0.48, 0.08, 1.0), // Clownfish tangerine
    vm.Vector4(0.12, 0.62, 1.00, 1.0), // Blue tang azure
    vm.Vector4(1.00, 0.88, 0.14, 1.0), // Yellow tang canary
    vm.Vector4(0.98, 0.28, 0.56, 1.0), // Coral anthias pink
    vm.Vector4(0.18, 0.92, 0.66, 1.0), // Emerald chromis
  ];

  static final List<vm.Vector4> _butterflyPalette = <vm.Vector4>[
    vm.Vector4(1.00, 0.52, 0.08, 1.0), // Tropical monarch orange
    vm.Vector4(0.16, 0.66, 1.00, 1.0), // Blue morpho azure
    vm.Vector4(1.00, 0.88, 0.18, 1.0), // Swallowtail gold
    vm.Vector4(0.98, 0.42, 0.72, 1.0), // Orchid pink
    vm.Vector4(0.46, 0.94, 0.48, 1.0), // Malachite lime
  ];

  List<StarfishPlacement> _placeStarfish(int count, math.Random rng) {
    final placed = <StarfishPlacement>[];
    var attempts = 0;
    while (placed.length < count && attempts < count * 12) {
      attempts++;
      final theta = rng.nextDouble() * math.pi * 2.0;
      if (terrain.rockiness(theta) > 0.55) continue;
      final shore = terrain.shorelineRadius(theta);
      final r = shore - 0.45 + rng.nextDouble() * 5.2;
      final x = math.cos(theta) * r;
      final z = math.sin(theta) * r;
      final y = terrain.height(x, z);
      if (y > seaY + 0.24 || y < seaY - 1.75) continue;

      var tooClose = false;
      for (final other in placed) {
        final dx = x - other.position.x;
        final dz = z - other.position.z;
        if (dx * dx + dz * dz < 0.75 * 0.75) {
          tooClose = true;
          break;
        }
      }
      if (tooClose) continue;

      const eps = 0.18;
      final hx = terrain.height(x + eps, z) - terrain.height(x - eps, z);
      final hz = terrain.height(x, z + eps) - terrain.height(x, z - eps);
      final normal = vm.Vector3(-hx, 2.0 * eps, -hz)..normalize();

      placed.add(
        StarfishPlacement(
          position: vm.Vector3(x, y + 0.025, z),
          normal: normal,
          yaw: rng.nextDouble() * math.pi * 2.0,
          scale: 0.20 + rng.nextDouble() * 0.16,
          color: _starfishPalette[placed.length % _starfishPalette.length],
        ),
      );
    }
    return placed;
  }

  List<CoralHeadPlacement> _placeCoralHeads(int count, math.Random rng) {
    final placed = <CoralHeadPlacement>[];
    var attempts = 0;
    while (placed.length < count && attempts < count * 14) {
      attempts++;
      final theta = rng.nextDouble() * math.pi * 2.0;
      final shore = terrain.shorelineRadius(theta);
      final r = shore + 1.6 + rng.nextDouble() * 5.8;
      final x = math.cos(theta) * r;
      final z = math.sin(theta) * r;
      final y = terrain.height(x, z);
      if (y > seaY - 0.35 || y < seaY - 2.35) continue;

      var tooClose = false;
      for (final other in placed) {
        final dx = x - other.position.x;
        final dz = z - other.position.z;
        if (dx * dx + dz * dz < 1.8 * 1.8) {
          tooClose = true;
          break;
        }
      }
      if (tooClose) continue;

      placed.add(
        CoralHeadPlacement(
          position: vm.Vector3(x, y - 0.03, z),
          yaw: rng.nextDouble() * math.pi * 2.0,
          scale: 0.36 + rng.nextDouble() * 0.32,
          color: _coralPalette[placed.length % _coralPalette.length],
        ),
      );
    }
    return placed;
  }

  List<SeagrassPlacement> _placeSeagrass(int count, math.Random rng) {
    final placed = <SeagrassPlacement>[];
    var attempts = 0;
    while (placed.length < count && attempts < count * 10) {
      attempts++;
      final theta = rng.nextDouble() * math.pi * 2.0;
      if (terrain.rockiness(theta) > 0.65) continue;
      final shore = terrain.shorelineRadius(theta);
      final r = shore + 0.9 + rng.nextDouble() * 6.2;
      final x = math.cos(theta) * r;
      final z = math.sin(theta) * r;
      final y = terrain.height(x, z);
      if (y > seaY - 0.25 || y < seaY - 2.4) continue;

      placed.add(
        SeagrassPlacement(
          position: vm.Vector3(x, y - 0.02, z),
          yaw: rng.nextDouble() * math.pi * 2.0,
          scale: 0.42 + rng.nextDouble() * 0.45,
          phase: rng.nextDouble() * math.pi * 2.0,
          color: _seagrassPalette[placed.length % _seagrassPalette.length],
        ),
      );
    }
    return placed;
  }

  List<BeachWrackPlacement> _placeBeachWrack(int count, math.Random rng) {
    final placed = <BeachWrackPlacement>[];
    var attempts = 0;
    while (placed.length < count && attempts < count * 14) {
      attempts++;
      final theta = rng.nextDouble() * math.pi * 2.0;
      if (terrain.rockiness(theta) > 0.50) continue;
      final shore = terrain.shorelineRadius(theta);
      final r = shore - 1.35 + rng.nextDouble() * 1.55;
      final x = math.cos(theta) * r;
      final z = math.sin(theta) * r;
      final y = terrain.height(x, z);
      if (y < seaY + 0.05 || y > seaY + 0.75) continue;

      var tooClose = false;
      for (final other in placed) {
        final dx = x - other.position.x;
        final dz = z - other.position.z;
        if (dx * dx + dz * dz < 0.48 * 0.48) {
          tooClose = true;
          break;
        }
      }
      if (tooClose) continue;

      const eps = 0.18;
      final hx = terrain.height(x + eps, z) - terrain.height(x - eps, z);
      final hz = terrain.height(x, z + eps) - terrain.height(x, z - eps);
      final normal = vm.Vector3(-hx, 2.0 * eps, -hz)..normalize();

      final idx = placed.length;
      final BeachWrackKind kind;
      final vm.Vector3 scale;
      final vm.Vector4 color;
      if (idx % 6 == 0) {
        kind = BeachWrackKind.driftwood;
        scale = vm.Vector3(
          0.62 + rng.nextDouble() * 0.52,
          0.075 + rng.nextDouble() * 0.045,
          0.10 + rng.nextDouble() * 0.055,
        );
        final shade = 0.88 + rng.nextDouble() * 0.22;
        color = vm.Vector4(0.68 * shade, 0.62 * shade, 0.53 * shade, 1.0);
      } else if (idx % 6 == 1) {
        kind = BeachWrackKind.coconut;
        final s = 0.14 + rng.nextDouble() * 0.045;
        scale = vm.Vector3(s * 1.15, s * 0.95, s);
        color = vm.Vector4(0.32, 0.20, 0.10, 1.0);
      } else if (idx % 2 == 0) {
        kind = BeachWrackKind.seashell;
        final s = 0.11 + rng.nextDouble() * 0.06;
        scale = vm.Vector3(s * 1.1, s * 0.36, s);
        color = (idx % 4 == 0)
            ? vm.Vector4(0.95, 0.89, 0.78, 1.0) // Ivory shell
            : vm.Vector4(0.94, 0.76, 0.72, 1.0); // Blush conch
      } else {
        kind = BeachWrackKind.pebble;
        scale = vm.Vector3(
          0.14 + rng.nextDouble() * 0.14,
          0.055 + rng.nextDouble() * 0.04,
          0.11 + rng.nextDouble() * 0.10,
        );
        final g = 0.42 + rng.nextDouble() * 0.22;
        color = vm.Vector4(g * 1.04, g, g * 0.94, 1.0);
      }

      placed.add(
        BeachWrackPlacement(
          kind: kind,
          position: vm.Vector3(x, y + scale.y * 0.38, z),
          normal: normal,
          yaw: rng.nextDouble() * math.pi * 2.0,
          scale: scale,
          color: color,
        ),
      );
    }
    return placed;
  }

  List<DaytimeButterflyAgent> _spawnButterflies(int count, math.Random rng) {
    final agents = <DaytimeButterflyAgent>[];
    for (var i = 0; i < count; i++) {
      final angle = (i / count) * math.pi * 2.0 + rng.nextDouble() * 0.4;
      final dist = 2.0 + rng.nextDouble() * 5.2;
      agents.add(
        DaytimeButterflyAgent(
          centerX: math.cos(angle) * dist,
          centerZ: math.sin(angle) * dist,
          orbitRadius: 0.75 + rng.nextDouble() * 1.25,
          baseHeight: 0.55 + rng.nextDouble() * 1.45,
          speed: 0.55 + rng.nextDouble() * 0.55,
          phase: rng.nextDouble() * math.pi * 2.0,
          flapSpeed: 13.0 + rng.nextDouble() * 7.0,
          scale: 0.11 + rng.nextDouble() * 0.055,
          color: _butterflyPalette[i % _butterflyPalette.length],
        ),
      );
    }
    return agents;
  }

  List<ShoreFishAgent> _spawnFish(int count, math.Random rng) {
    final agents = <ShoreFishAgent>[];
    const schoolCount = 4;
    for (var i = 0; i < count; i++) {
      final school = i % schoolCount;
      final baseAngle = (school / schoolCount) * math.pi * 2.0;
      final dir = school.isEven ? 1.0 : -1.0;
      final angleSpread = (rng.nextDouble() - 0.5) * 0.42;
      final schoolRadiusOffset = 1.85 + school * 0.95;
      agents.add(
        ShoreFishAgent(
          schoolIndex: school,
          orbitAngle: baseAngle + angleSpread,
          angularSpeed: dir * (0.095 + school * 0.015 + rng.nextDouble() * 0.018),
          baseRadiusOffset: schoolRadiusOffset + (rng.nextDouble() - 0.5) * 0.85,
          depthFraction: 0.28 + rng.nextDouble() * 0.48,
          phase: rng.nextDouble() * math.pi * 2.0,
          scale: 0.22 + rng.nextDouble() * 0.14,
          color: _fishPalette[(school + (i ~/ schoolCount)) % _fishPalette.length],
        ),
      );
    }
    return agents;
  }

  /// Advances fish schools, player-scatter reaction, and wading water ripple rings.
  void step(double deltaSeconds, {required vm.Vector3 playerPosition}) {
    final dt = deltaSeconds.clamp(0.0, 0.05);
    _clock += dt;

    final playerNearWater = playerPosition.y <= seaY + 0.55;
    final playerWading = playerPosition.y <= seaY + 0.08;
    final px = playerPosition.x;
    final pz = playerPosition.z;

    // 1. Advance pooled expanding wading water ripples & ballistic spray droplets.
    for (final ring in wadingRipples) {
      if (!ring.active) continue;
      ring.age += dt;
      if (ring.age >= ring.lifetime) {
        ring.active = false;
      }
    }
    for (final drop in wadingSplashes) {
      if (!drop.active) continue;
      drop.age += dt;
      if (drop.age >= drop.lifetime || drop.position.y < seaY - 0.05) {
        drop.active = false;
        continue;
      }
      drop.velocity.y -= 7.8 * dt;
      drop.position.addScaled(drop.velocity, dt);
    }
    _rippleCooldown = math.max(0.0, _rippleCooldown - dt);
    _splashCooldown = math.max(0.0, _splashCooldown - dt);
    final stepMovedSq = _hasPrevPlayerPos
        ? (px - _prevPlayerPos.x) * (px - _prevPlayerPos.x) +
              (pz - _prevPlayerPos.z) * (pz - _prevPlayerPos.z)
        : 0.0;
    _prevPlayerPos.setFrom(playerPosition);
    _hasPrevPlayerPos = true;
    final movedSq = _hasLastRipplePos
        ? (px - _lastRipplePlayerPos.x) * (px - _lastRipplePlayerPos.x) +
              (pz - _lastRipplePlayerPos.z) * (pz - _lastRipplePlayerPos.z)
        : 0.0;
    final movingInWater = playerWading && stepMovedSq > 1e-4;
    if (playerWading && _rippleCooldown <= 0.0) {
      final moving = !_hasLastRipplePos || movedSq > 0.008;
      final ring = wadingRipples[_nextRippleIndex % wadingRipples.length];
      _nextRippleIndex++;
      ring
        ..origin.setValues(px, seaY + 0.025, pz)
        ..age = 0.0
        ..lifetime = moving ? 1.15 : 1.55
        ..maxRadius = moving ? 1.25 : 0.85
        ..active = true;
      _rippleCooldown = moving ? 0.22 : 0.72;
      _lastRipplePlayerPos.setFrom(playerPosition);
      _hasLastRipplePos = true;
    }
    if (movingInWater && _splashCooldown <= 0.0) {
      // Kick up 5 tiny sunlit spray droplets around the character's ankles.
      for (var k = 0; k < 5; k++) {
        final drop = wadingSplashes[_nextSplashIndex % wadingSplashes.length];
        _nextSplashIndex++;
        final a = _splashRng.nextDouble() * math.pi * 2.0;
        final horiz = 0.45 + _splashRng.nextDouble() * 0.95;
        drop
          ..position.setValues(
            px + math.cos(a) * 0.14,
            seaY + 0.05,
            pz + math.sin(a) * 0.14,
          )
          ..velocity.setValues(
            math.cos(a) * horiz,
            1.55 + _splashRng.nextDouble() * 1.15,
            math.sin(a) * horiz,
          )
          ..age = 0.0
          ..lifetime = 0.34 + _splashRng.nextDouble() * 0.22
          ..radius = 0.026 + _splashRng.nextDouble() * 0.020
          ..active = true;
      }
      _splashCooldown = 0.14;
    } else if (playerWading && !_hasLastRipplePos) {
      _lastRipplePlayerPos.setFrom(playerPosition);
      _hasLastRipplePos = true;
    }

    // 1b. Advance daytime tropical butterflies when sunlit & clear.
    final bActivity = butterflyActivity;
    if (bActivity > 0.01) {
      for (final b in butterflies) {
        final t = _clock * b.speed + b.phase;
        final prevX = b.position.x;
        final prevY = b.position.y;
        final prevZ = b.position.z;
        final x = b.centerX + math.cos(t) * b.orbitRadius;
        final z = b.centerZ + math.sin(t * 2.0) * (b.orbitRadius * 0.55);
        final y = b.baseHeight + 0.28 * math.sin(t * 2.7 + b.phase);
        b.position.setValues(x, y, z);
        if (dt > 0.0 && (prevX != 0.0 || prevZ != 0.0)) {
          final vx = x - prevX;
          final vz = z - prevZ;
          final vLen = math.sqrt(vx * vx + vz * vz);
          if (vLen > 1e-4) {
            b.yaw = math.atan2(vx, vz);
            b.pitch = ((y - prevY) / vLen).clamp(-0.45, 0.45);
          }
        }
        b.wingFlap = 0.18 + 0.82 * math.sin(_clock * b.flapSpeed + b.phase).abs();
      }
    }

    // 2. Advance reef fish schools.
    for (final f in fish) {
      f.orbitAngle = (f.orbitAngle + f.angularSpeed * dt) % (math.pi * 2.0);
      final theta = f.orbitAngle;
      final shore = terrain.shorelineRadius(theta);
      final weave = 0.55 * math.sin(_clock * 1.15 + f.phase);

      if (f.scatterOffset > 0.0) {
        f.scatterOffset = math.max(0.0, f.scatterOffset - dt * 0.85);
      }

      var r = shore + f.baseRadiusOffset + weave + f.scatterOffset;
      var x = math.cos(theta) * r;
      var z = math.sin(theta) * r;

      if (playerNearWater) {
        final dx = x - px;
        final dz = z - pz;
        final distSq = dx * dx + dz * dz;
        if (distSq < 2.2 * 2.2) {
          final proximity = 1.0 - math.sqrt(distSq) / 2.2;
          f.scatterOffset = math.min(2.4, f.scatterOffset + proximity * dt * 4.8);
          r = shore + f.baseRadiusOffset + weave + f.scatterOffset;
          x = math.cos(theta) * r;
          z = math.sin(theta) * r;
        }
      }

      final bedY = terrain.height(x, z);
      final minSwimY = math.min(bedY + 0.12, seaY - 0.10);
      final maxSwimY = math.max(minSwimY, seaY - 0.16);
      final waterColumn = math.max(0.0, maxSwimY - minSwimY);
      final bob = 0.045 * math.sin(_clock * 2.4 + f.phase * 1.7);
      final swimY =
          (minSwimY + waterColumn * f.depthFraction + bob).clamp(minSwimY, maxSwimY);

      final prevX = f.position.x;
      final prevY = f.position.y;
      final prevZ = f.position.z;
      f.position.setValues(x, swimY, z);

      final sign = f.angularSpeed >= 0 ? 1.0 : -1.0;
      var headingX = -math.sin(theta) * sign;
      var headingZ = math.cos(theta) * sign;
      if (dt > 0.0 && (prevX != 0.0 || prevZ != 0.0)) {
        final vx = x - prevX;
        final vz = z - prevZ;
        final vLen = math.sqrt(vx * vx + vz * vz);
        if (vLen > 1e-4) {
          headingX = vx / vLen;
          headingZ = vz / vLen;
          f.pitch = ((swimY - prevY) / vLen).clamp(-0.35, 0.35);
        }
      }
      final tailWag = 0.14 * math.sin(_clock * 9.5 + f.phase);
      f.yaw = math.atan2(headingX, headingZ) + tailWag;
      f.wagRoll = 0.18 * math.sin(_clock * 9.5 + f.phase + 0.8);
    }
  }
}

/// GPU rig mounting starfish, coral heads, swaying seagrass, swimming reef
/// fish, and physical wading ripple rings inside `SuperUltraRig`.
class MarineLifeRig {
  MarineLifeRig({
    required IslandTerrain terrain,
    required double seaY,
    required this.playerPosition,
    required int layerMask,
  }) : simulation = MarineLifeSimulation(terrain: terrain, seaY: seaY),
       root = Node(name: 'su_marine_life') {
    // 1. Static 3D seabed starfish (1 draw, static shadow)
    final starfishMaterial = PhysicallyBasedMaterial()
      ..baseColorFactor = vm.Vector4(1.0, 1.0, 1.0, 1.0)
      ..roughnessFactor = 0.72
      ..metallicFactor = 0.0
      ..emissiveFactor = vm.Vector4(0.08, 0.05, 0.04, 1.0);

    final starfishBatch = InstancedMesh(
      geometry: buildStarfishGeometry(),
      material: starfishMaterial,
      cullInstances: false,
    );
    for (final s in simulation.starfish) {
      final tilt = _alignUpTo(s.normal);
      final spin = vm.Quaternion.axisAngle(vm.Vector3(0, 1, 0), s.yaw);
      starfishBatch.addInstance(
        vm.Matrix4.compose(s.position, tilt * spin, vm.Vector3.all(s.scale)),
        color: s.color,
      );
    }
    starfishNode = Node(name: 'su_starfish')
      ..shadowStatic = true
      ..layers = layerMask
      ..addComponent(InstancedMeshComponent(starfishBatch));

    // 2. Static sculpted coral reef heads (1 draw, static shadow)
    final coralMaterial = PhysicallyBasedMaterial()
      ..baseColorFactor = vm.Vector4(1.0, 1.0, 1.0, 1.0)
      ..roughnessFactor = 0.82
      ..metallicFactor = 0.0
      ..emissiveFactor = vm.Vector4(0.05, 0.03, 0.03, 1.0);

    final coralBatch = InstancedMesh(
      geometry: buildCoralHeadGeometry(),
      material: coralMaterial,
      cullInstances: false,
    );
    for (final c in simulation.coralHeads) {
      coralBatch.addInstance(
        vm.Matrix4.compose(
          c.position,
          vm.Quaternion.axisAngle(vm.Vector3(0, 1, 0), c.yaw),
          vm.Vector3.all(c.scale),
        ),
        color: c.color,
      );
    }
    coralNode = Node(name: 'su_coral_heads')
      ..shadowStatic = true
      ..layers = layerMask
      ..addComponent(InstancedMeshComponent(coralBatch));

    // 3. Swaying underwater seagrass tufts (1 draw, no shadows)
    final seagrassMaterial = PhysicallyBasedMaterial()
      ..baseColorFactor = vm.Vector4(1.0, 1.0, 1.0, 1.0)
      ..roughnessFactor = 0.68
      ..metallicFactor = 0.0
      ..emissiveFactor = vm.Vector4(0.03, 0.09, 0.05, 1.0);

    _seagrassBatch = InstancedMesh(
      geometry: buildSeagrassTuftGeometry(),
      material: seagrassMaterial,
      cullInstances: false,
    );
    for (final g in simulation.seagrass) {
      final mat = vm.Matrix4.identity();
      _writeSeagrassMatrix(mat, g, 0.0);
      _seagrassBatch.addInstance(mat, color: g.color);
    }
    seagrassNode = Node(name: 'su_seagrass')
      ..shadowCastingMode = ShadowCastingMode.off
      ..layers = layerMask
      ..addComponent(InstancedMeshComponent(_seagrassBatch));

    // 4. Animated tropical reef fish (1 draw, no shadows)
    final fishMaterial = PhysicallyBasedMaterial()
      ..baseColorFactor = vm.Vector4(1.0, 1.0, 1.0, 1.0)
      ..roughnessFactor = 0.32
      ..metallicFactor = 0.10
      ..emissiveFactor = vm.Vector4(0.14, 0.16, 0.18, 1.0);

    _fishBatch = InstancedMesh(
      geometry: buildTropicalFishGeometry(),
      material: fishMaterial,
      cullInstances: false,
    );
    for (final f in simulation.fish) {
      final mat = vm.Matrix4.identity();
      _writeFishMatrix(mat, f);
      _fishBatch.addInstance(mat, color: f.color);
    }
    fishNode = Node(name: 'su_shore_fish')
      ..shadowCastingMode = ShadowCastingMode.off
      ..layers = layerMask
      ..addComponent(InstancedMeshComponent(_fishBatch));

    // 5. Pooled expanding 3D wading water ripple rings (1 draw, alpha blend)
    final rippleMaterial = UnlitMaterial()
      ..alphaMode = AlphaMode.blend
      ..baseColorFactor = vm.Vector4(0.95, 0.99, 1.0, 1.0);
    _rippleBatch = InstancedMesh(
      geometry: buildRippleRingGeometry(),
      material: rippleMaterial,
      cullInstances: false,
    );
    for (var i = 0; i < simulation.wadingRipples.length; i++) {
      _rippleBatch.addInstance(_hiddenTransform, color: vm.Vector4.zero());
    }
    wadingRippleNode = Node(name: 'su_wading_ripples')
      ..shadowCastingMode = ShadowCastingMode.off
      ..frustumCulled = false
      ..layers = layerMask
      ..addComponent(InstancedMeshComponent(_rippleBatch));

    // 6. High-tide beach wrack line (driftwood, coconuts, shells, pebbles — 1 static draw)
    final wrackMaterial = PhysicallyBasedMaterial()
      ..baseColorFactor = vm.Vector4(1.0, 1.0, 1.0, 1.0)
      ..roughnessFactor = 0.78
      ..metallicFactor = 0.0;
    final wrackBatch = InstancedMesh(
      geometry: buildBeachWrackGeometry(),
      material: wrackMaterial,
      cullInstances: false,
    );
    for (final w in simulation.beachWrack) {
      final tilt = _alignUpTo(w.normal);
      final spin = vm.Quaternion.axisAngle(vm.Vector3(0, 1, 0), w.yaw);
      wrackBatch.addInstance(
        vm.Matrix4.compose(w.position, tilt * spin, w.scale),
        color: w.color,
      );
    }
    beachWrackNode = Node(name: 'su_beach_wrack')
      ..shadowStatic = true
      ..layers = layerMask
      ..addComponent(InstancedMeshComponent(wrackBatch));

    // 7. Pooled ballistic wading splash droplets (1 draw, no shadows)
    final splashMaterial = UnlitMaterial()
      ..baseColorFactor = vm.Vector4(0.92, 0.98, 1.0, 1.0);
    _splashBatch = InstancedMesh(
      geometry: buildSplashDropletGeometry(),
      material: splashMaterial,
      cullInstances: false,
    );
    for (var i = 0; i < simulation.wadingSplashes.length; i++) {
      _splashBatch.addInstance(_hiddenTransform);
    }
    wadingSplashNode = Node(name: 'su_wading_splashes')
      ..shadowCastingMode = ShadowCastingMode.off
      ..frustumCulled = false
      ..layers = layerMask
      ..addComponent(InstancedMeshComponent(_splashBatch));

    // 8. Daytime tropical butterflies fluttering over the lawn (1 draw, no shadows)
    final butterflyMaterial = UnlitMaterial()
      ..baseColorFactor = vm.Vector4(1.0, 1.0, 1.0, 1.0);
    _butterflyBatch = InstancedMesh(
      geometry: buildButterflyGeometry(),
      material: butterflyMaterial,
      cullInstances: false,
    );
    for (final b in simulation.butterflies) {
      final mat = vm.Matrix4.identity();
      _writeButterflyMatrix(mat, b, 1.0);
      _butterflyBatch.addInstance(mat, color: b.color);
    }
    butterflyNode = Node(name: 'su_butterflies')
      ..shadowCastingMode = ShadowCastingMode.off
      ..frustumCulled = false
      ..layers = layerMask
      ..addComponent(InstancedMeshComponent(_butterflyBatch));

    root
      ..add(starfishNode)
      ..add(coralNode)
      ..add(seagrassNode)
      ..add(beachWrackNode)
      ..add(fishNode)
      ..add(wadingRippleNode)
      ..add(wadingSplashNode)
      ..add(butterflyNode);
  }

  static final vm.Matrix4 _hiddenTransform = vm.Matrix4.diagonal3Values(0, 0, 0);
  static final vm.Quaternion _identityQuat = vm.Quaternion.identity();

  final MarineLifeSimulation simulation;
  final vm.Vector3 Function() playerPosition;
  final Node root;
  late final Node starfishNode;
  late final Node coralNode;
  late final Node seagrassNode;
  late final Node beachWrackNode;
  late final Node fishNode;
  late final Node wadingRippleNode;
  late final Node wadingSplashNode;
  late final Node butterflyNode;
  late final InstancedMesh _seagrassBatch;
  late final InstancedMesh _fishBatch;
  late final InstancedMesh _rippleBatch;
  late final InstancedMesh _splashBatch;
  late final InstancedMesh _butterflyBatch;

  final vm.Quaternion _tmpQuat = vm.Quaternion.identity();
  final vm.Vector3 _tmpScale = vm.Vector3.zero();
  final vm.Vector4 _tmpColor = vm.Vector4.zero();
  int _seagrassFrameSkip = 0;

  void setEnvironment({required double night, required double weather}) {
    simulation.setEnvironment(night: night, weather: weather);
  }

  void tick(double deltaSeconds) {
    simulation.step(deltaSeconds, playerPosition: playerPosition());
    final agents = simulation.fish;
    _fishBatch.updateInstanceTransforms(
      (transforms) {
        final count = math.min(transforms.length, agents.length);
        for (var i = 0; i < count; i++) {
          _writeFishMatrix(transforms[i], agents[i]);
        }
      },
      recomputeWinding: false,
    );

    // Update gentle seagrass sway every other frame (~30 Hz) to save UI time.
    if ((_seagrassFrameSkip++ & 1) == 0) {
      final t = simulation.clock;
      final tufts = simulation.seagrass;
      _seagrassBatch.updateInstanceTransforms(
        (transforms) {
          final count = math.min(transforms.length, tufts.length);
          for (var i = 0; i < count; i++) {
            _writeSeagrassMatrix(transforms[i], tufts[i], t);
          }
        },
        recomputeWinding: false,
      );
    }

    // Update pooled expanding wading ripple rings only when active.
    final ripples = simulation.wadingRipples;
    var anyActive = false;
    for (final r in ripples) {
      if (r.active) {
        anyActive = true;
        break;
      }
    }
    if (anyActive || _hadActiveRipples) {
      _hadActiveRipples = anyActive;
      for (var i = 0; i < ripples.length; i++) {
        final r = ripples[i];
        if (!r.active) {
          _rippleBatch.setInstanceTransform(i, _hiddenTransform);
          _tmpColor.setValues(0, 0, 0, 0);
          _rippleBatch.setInstanceColor(i, _tmpColor);
        } else {
          final rad = r.currentRadius;
          _tmpScale.setValues(rad, 1.0, rad);
          final m = vm.Matrix4.compose(r.origin, _identityQuat, _tmpScale);
          _rippleBatch.setInstanceTransform(i, m);
          _tmpColor.setValues(0.92, 0.98, 1.0, r.alpha);
          _rippleBatch.setInstanceColor(i, _tmpColor);
        }
      }
    }

    // Update pooled ballistic wading splash droplets only when active.
    final splashes = simulation.wadingSplashes;
    var anySplash = false;
    for (final s in splashes) {
      if (s.active) {
        anySplash = true;
        break;
      }
    }
    if (anySplash || _hadActiveSplashes) {
      _hadActiveSplashes = anySplash;
      _splashBatch.updateInstanceTransforms(
        (transforms) {
          final count = math.min(transforms.length, splashes.length);
          for (var i = 0; i < count; i++) {
            final s = splashes[i];
            if (!s.active) {
              transforms[i].setFrom(_hiddenTransform);
            } else {
              final sc = s.currentScale;
              _tmpScale.setValues(sc, sc * 1.35, sc);
              transforms[i].setFromTranslationRotationScale(
                s.position,
                _identityQuat,
                _tmpScale,
              );
            }
          }
        },
        recomputeWinding: false,
      );
    }

    // Update daytime tropical butterflies (hidden with 0 CPU work at night/rain).
    final bActivity = simulation.butterflyActivity;
    final showButterflies = bActivity > 0.01;
    butterflyNode.visible = showButterflies;
    if (showButterflies) {
      final list = simulation.butterflies;
      _butterflyBatch.updateInstanceTransforms(
        (transforms) {
          final count = math.min(transforms.length, list.length);
          for (var i = 0; i < count; i++) {
            _writeButterflyMatrix(transforms[i], list[i], bActivity);
          }
        },
        recomputeWinding: false,
      );
    }
  }

  bool _hadActiveRipples = false;
  bool _hadActiveSplashes = false;

  void _writeButterflyMatrix(
    vm.Matrix4 out,
    DaytimeButterflyAgent b,
    double activity,
  ) {
    _tmpQuat.setEuler(b.yaw, -b.pitch, 0.0);
    final s = b.scale * activity;
    _tmpScale.setValues(s * b.wingFlap, s, s);
    out.setFromTranslationRotationScale(b.position, _tmpQuat, _tmpScale);
  }

  void _writeFishMatrix(vm.Matrix4 out, ShoreFishAgent f) {
    _tmpQuat.setEuler(f.yaw, -f.pitch, f.wagRoll);
    _tmpScale.setValues(f.scale, f.scale, f.scale);
    out.setFromTranslationRotationScale(f.position, _tmpQuat, _tmpScale);
  }

  void _writeSeagrassMatrix(vm.Matrix4 out, SeagrassPlacement g, double t) {
    final swayX = 0.22 * math.sin(t * 1.45 + g.phase);
    final swayZ = 0.16 * math.cos(t * 1.15 + g.phase * 1.3);
    _tmpQuat.setEuler(g.yaw, swayX, swayZ);
    _tmpScale.setValues(g.scale, g.scale, g.scale);
    out.setFromTranslationRotationScale(g.position, _tmpQuat, _tmpScale);
  }

  static vm.Quaternion _alignUpTo(vm.Vector3 normal) {
    final up = vm.Vector3(0, 1, 0);
    final dot = up.dot(normal).clamp(-1.0, 1.0);
    if (dot > 0.9995) return vm.Quaternion.identity();
    if (dot < -0.9995) {
      return vm.Quaternion.axisAngle(vm.Vector3(1, 0, 0), math.pi);
    }
    final axis = up.cross(normal)..normalize();
    return vm.Quaternion.axisAngle(axis, math.acos(dot));
  }
}

/// Builds a 5-armed 3D reef starfish mesh centred at the origin, lying flat on
/// the XZ plane (`+Y` up, radius ~1.0).
MeshGeometry buildStarfishGeometry() {
  final builder = GeometryBuilder(deduplicate: false);
  const arms = 5;
  const outerR = 1.0;
  const innerR = 0.34;
  const centerTopY = 0.22;
  const armMidY = 0.14;
  const tipY = 0.04;
  const baseY = 0.0;

  void addTri(vm.Vector3 a, vm.Vector3 b, vm.Vector3 c) {
    final n = (b - a).cross(c - a);
    if (n.length2 > 1e-10) {
      n.normalize();
    } else {
      n.setValues(0, 1, 0);
    }
    builder.normal(n);
    final ia = builder.addVertex(a);
    final ib = builder.addVertex(b);
    final ic = builder.addVertex(c);
    builder.addTriangle(ia, ib, ic);
  }

  final topCenter = vm.Vector3(0, centerTopY, 0);
  final botCenter = vm.Vector3(0, baseY, 0);

  for (var i = 0; i < arms; i++) {
    final aTip = (i / arms) * math.pi * 2.0;
    final aPrev = ((i - 0.5) / arms) * math.pi * 2.0;
    final aNext = ((i + 0.5) / arms) * math.pi * 2.0;

    final prevIn = vm.Vector3(
      math.cos(aPrev) * innerR,
      armMidY * 0.72,
      math.sin(aPrev) * innerR,
    );
    final nextIn = vm.Vector3(
      math.cos(aNext) * innerR,
      armMidY * 0.72,
      math.sin(aNext) * innerR,
    );
    final midRidge = vm.Vector3(
      math.cos(aTip) * (outerR * 0.54),
      armMidY,
      math.sin(aTip) * (outerR * 0.54),
    );
    final tip = vm.Vector3(
      math.cos(aTip) * outerR,
      tipY,
      math.sin(aTip) * outerR,
    );
    final prevBase = vm.Vector3(prevIn.x, baseY, prevIn.z);
    final nextBase = vm.Vector3(nextIn.x, baseY, nextIn.z);

    addTri(topCenter, prevIn, midRidge);
    addTri(topCenter, midRidge, nextIn);
    addTri(midRidge, prevIn, tip);
    addTri(midRidge, tip, nextIn);

    addTri(prevIn, prevBase, tip);
    addTri(nextBase, nextIn, tip);
    addTri(botCenter, nextBase, prevBase);
  }
  return builder.build();
}

/// Builds a compact multi-lobe reef coral cluster (3 organic domed branches).
MeshGeometry buildCoralHeadGeometry() {
  final builder = GeometryBuilder(deduplicate: false);
  const lobes = <(double, double, double, double)>[
    (0.0, 0.0, 0.44, 0.58),
    (0.32, 0.14, 0.30, 0.42),
    (-0.28, 0.22, 0.28, 0.38),
    (0.05, -0.30, 0.26, 0.34),
  ];

  void addTri(vm.Vector3 a, vm.Vector3 b, vm.Vector3 c) {
    final n = (b - a).cross(c - a);
    if (n.length2 > 1e-10) {
      n.normalize();
    } else {
      n.setValues(0, 1, 0);
    }
    builder.normal(n);
    final ia = builder.addVertex(a);
    final ib = builder.addVertex(b);
    final ic = builder.addVertex(c);
    builder.addTriangle(ia, ib, ic);
  }

  for (final (ox, oz, rad, h) in lobes) {
    const segs = 7;
    final top = vm.Vector3(ox, h, oz);
    for (var i = 0; i < segs; i++) {
      final a0 = (i / segs) * math.pi * 2.0;
      final a1 = ((i + 1) / segs) * math.pi * 2.0;
      final b0 = vm.Vector3(ox + math.cos(a0) * rad * 0.72, 0.0, oz + math.sin(a0) * rad * 0.72);
      final b1 = vm.Vector3(ox + math.cos(a1) * rad * 0.72, 0.0, oz + math.sin(a1) * rad * 0.72);
      final m0 = vm.Vector3(ox + math.cos(a0) * rad, h * 0.58, oz + math.sin(a0) * rad);
      final m1 = vm.Vector3(ox + math.cos(a1) * rad, h * 0.58, oz + math.sin(a1) * rad);
      addTri(b0, b1, m1);
      addTri(b0, m1, m0);
      addTri(m0, m1, top);
    }
  }
  return builder.build();
}

/// Builds a lush 4-blade curved underwater seagrass/kelp tuft.
MeshGeometry buildSeagrassTuftGeometry() {
  final builder = GeometryBuilder(deduplicate: false);
  const blades = 4;
  for (var i = 0; i < blades; i++) {
    final angle = (i / blades) * math.pi * 2.0 + 0.35;
    final out = vm.Vector3(math.cos(angle), 0, math.sin(angle));
    final side = vm.Vector3(-math.sin(angle), 0, math.cos(angle));
    final height = 0.72 + (i % 2) * 0.24;
    final lean = 0.22 + (i % 3) * 0.08;
    const width = 0.11;
    final normal = (vm.Vector3(0, 1, 0) * 0.7 + out * 0.45)..normalize();
    builder.normal(normal);

    final bL = -side * (width * 0.5);
    final bR = side * (width * 0.5);
    final mC = out * (lean * 0.45) + vm.Vector3(0, height * 0.55, 0);
    final mL = mC - side * (width * 0.36);
    final mR = mC + side * (width * 0.36);
    final tip = out * lean + vm.Vector3(0, height, 0);

    final ia = builder.addVertex(bL);
    final ib = builder.addVertex(bR);
    final ic = builder.addVertex(mR);
    final id = builder.addVertex(mL);
    final ie = builder.addVertex(tip);
    builder
      ..addTriangle(ia, ib, ic)
      ..addTriangle(ia, ic, id)
      ..addTriangle(id, ic, ie)
      // Backface so underwater blades read cleanly from every orbit angle.
      ..addTriangle(ia, ic, ib)
      ..addTriangle(ia, id, ic)
      ..addTriangle(id, ie, ic);
  }
  return builder.build();
}

/// Builds a thin flat annulus ring (`r ∈ [0.82, 1.0]`) on the XZ plane for
/// expanding physical wading water ripples.
MeshGeometry buildRippleRingGeometry({int segments = 24}) {
  final builder = GeometryBuilder(deduplicate: false);
  builder.normal(vm.Vector3(0, 1, 0));
  const innerR = 0.80;
  const outerR = 1.00;
  for (var i = 0; i < segments; i++) {
    final a0 = (i / segments) * math.pi * 2.0;
    final a1 = ((i + 1) / segments) * math.pi * 2.0;
    final in0 = vm.Vector3(math.cos(a0) * innerR, 0.0, math.sin(a0) * innerR);
    final out0 = vm.Vector3(math.cos(a0) * outerR, 0.0, math.sin(a0) * outerR);
    final in1 = vm.Vector3(math.cos(a1) * innerR, 0.0, math.sin(a1) * innerR);
    final out1 = vm.Vector3(math.cos(a1) * outerR, 0.0, math.sin(a1) * outerR);
    final i0 = builder.addVertex(in0);
    final o0 = builder.addVertex(out0);
    final i1 = builder.addVertex(in1);
    final o1 = builder.addVertex(out1);
    builder
      ..addTriangle(i0, o0, o1)
      ..addTriangle(i0, o1, i1);
  }
  return builder.build();
}

/// Builds a sleek 3D tropical reef fish facing `+Z` (length ~1.4, height ~0.55)
/// with a dorsal crest and forked tail fin.
MeshGeometry buildTropicalFishGeometry() {
  final builder = GeometryBuilder(deduplicate: false);

  void addTri(vm.Vector3 a, vm.Vector3 b, vm.Vector3 c) {
    final n = (b - a).cross(c - a);
    if (n.length2 > 1e-10) {
      n.normalize();
    } else {
      n.setValues(0, 1, 0);
    }
    builder.normal(n);
    final ia = builder.addVertex(a);
    final ib = builder.addVertex(b);
    final ic = builder.addVertex(c);
    builder.addTriangle(ia, ib, ic);
  }

  final nose = vm.Vector3(0.0, 0.0, 0.72);
  final topMid = vm.Vector3(0.0, 0.26, 0.08);
  final botMid = vm.Vector3(0.0, -0.22, 0.08);
  final leftMid = vm.Vector3(-0.18, 0.02, 0.12);
  final rightMid = vm.Vector3(0.18, 0.02, 0.12);
  final tailRoot = vm.Vector3(0.0, 0.0, -0.48);

  addTri(nose, leftMid, topMid);
  addTri(nose, topMid, rightMid);
  addTri(nose, botMid, leftMid);
  addTri(nose, rightMid, botMid);

  addTri(tailRoot, topMid, leftMid);
  addTri(tailRoot, rightMid, topMid);
  addTri(tailRoot, leftMid, botMid);
  addTri(tailRoot, botMid, rightMid);

  final dorsalTip = vm.Vector3(0.0, 0.42, -0.18);
  final dorsalRear = vm.Vector3(0.0, 0.10, -0.34);
  addTri(topMid, dorsalTip, dorsalRear);
  addTri(topMid, dorsalRear, dorsalTip);

  final tailTop = vm.Vector3(0.0, 0.28, -0.84);
  final tailNotch = vm.Vector3(0.0, 0.0, -0.68);
  final tailBot = vm.Vector3(0.0, -0.26, -0.84);
  addTri(tailRoot, tailTop, tailNotch);
  addTri(tailRoot, tailNotch, tailTop);
  addTri(tailRoot, tailNotch, tailBot);
  addTri(tailRoot, tailBot, tailNotch);

  return builder.build();
}

/// Builds a smooth organic rounded pebble/oval geometry (`radius ~1.0`) scaled
/// non-uniformly per instance into driftwood logs, coconuts, shells & pebbles.
MeshGeometry buildBeachWrackGeometry() {
  final builder = GeometryBuilder(deduplicate: false);
  void addTri(vm.Vector3 a, vm.Vector3 b, vm.Vector3 c) {
    final n = (b - a).cross(c - a);
    if (n.length2 > 1e-10) {
      n.normalize();
    } else {
      n.setValues(0, 1, 0);
    }
    builder.normal(n);
    final ia = builder.addVertex(a);
    final ib = builder.addVertex(b);
    final ic = builder.addVertex(c);
    builder.addTriangle(ia, ib, ic);
  }

  const segs = 8;
  final top = vm.Vector3(0, 0.72, 0);
  final bot = vm.Vector3(0, -0.42, 0);
  for (var i = 0; i < segs; i++) {
    final a0 = (i / segs) * math.pi * 2.0;
    final a1 = ((i + 1) / segs) * math.pi * 2.0;
    final p0 = vm.Vector3(math.cos(a0), 0.05, math.sin(a0));
    final p1 = vm.Vector3(math.cos(a1), 0.05, math.sin(a1));
    addTri(p0, p1, top);
    addTri(p1, p0, bot);
  }
  return builder.build();
}

/// Builds a tiny glossy octahedron splash droplet (`radius ~1.0`).
MeshGeometry buildSplashDropletGeometry() {
  final builder = GeometryBuilder(deduplicate: false);
  final top = vm.Vector3(0, 1.0, 0);
  final bot = vm.Vector3(0, -0.8, 0);
  final ring = <vm.Vector3>[
    vm.Vector3(1, 0, 0),
    vm.Vector3(0, 0, 1),
    vm.Vector3(-1, 0, 0),
    vm.Vector3(0, 0, -1),
  ];
  for (var i = 0; i < 4; i++) {
    final a = ring[i];
    final b = ring[(i + 1) % 4];
    builder.normal((a + b + top)..normalize());
    final ia = builder.addVertex(a);
    final ib = builder.addVertex(b);
    final it = builder.addVertex(top);
    builder.addTriangle(ia, ib, it);
    builder.normal((a + b + bot)..normalize());
    final ia2 = builder.addVertex(a);
    final ib2 = builder.addVertex(b);
    final ibot = builder.addVertex(bot);
    builder.addTriangle(ib2, ia2, ibot);
  }
  return builder.build();
}

/// Builds a crisp 2-wing tropical butterfly silhouette facing `+Z`.
MeshGeometry buildButterflyGeometry() {
  final builder = GeometryBuilder(deduplicate: false);
  void addDoubleSided(vm.Vector3 a, vm.Vector3 b, vm.Vector3 c) {
    final n = (b - a).cross(c - a);
    if (n.length2 > 1e-10) {
      n.normalize();
    } else {
      n.setValues(0, 1, 0);
    }
    builder.normal(n);
    final ia = builder.addVertex(a);
    final ib = builder.addVertex(b);
    final ic = builder.addVertex(c);
    builder.addTriangle(ia, ib, ic);
    builder.normal(-n);
    final ia2 = builder.addVertex(a);
    final ib2 = builder.addVertex(b);
    final ic2 = builder.addVertex(c);
    builder.addTriangle(ia2, ic2, ib2);
  }

  final head = vm.Vector3(0.0, 0.0, 0.55);
  final tail = vm.Vector3(0.0, 0.0, -0.55);
  final mid = vm.Vector3(0.0, -0.04, 0.0);
  final lFore = vm.Vector3(-1.05, 0.34, 0.48);
  final lHind = vm.Vector3(-0.78, 0.22, -0.62);
  final rFore = vm.Vector3(1.05, 0.34, 0.48);
  final rHind = vm.Vector3(0.78, 0.22, -0.62);

  addDoubleSided(head, lFore, mid);
  addDoubleSided(mid, lHind, tail);
  addDoubleSided(head, mid, rFore);
  addDoubleSided(mid, tail, rHind);
  return builder.build();
}
