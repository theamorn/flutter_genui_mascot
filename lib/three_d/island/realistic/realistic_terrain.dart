/// Sculpted coastal heightfield for Super Ultra Realistic mode.
///
/// Extends [IslandTerrain] so existing Super Ultra systems
/// ([ShorePersistenceField], [MarineLifeSimulation], [RainCollider], etc.)
/// accept it seamlessly while breaking the flat circular disc into:
///   * a gently graded inner campfire & GenUI clearing (`r <= 3.6 m`),
///   * a sheltered crescent sandy cove along the sunward arc (`+30°`),
///   * wind-sculpted coastal sand dunes (`+0.15..+0.55 m`) rimming `r = 6.5..10.5 m`,
///   * a raised volcanic/limestone rocky headland bluff (`+0.85..+1.55 m`)
///     opposite the cove (`-135°`), and
///   * an extended ocean disc (`r = 480 m`) reaching past distant horizon islands.
///
/// Pure Dart + [MeshData]; no GPU calls, so isolate builders and unit tests run
/// headlessly.
library;

import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter_scene/scene.dart' show MeshData;
import 'package:gen_ui/three_d/island/super_ultra/island_terrain.dart';
import 'package:gen_ui/three_d/island/super_ultra/procedural_textures.dart'
    show TileableNoise;
import 'package:gen_ui/three_d/island/super_ultra/rain_collision.dart'
    show RainHeightGrid;

/// Sunward azimuth (+30°) of the sheltered crescent sandy cove and beach pier.
const double kRealisticCoveAngle = 0.52;

/// Opposite azimuth (-135°) of the raised volcanic/limestone headland bluff.
const double kRealisticBluffAngle = -2.35;

/// Outer radius of the Realistic ocean mesh so the sea extends cleanly past
/// distant horizon archipelago islands (`r = 160..360 m`).
const double kRealisticOceanOuterRadius = 480.0;

/// Radius of the gently graded inner clearing for the campfire, cloth banner,
/// and growing savings treasure pile.
const double kRealisticClearingRadius = 3.6;

class RealisticIslandTerrain extends IslandTerrain {
  RealisticIslandTerrain({
    super.seed = 5,
    super.seaLevel = -1.35,
    super.flatRadius = 10.0,
  }) : _realisticNoise = TileableNoise(seed + 19);

  final TileableNoise _realisticNoise;

  double _angleDiff(double a, double b) =>
      math.atan2(math.sin(a - b), math.cos(a - b)).abs();

  /// Broad envelope (`0..1`) around the sunward sandy cove.
  double _coveWeight(double theta) =>
      1.0 - _smoothstep(0.20, 0.90, _angleDiff(theta, kRealisticCoveAngle));

  /// Tighter central bay mouth (`0..1`) where the beach sweeps gently inland.
  double _coveMouthWeight(double theta) =>
      1.0 - _smoothstep(0.14, 0.55, _angleDiff(theta, kRealisticCoveAngle));

  /// Broad envelope (`0..1`) around the opposite volcanic headland bluff.
  double _bluffWeight(double theta) =>
      1.0 - _smoothstep(0.16, 0.88, _angleDiff(theta, kRealisticBluffAngle));

  /// Smooth periodic coastal variation (`roughly -1.1..+1.1`).
  double _coastNoise(double theta) {
    final u = (theta / (2.0 * math.pi)) % 1.0;
    return _realisticNoise.fbm(u, 0.37, period: 5, octaves: 3) * 1.4;
  }

  /// Distance from island origin to the exact `seaLevel` waterline at [theta].
  @override
  double shorelineRadius(double theta) {
    final cove = _coveWeight(theta);
    final coveMouth = _coveMouthWeight(theta);
    final coveArms = (cove - coveMouth).clamp(0.0, 1.0);
    final bluff = _bluffWeight(theta);
    final raw =
        12.6 +
        1.05 * _coastNoise(theta) -
        1.10 * coveMouth +
        0.70 * coveArms +
        1.55 * bluff;
    return raw.clamp(11.2, 15.2);
  }

  /// 0 for a soft sandy beach, 1 for a weathered rocky headland.
  @override
  double rockiness(double theta) {
    final base = _smoothstep(0.32, 0.72, _coastNoise(theta)) * 0.55;
    final bluff = _bluffWeight(theta);
    final withBluff = math.max(base, 0.96 * bluff);
    final coveSuppress = 1.0 - _smoothstep(0.05, 0.42, _coveWeight(theta));
    // Keep the trail's coastal exit mostly sandy too.
    final trailExit = 1.0 - _smoothstep(0.15, 0.45, _angleDiff(theta, -0.92));
    return (withBluff * coveSuppress * (1.0 - 0.65 * trailExit)).clamp(
      0.0,
      1.0,
    );
  }

  /// 0..1 worn dirt along the campfire clearing and beach footpath.
  @override
  double dirtMask(double x, double z) => super.dirtMask(x, z);

  /// 0..1 coastal dune crest mask rimming `r = 6.5..10.5 m` away from the
  /// inner clearing, worn trail, sandy cove mouth, and rocky headland bluff.
  double duneMask(double x, double z) {
    final r = math.sqrt(x * x + z * z);
    if (r <= kRealisticClearingRadius) {
      return 0.0;
    }
    final theta = math.atan2(z, x);
    final shore = shorelineRadius(theta);
    final radial =
        _smoothstep(5.0, 7.1, r) *
        (1.0 - _smoothstep(9.4, math.min(11.1, shore - 0.2), r));
    if (radial <= 0.0) {
      return 0.0;
    }
    final notBluff = 1.0 - _smoothstep(0.15, 0.75, _bluffWeight(theta));
    final notCoveMouth = 1.0 - 0.90 * _coveMouthWeight(theta);
    final notTrail = 1.0 - _smoothstep(0.15, 0.65, dirtMask(x, z));
    final windNoise = _realisticNoise.fbm(
      x / 18.0 + 0.31,
      z / 18.0 + 0.73,
      period: 4,
      octaves: 3,
    );
    final modulation = (0.82 + 0.22 * windNoise).clamp(0.55, 1.0);
    return (radial * notBluff * notCoveMouth * notTrail * modulation).clamp(
      0.0,
      1.0,
    );
  }

  double _uplandEdge(double theta) {
    final coveMouth = _coveMouthWeight(theta);
    final bluff = _bluffWeight(theta);
    return 10.0 - 1.6 * coveMouth + 1.0 * bluff;
  }

  /// Sculpted coastal height at world ([x], [z]).
  @override
  double height(double x, double z) {
    final r = math.sqrt(x * x + z * z);
    final theta = math.atan2(z, x);
    final coveMouth = _coveMouthWeight(theta);
    final bluff = _bluffWeight(theta);
    final rocky = rockiness(theta);
    final shore = shorelineRadius(theta);
    final uplandEdge = _uplandEdge(theta);

    // Gentle micro-undulation inside the clearing (<= ±0.03 m, 0 at campfire).
    final microNoise = _realisticNoise.fbm(
      x / 16.0 + 0.5,
      z / 16.0 + 0.5,
      period: 4,
      octaves: 2,
    );
    final microFade = 1.0 - _smoothstep(uplandEdge - 1.0, uplandEdge, r);
    final micro =
        0.022 * microNoise * _smoothstep(0.9, kRealisticClearingRadius, r) * microFade;

    if (r <= kRealisticClearingRadius) {
      return micro;
    }

    // 1. Base coastal profile: upland -> lip -> beach -> turquoise shelf -> reef drop.
    final lipWidth = 0.65 + 0.35 * coveMouth - 0.15 * bluff;
    final lipEnd = math.min(uplandEdge + lipWidth, shore - 0.6);
    final lipDepth = (0.24 + 0.52 * rocky) * (1.0 - 0.45 * coveMouth);

    final double baseH;
    if (r <= uplandEdge) {
      baseH = 0.0;
    } else if (r <= lipEnd) {
      baseH = -lipDepth * _smoothstep(uplandEdge, lipEnd, r);
    } else if (r <= shore) {
      final t = ((r - lipEnd) / (shore - lipEnd)).clamp(0.0, 1.0);
      // Gentler, wider concave sand slope inside the sheltered cove.
      final exponent = 1.6 - 0.35 * coveMouth;
      final profile = 1.0 - math.pow(1.0 - t, exponent).toDouble();
      baseH = -lipDepth + (seaLevel + lipDepth) * profile;
    } else {
      final d = r - shore;
      final shelfDepth = 2.3 - 0.50 * coveMouth;
      final shelfDecay = 4.5 + 2.4 * coveMouth;
      final shelf = shelfDepth * (1.0 - math.exp(-d / shelfDecay));
      final drop = 9.0 * _smoothstep(12.0, 38.0, d);
      final u = x / 256.0 + 0.5;
      final v = z / 256.0 + 0.5;
      final bumps =
          0.35 *
          _realisticNoise.fbm(u, v, period: 24, octaves: 3) *
          _smoothstep(0.0, 4.0, d);
      final boulders =
          rocky *
          0.75 *
          math.max(0.0, _realisticNoise.fbm(u + 0.5, v, period: 48, octaves: 2)) *
          _smoothstep(0.3, 2.5, d) *
          (1.0 - _smoothstep(7.0, 13.0, d));
      return math.max(
        seaLevel - shelf - drop + bumps + boulders,
        IslandTerrain.deepestFloor,
      );
    }

    // 2. Sculpted upland relief (strictly zero inside clearing and at waterline).
    final outsideClearing = _smoothstep(
      kRealisticClearingRadius,
      kRealisticClearingRadius + 1.4,
      r,
    );
    final rollEnd = math.min(uplandEdge + 0.2, shore - 0.3);
    final rollEnv =
        outsideClearing *
        (1.0 - _smoothstep(uplandEdge - 1.5, rollEnd, r)) *
        (1.0 - 0.75 * dirtMask(x, z)) *
        (1.0 - 0.60 * coveMouth);
    final roll =
        rollEnv *
        (0.05 +
            0.05 *
                _realisticNoise.fbm(
                  x / 18.0 + 0.13,
                  z / 18.0 + 0.29,
                  period: 4,
                  octaves: 2,
                ));

    // Wind-sculpted coastal sand dunes (+0.15..+0.55 m).
    final dune = duneMask(x, z);
    final duneCrest = (0.33 +
            0.12 *
                _realisticNoise.fbm(
                  x / 12.0 + 0.67,
                  z / 12.0 + 0.11,
                  period: 5,
                  octaves: 2,
                ))
        .clamp(0.22, 0.44);
    final duneLift = dune * duneCrest;

    // Raised volcanic/limestone headland bluff (+0.85..+1.55 m).
    final bluffFadeOut = math.min(12.5, shore - 0.25);
    final bluffRadial =
        _smoothstep(4.8, 7.6, r) * (1.0 - _smoothstep(10.0, bluffFadeOut, r));
    final crag = _realisticNoise.fbm(
      x / 11.0 + 0.23,
      z / 11.0 + 0.59,
      period: 5,
      octaves: 3,
    );
    final bluffLift =
        bluffRadial * bluff * (1.16 + 0.22 * crag).clamp(0.90, 1.44);

    return baseH + micro + roll + duneLift + bluffLift;
  }

  /// 0..1 exposed coastal/bluff rock mask encoded into terrain vertex color R.
  @override
  double rockMask(double x, double z) {
    final r = math.sqrt(x * x + z * z);
    if (r <= kRealisticClearingRadius) {
      return 0.0;
    }
    final theta = math.atan2(z, x);
    final shore = shorelineRadius(theta);
    final uplandEdge = _uplandEdge(theta);
    final outsideClearing = _smoothstep(
      kRealisticClearingRadius,
      kRealisticClearingRadius + 1.2,
      r,
    );

    final coastalBand =
        _smoothstep(uplandEdge - 0.4, uplandEdge + 0.3, r) *
        (1.0 - _smoothstep(shore + 5.0, shore + 9.0, r));
    final coastalRock = rockiness(theta) * coastalBand;

    final bluff = _bluffWeight(theta);
    final crag = _realisticNoise.fbm(
      x / 11.0 + 0.23,
      z / 11.0 + 0.59,
      period: 5,
      octaves: 2,
    );
    final bluffRadial =
        _smoothstep(5.2, 7.0, r) *
        (1.0 - _smoothstep(shore + 3.0, shore + 7.5, r));
    final bluffRock =
        bluffRadial *
        _smoothstep(0.15, 0.65, bluff) *
        (0.92 + 0.08 * crag).clamp(0.0, 1.0);

    return (math.max(coastalRock, bluffRock) * outsideClearing).clamp(0.0, 1.0);
  }

  /// Polar grid mesh with vertex color `(rockMask, dirtMask, 0, 1)` matching
  /// `IslandTerrain` and `island_ground_realistic.fmat`.
  @override
  MeshData buildMesh({int segments = 192}) =>
      super.buildMesh(segments: segments);
}

/// Ring radii for the Realistic ocean: keeps dense `0.50 m` spacing across the
/// near-island wave zone (`r = 9.5..36.0 m`) so coastal wave silhouettes stay
/// crisp while stepping more briskly across distant water out to [outer]
/// (`480 m`).
List<double> realisticOceanRingRadii({
  double inner = 9.5,
  double outer = kRealisticOceanOuterRadius,
}) {
  final radii = <double>[];
  final nearLimit = math.min(36.0, outer);
  for (var r = inner; r < nearLimit; r += 0.50) {
    radii.add(r);
  }
  if (outer > 36.0) {
    final midLimit = math.min(60.0, outer);
    for (var r = 36.0; r < midLimit; r *= 1.09) {
      radii.add(r);
    }
  }
  if (outer > 60.0) {
    for (var r = 60.0; r < outer; r *= 1.14) {
      radii.add(r);
    }
  }
  if (radii.isEmpty || radii.last < outer - 1e-6) {
    radii.add(outer);
  }
  return radii;
}

/// Extended flat polar ring grid for the Realistic ocean, reaching out to
/// [kRealisticOceanOuterRadius] (`480 m`) past distant horizon islands.
MeshData buildRealisticOceanMeshData({int segments = 192}) {
  final radii = realisticOceanRingRadii(outer: kRealisticOceanOuterRadius);
  final ringCount = radii.length;
  final vertexCount = ringCount * segments;
  final positions = Float32List(vertexCount * 3);
  final normals = Float32List(vertexCount * 3);
  final texCoords = Float32List(vertexCount * 2);
  final colors = Float32List(vertexCount * 4);

  for (var ring = 0; ring < ringCount; ring++) {
    final r = radii[ring];
    for (var s = 0; s < segments; s++) {
      final index = ring * segments + s;
      final theta = s / segments * 2.0 * math.pi;
      final x = r * math.cos(theta);
      final z = r * math.sin(theta);
      positions[index * 3] = x;
      positions[index * 3 + 1] = 0.0;
      positions[index * 3 + 2] = z;
      normals[index * 3 + 1] = 1.0;
      texCoords[index * 2] = x;
      texCoords[index * 2 + 1] = z;
      colors[index * 4 + 3] = 1.0;
    }
  }

  int at(int ring, int s) => ring * segments + (s % segments);

  final indices = <int>[];
  for (var ring = 0; ring < ringCount - 1; ring++) {
    for (var s = 0; s < segments; s++) {
      final inner0 = at(ring, s);
      final inner1 = at(ring, s + 1);
      final outer0 = at(ring + 1, s);
      final outer1 = at(ring + 1, s + 1);
      indices
        ..add(inner0)
        ..add(inner1)
        ..add(outer0)
        ..add(inner1)
        ..add(outer1)
        ..add(outer0);
    }
  }

  return MeshData(
    positions: positions,
    vertexCount: vertexCount,
    normals: normals,
    texCoords: texCoords,
    colors: colors,
    indices: Uint32List.fromList(indices),
  );
}

/// Top-level isolate callback for building [RealisticIslandTerrain]'s mesh.
MeshData buildRealisticTerrainMeshData(int seed) =>
    RealisticIslandTerrain(seed: seed).buildMesh();

/// Top-level isolate callback for building the extended 480 m Realistic ocean.
MeshData buildRealisticOceanMeshDataIsolate(int segments) =>
    buildRealisticOceanMeshData(segments: segments);

/// Top-level isolate callback sampling [RealisticIslandTerrain] into a
/// [RainHeightGrid] whose [RainHeightGrid.maxHeight] covers sculpted dunes and
/// rocky bluffs.
RainHeightGrid buildRealisticRainHeightGrid(double seaLevel) {
  const halfSize = 48.0;
  const resolution = 0.5;
  final terrain = RealisticIslandTerrain(seed: 5, seaLevel: seaLevel);
  final samples = (2 * halfSize / resolution).round() + 1;
  final heights = Float32List(samples * samples);
  for (var iz = 0; iz < samples; iz++) {
    final z = -halfSize + iz * resolution;
    for (var ix = 0; ix < samples; ix++) {
      final x = -halfSize + ix * resolution;
      heights[iz * samples + ix] = terrain.height(x, z);
    }
  }
  return RainHeightGrid(
    heights: heights,
    resolution: resolution,
    halfSize: halfSize,
    outside: IslandTerrain.deepestFloor,
  );
}

double _smoothstep(double edge0, double edge1, double x) {
  final t = ((x - edge0) / (edge1 - edge0)).clamp(0.0, 1.0);
  return t * t * (3.0 - 2.0 * t);
}
