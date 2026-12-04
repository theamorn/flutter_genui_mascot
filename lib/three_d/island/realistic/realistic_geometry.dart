/// Pure-CPU procedural mid-poly coastal hero meshes for
/// `IslandQuality.superUltraRealistic`.
///
/// Deliberately free of `flutter_gpu` imports so every mesh builder runs on
/// background isolates via `compute` and passes headless `flutter test` with
/// zero GPU context.
library;

import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter_scene/scene.dart' show MeshData;
import 'package:vector_math/vector_math.dart' as vm;

/// Separately materialised mesh parts of a sculpted coastal coconut palm:
/// bark-textured curved [trunk], alpha-masked feathered [fronds], and a
/// crown-tucked cluster of [coconuts].
class PalmTreeMeshParts {
  const PalmTreeMeshParts({
    required this.trunk,
    required this.fronds,
    required this.coconuts,
    required this.trunkHeight,
  });

  final MeshData trunk;
  final MeshData fronds;
  final MeshData coconuts;

  /// Exact Y height of the crown top in local space (metres), passed to wind
  /// sway uniforms so crown fronds flex smoothly from root to apex.
  final double trunkHeight;
}

/// Separately materialised mesh parts of the weathered tropical beach pier.
///
/// Local space convention:
/// * Origin `(0, 0, 0)` sits at the shoreward deck entry.
/// * Pier extends radially seaward along `+Z` (`0 .. 5.4 m`) and spans
///   `x in [-0.875, +0.875]` (`1.75 m` wide).
/// * Pilings descend to `y = -2.40 m` to anchor cleanly into the lagoon bed.
class WoodenDockMeshParts {
  const WoodenDockMeshParts({
    required this.wood,
    required this.ropes,
    required this.lanternGlass,
    required this.lanternOffsets,
  });

  final MeshData wood;
  final MeshData ropes;
  final MeshData lanternGlass;

  /// Local-space centres of the two seaward post lanterns for HDR warm glow.
  final List<vm.Vector3> lanternOffsets;
}

/// Separately materialised mesh parts of a moored wooden tropical fishing skiff
/// (`~2.6 m` long along `Z`, pointed bow at `+Z`, flat transom at `-Z`).
class BoatMeshParts {
  const BoatMeshParts({
    required this.hull,
    required this.trim,
  });

  final MeshData hull;
  final MeshData trim;
}

/// Two subtle distant coastal beacon light positions matching the default
/// `seed = 53` horizon archipelago so distant islands glint softly at night.
final List<vm.Vector3> horizonBeaconPositions =
    List<vm.Vector3>.unmodifiable(buildHorizonBeaconPositions(seed: 53));

/// Builds a sculpted, gracefully curving coastal coconut palm:
/// * [PalmTreeMeshParts.trunk]: 11-band curved, root-flared, ring-scarred trunk
///   (`~5.0 m` tall, 8 radial segments, 192 tris) with tiled cylindrical UVs
///   (`u` in `[0, 1]`, `v` tiled for CC0 palm bark PBR maps).
/// * [PalmTreeMeshParts.fronds]: 12 arching, gently twisted pinnate frond
///   ribbons in 2 tiered whorls (4 upper + 8 drooping lower × 4 arc segments,
///   192 tris) with central inverted-V rachis folds and exact
///   `u in [0, 1], v in [0, 1]` UVs for `AlphaMode.mask` cutout textures (single
///   sheet for `culling: none` so there is zero coplanar z-fighting).
/// * [PalmTreeMeshParts.coconuts]: cluster of 5 smooth ovoid coconuts tucked
///   immediately beneath the crown (120 tris total).
PalmTreeMeshParts buildRealisticCoconutPalmParts({int seed = 1}) {
  final rng = math.Random(seed * 7919 + 17);
  final height = 4.95 + (seed.abs() % 5) * 0.08 + rng.nextDouble() * 0.14;
  final leanX = 0.72 + rng.nextDouble() * 0.24;
  final leanZ = (rng.nextDouble() - 0.5) * 0.26;
  final bowBias = 0.24 + rng.nextDouble() * 0.12;

  vm.Vector3 trunkCenter(double t) {
    // Classic tropical coastal S-bow: sweeps outward early, lifts gracefully
    // into a poised crown at the top.
    final u = t.clamp(0.0, 1.0);
    final sweep = math.sin(u * math.pi * 0.62) + bowBias * math.sin(u * math.pi);
    final x = leanX * sweep * (0.72 + 0.28 * u);
    final z = leanZ * math.sin(u * math.pi * 0.85);
    final y = -0.14 + (height + 0.14) * (u + 0.03 * math.sin(u * math.pi));
    return vm.Vector3(x, y, z);
  }

  vm.Vector3 trunkTangent(double t) {
    const eps = 0.005;
    final a = trunkCenter((t - eps).clamp(0.0, 1.0));
    final b = trunkCenter((t + eps).clamp(0.0, 1.0));
    final d = b - a;
    return d.length2 > 1e-10 ? d.normalized() : vm.Vector3(0, 1, 0);
  }

  // ---- 1. Curved, flared, ring-scarred trunk ----
  final trunkBuilder = _MeshDataBuilder();
  const heightRings = 11; // 12 cross-sections (11 bands)
  const radialSegs = 8;
  const barkVTiles = 4.2;

  // Parallel-transport frame along the curved spine.
  final centers = <vm.Vector3>[];
  final rights = <vm.Vector3>[];
  final binormals = <vm.Vector3>[];
  var prevRight = vm.Vector3(1, 0, 0);

  for (var r = 0; r <= heightRings; r++) {
    final t = r / heightRings;
    final c = trunkCenter(t);
    final tan = trunkTangent(t);
    var right = prevRight - tan * prevRight.dot(tan);
    if (right.length2 < 1e-8) {
      right = vm.Vector3(1, 0, 0);
    } else {
      right.normalize();
    }
    final binormal = tan.cross(right)..normalize();
    centers.add(c);
    rights.add(right);
    binormals.add(binormal);
    prevRight = right;
  }

  final ringStarts = <int>[];
  for (var r = 0; r <= heightRings; r++) {
    final t = r / heightRings;
    final c = centers[r];
    final right = rights[r];
    final binormal = binormals[r];

    // Flared root buttress -> slender waist -> gentle upper taper -> crown swell.
    final rootFlare = 0.145 * math.pow(1.0 - t, 4.2);
    final shaft = 0.165 - 0.062 * math.pow(t, 0.82);
    final crownSwell = 0.022 * _smoothstep(0.86, 1.0, t);
    // Subtle leaf-scar ring ridges along the trunk.
    final scarWave =
        (r > 1 && r < heightRings) ? 0.0085 * math.sin(r * 2.15 + seed) : 0.0;
    final baseRadius = shaft + rootFlare + crownSwell + scarWave;

    final rootShade = _smoothstep(0.0, 0.22, t);
    final crownShade = 1.0 - 0.18 * _smoothstep(0.84, 1.0, t);
    final vertColor = vm.Vector4(
      (0.70 + 0.30 * rootShade) * crownShade,
      (0.68 + 0.31 * rootShade) * crownShade,
      (0.62 + 0.34 * rootShade) * crownShade,
      1.0,
    );

    ringStarts.add(trunkBuilder.vertexCount);
    for (var s = 0; s <= radialSegs; s++) {
      final u = s / radialSegs;
      final phi = u * math.pi * 2.0;
      final cosP = math.cos(phi);
      final sinP = math.sin(phi);
      // 5 subtle root flutes at the ground bole.
      final flute =
          1.0 + 0.10 * math.cos(5.0 * phi + seed) * (1.0 - _smoothstep(0.0, 0.24, t));
      // Slight natural ovality.
      final oval = 1.0 + 0.04 * math.sin(2.0 * phi + t * 3.0);
      final rad = baseRadius * flute * oval;
      final outDir = (right * cosP + binormal * sinP)..normalize();
      final pos = c + outDir * rad;
      trunkBuilder.addVertex(
        position: pos,
        normal: outDir,
        uv: vm.Vector2(u, t * barkVTiles),
        color: vertColor,
      );
    }
  }

  for (var r = 0; r < heightRings; r++) {
    final row0 = ringStarts[r];
    final row1 = ringStarts[r + 1];
    for (var s = 0; s < radialSegs; s++) {
      final a = row0 + s;
      final b = row0 + s + 1;
      final c = row1 + s + 1;
      final d = row1 + s;
      trunkBuilder
        ..addTriangle(a, b, c)
        ..addTriangle(a, c, d);
    }
  }

  // Cap top crown apex and root bottom cleanly.
  final topCenter = centers.last + trunkTangent(1.0) * 0.06;
  final topCenterIdx = trunkBuilder.addVertex(
    position: topCenter,
    normal: trunkTangent(1.0),
    uv: vm.Vector2(0.5, barkVTiles),
    color: vm.Vector4(0.68, 0.65, 0.56, 1.0),
  );
  final topRow = ringStarts.last;
  for (var s = 0; s < radialSegs; s++) {
    trunkBuilder.addTriangle(topRow + s, topRow + s + 1, topCenterIdx);
  }

  final botCenterIdx = trunkBuilder.addVertex(
    position: centers.first,
    normal: vm.Vector3(0, -1, 0),
    uv: vm.Vector2(0.5, 0.0),
    color: vm.Vector4(0.55, 0.52, 0.45, 1.0),
  );
  final botRow = ringStarts.first;
  for (var s = 0; s < radialSegs; s++) {
    trunkBuilder.addTriangle(botRow + s + 1, botRow + s, botCenterIdx);
  }

  // ---- 2. Sculpted 2-whorl V-folded pinnate frond crown (12 fronds) ----
  final crownOrigin = centers.last;
  final frondsBuilder = _MeshDataBuilder();
  const upperCount = 4;
  const lowerCount = 8;
  const frondSegs = 4;

  void addFrond({
    required double azimuth,
    required double launchPitch,
    required double droop,
    required double length,
    required double maxHalfWidth,
    required double twistRadians,
    required double crownYOffset,
    required double tintBoost,
  }) {
    final dirH = vm.Vector3(math.cos(azimuth), 0.0, math.sin(azimuth));
    final sideH = vm.Vector3(-math.sin(azimuth), 0.0, math.cos(azimuth));
    final anchor = crownOrigin +
        vm.Vector3(dirH.x * 0.05, crownYOffset, dirH.z * 0.05);

    vm.Vector3 spineAt(double v) {
      // Smooth upward launch that arches out and droops gracefully under weight.
      final reach = length * (0.94 * v + 0.06 * math.sin(v * math.pi * 0.5));
      final rise = length * math.sin(launchPitch) * v -
          droop * math.pow(v, 1.95);
      // Tiny lateral wind-sweep curve so no frond reads ruler-straight.
      final curve = 0.07 * length * math.sin(v * math.pi) * (twistRadians >= 0 ? 1 : -1);
      return anchor + dirH * reach + sideH * curve + vm.Vector3(0, rise, 0);
    }

    final baseIdx = frondsBuilder.vertexCount;
    for (var s = 0; s <= frondSegs; s++) {
      final v = s / frondSegs;
      final p = spineAt(v);
      final pPrev = spineAt((v - 0.02).clamp(0.0, 1.0));
      final pNext = spineAt((v + 0.02).clamp(0.0, 1.0));
      final tangent = (pNext - pPrev)..normalize();

      // Local frond frame with subtle organic axial twist.
      var right = tangent.cross(vm.Vector3(0, 1, 0));
      if (right.length2 < 1e-6) {
        right = sideH.clone();
      } else {
        right.normalize();
      }
      var up = right.cross(tangent)..normalize();
      if (up.y < 0) {
        up.negate();
        right.negate();
      }

      final twist = twistRadians * _smoothstep(0.12, 0.95, v);
      final cosT = math.cos(twist);
      final sinT = math.sin(twist);
      final rTwisted = (right * cosT + up * sinT)..normalize();
      final uTwisted = (up * cosT - right * sinT)..normalize();

      // Generous card envelope so the alpha-masked leaflet silhouette is never
      // pinched, while tapering cleanly at petiole base and tip.
      final widthEnv =
          0.32 + 0.68 * math.sin(math.pow(v, 0.62) * math.pi * 0.96);
      final hw = maxHalfWidth * widthEnv;
      // Sculpted inverted-V rachis fold: central midrib lifted above margins.
      final crease = 0.095 * maxHalfWidth * math.sin(v * math.pi);

      final posCenter = p + uTwisted * crease;
      final posLeft = p - rTwisted * hw - uTwisted * (crease * 0.65);
      final posRight = p + rTwisted * hw - uTwisted * (crease * 0.65);

      // Sloped normals across the V-fold so sunlight catches left/right
      // leaflets with realistic directional highlight contrast.
      final nCenter = uTwisted;
      final nLeft = (uTwisted * 0.86 - rTwisted * 0.51)..normalize();
      final nRight = (uTwisted * 0.86 + rTwisted * 0.51)..normalize();

      // Warm sunlit tips, richer deep chlorophyll near the crown heart.
      final tipSun = _smoothstep(0.25, 0.95, v);
      final colCenter = vm.Vector4(
        (0.76 + 0.24 * tipSun) * tintBoost,
        (0.84 + 0.16 * tipSun) * tintBoost,
        (0.70 + 0.14 * tipSun) * tintBoost,
        1.0,
      );
      final colEdge = vm.Vector4(
        (0.82 + 0.22 * tipSun) * tintBoost,
        (0.90 + 0.14 * tipSun) * tintBoost,
        (0.72 + 0.12 * tipSun) * tintBoost,
        1.0,
      );

      frondsBuilder
        ..addVertex(
          position: posLeft,
          normal: nLeft,
          uv: vm.Vector2(0.0, v),
          color: colEdge,
        )
        ..addVertex(
          position: posCenter,
          normal: nCenter,
          uv: vm.Vector2(0.5, v),
          color: colCenter,
        )
        ..addVertex(
          position: posRight,
          normal: nRight,
          uv: vm.Vector2(1.0, v),
          color: colEdge,
        );
    }

    for (var s = 0; s < frondSegs; s++) {
      final row0 = baseIdx + s * 3;
      final row1 = baseIdx + (s + 1) * 3;
      final l0 = row0;
      final c0 = row0 + 1;
      final r0 = row0 + 2;
      final l1 = row1;
      final c1 = row1 + 1;
      final r1 = row1 + 2;
      // Left leaflet panel (CCW from above).
      frondsBuilder
        ..addTriangle(l0, c0, c1)
        ..addTriangle(l0, c1, l1)
        // Right leaflet panel (CCW from above).
        ..addTriangle(c0, r0, r1)
        ..addTriangle(c0, r1, c1);
    }
  }

  // Upper young whorl: steeper, brighter sunlit green fronds.
  for (var i = 0; i < upperCount; i++) {
    final az = (i / upperCount) * math.pi * 2.0 +
        0.22 +
        (rng.nextDouble() - 0.5) * 0.22;
    addFrond(
      azimuth: az,
      launchPitch: 0.64 + rng.nextDouble() * 0.20,
      droop: 0.95 + rng.nextDouble() * 0.28,
      length: 1.92 + rng.nextDouble() * 0.34,
      maxHalfWidth: 0.36 + rng.nextDouble() * 0.06,
      twistRadians: (rng.nextDouble() - 0.5) * 0.48,
      crownYOffset: 0.04,
      tintBoost: 1.04,
    );
  }

  // Lower mature whorl: longer, sweeping, deeply drooping fronds.
  for (var i = 0; i < lowerCount; i++) {
    final az = ((i + 0.5) / lowerCount) * math.pi * 2.0 +
        (rng.nextDouble() - 0.5) * 0.18;
    addFrond(
      azimuth: az,
      launchPitch: 0.22 + rng.nextDouble() * 0.20,
      droop: 1.55 + rng.nextDouble() * 0.42,
      length: 2.38 + rng.nextDouble() * 0.44,
      maxHalfWidth: 0.44 + rng.nextDouble() * 0.07,
      twistRadians: (rng.nextDouble() - 0.5) * 0.62,
      crownYOffset: -0.05,
      tintBoost: 0.95,
    );
  }

  // ---- 3. Cluster of 5 smooth ovoid coconuts tucked beneath crown ----
  final coconutsBuilder = _MeshDataBuilder();
  const coconutCount = 5;
  for (var i = 0; i < coconutCount; i++) {
    final az = (i / coconutCount) * math.pi * 2.0 + 0.4 + rng.nextDouble() * 0.25;
    final radialOut = 0.165 + (i % 2) * 0.032;
    final dropY = -0.17 - (i % 3) * 0.045;
    final center = crownOrigin +
        vm.Vector3(math.cos(az) * radialOut, dropY, math.sin(az) * radialOut);
    final hueShift = i % 2 == 0 ? 1.0 : 0.88;
    final col = vm.Vector4(
      0.34 * hueShift,
      0.27 * hueShift + (i % 3 == 0 ? 0.06 : 0.0),
      0.11 * hueShift,
      1.0,
    );
    _addOvoidCoconut(
      coconutsBuilder,
      center: center,
      rx: 0.105 + rng.nextDouble() * 0.015,
      ry: 0.135 + rng.nextDouble() * 0.018,
      rz: 0.105 + rng.nextDouble() * 0.015,
      phase: az,
      color: col,
    );
  }

  return PalmTreeMeshParts(
    trunk: trunkBuilder.build(computeTangents: true),
    fronds: frondsBuilder.build(computeTangents: true),
    coconuts: coconutsBuilder.build(computeTangents: true),
    trunkHeight: crownOrigin.y,
  );
}

/// Builds one of 3 distinct sculpted coastal limestone / volcanic boulder
/// variants (`variant` 0..2, 320 triangles each) with stratified shelves,
/// beveled cleavage planes, flattened resting bottom near `y = 0`, smooth
/// normals, and seamless box-projected UVs in `[0, 1]`.
MeshData buildCoastalBoulderMeshData({required int variant, int seed = 11}) {
  final vIdx = variant.abs() % 3;
  final rng = math.Random(seed * 997 + vIdx * 313 + 7);

  // Level-2 subdivided icosphere -> exactly 320 triangles, 162 welded vertices.
  final ico = _buildIcosphere(subdivisions: 2);

  // Variant-specific geological proportions & cleavage planes.
  final vm.Vector3 scale;
  final double strataAmp;
  final double strataFreq;
  final double bevelStrength;
  final double bottomFlatY;
  switch (vIdx) {
    case 0:
      // Wide stratified coastal limestone slab.
      scale = vm.Vector3(1.26, 0.70, 1.06);
      strataAmp = 0.095;
      strataFreq = 6.8;
      bevelStrength = 0.22;
      bottomFlatY = -0.44;
    case 1:
      // Angular volcanic basalt crag outcrop.
      scale = vm.Vector3(0.92, 1.16, 0.88);
      strataAmp = 0.055;
      strataFreq = 4.6;
      bevelStrength = 0.34;
      bottomFlatY = -0.52;
    default:
      // Tide-rounded asymmetric beach boulder with undercut notch.
      scale = vm.Vector3(1.12, 0.84, 0.96);
      strataAmp = 0.072;
      strataFreq = 5.4;
      bevelStrength = 0.18;
      bottomFlatY = -0.46;
  }

  // Deterministic fracture cleavage planes for chiseled rock facets.
  final planes = <(vm.Vector3, double)>[];
  for (var i = 0; i < 6; i++) {
    final az = (i / 6.0) * math.pi * 2.0 + rng.nextDouble() * 0.55;
    final el = -0.15 + rng.nextDouble() * 0.85;
    final n = vm.Vector3(
      math.cos(az) * math.cos(el),
      math.sin(el),
      math.sin(az) * math.cos(el),
    )..normalize();
    final d = 0.72 + rng.nextDouble() * 0.24;
    planes.add((n, d));
  }

  final p1 = rng.nextDouble() * 10.0;
  final p2 = rng.nextDouble() * 10.0;
  final p3 = rng.nextDouble() * 10.0;

  final displaced = <vm.Vector3>[];
  var minY = double.infinity;
  var minX = double.infinity;
  var maxX = double.negativeInfinity;
  var minZ = double.infinity;
  var maxZ = double.negativeInfinity;
  var maxY = double.negativeInfinity;

  for (final unit in ico.vertices) {
    // Multi-frequency organic rock displacement.
    final nLow = math.sin(unit.x * 2.4 + p1) * math.cos(unit.z * 2.1 + p2) +
        0.6 * math.sin(unit.y * 2.9 + p3);
    final nMid = math.sin(unit.x * 5.2 - unit.z * 4.3 + p2) *
        math.cos(unit.y * 4.7 + p1);
    final strata = math.sin(unit.y * strataFreq + nLow * 1.1 + p3) * strataAmp;

    var r = 1.0 + 0.12 * nLow + 0.055 * nMid + strata;
    // Softly bevel against cleavage planes so rock has crisp natural facets.
    for (final (pn, pd) in planes) {
      final proj = unit.dot(pn);
      if (proj > pd) {
        final excess = proj - pd;
        r -= excess * bevelStrength;
      }
    }
    r = r.clamp(0.58, 1.32);

    var px = unit.x * r * scale.x;
    var py = unit.y * r * scale.y;
    var pz = unit.z * r * scale.z;

    // Flatten resting underside smoothly so boulders never float on slopes.
    final flatLimit = bottomFlatY * scale.y;
    if (py < flatLimit) {
      py = flatLimit + (py - flatLimit) * 0.14;
    }

    final pt = vm.Vector3(px, py, pz);
    displaced.add(pt);
    minY = math.min(minY, pt.y);
    maxY = math.max(maxY, pt.y);
    minX = math.min(minX, pt.x);
    maxX = math.max(maxX, pt.x);
    minZ = math.min(minZ, pt.z);
    maxZ = math.max(maxZ, pt.z);
  }

  // Shift so resting bottom sits cleanly on y = 0.0.
  for (final pt in displaced) {
    pt.y -= minY;
  }
  final spanY = math.max(maxY - minY, 0.1);
  final spanX = math.max(maxX - minX, 0.1);
  final spanZ = math.max(maxZ - minZ, 0.1);

  // Accumulate smooth vertex normals over the welded icosphere topology first.
  final smoothNormals =
      List<vm.Vector3>.generate(displaced.length, (_) => vm.Vector3.zero());
  for (var t = 0; t < ico.indices.length; t += 3) {
    final i0 = ico.indices[t];
    final i1 = ico.indices[t + 1];
    final i2 = ico.indices[t + 2];
    final fn = (displaced[i1] - displaced[i0]).cross(displaced[i2] - displaced[i0]);
    smoothNormals[i0].add(fn);
    smoothNormals[i1].add(fn);
    smoothNormals[i2].add(fn);
  }
  for (var i = 0; i < smoothNormals.length; i++) {
    if (smoothNormals[i].length2 > 1e-10) {
      smoothNormals[i].normalize();
    } else {
      smoothNormals[i].setValues(0, 1, 0);
    }
  }

  // Emit triangles with dominant-axis box UV projection in [0, 1] (zero polar
  // pinching and zero wrap-seam streaks!) and crisp chiseled blended normals.
  final builder = _MeshDataBuilder();
  for (var t = 0; t < ico.indices.length; t += 3) {
    final i0 = ico.indices[t];
    final i1 = ico.indices[t + 1];
    final i2 = ico.indices[t + 2];
    final p0 = displaced[i0];
    final p1v = displaced[i1];
    final p2v = displaced[i2];
    var faceN = (p1v - p0).cross(p2v - p0);
    if (faceN.length2 > 1e-10) {
      faceN.normalize();
    } else {
      faceN = vm.Vector3(0, 1, 0);
    }

    final ax = faceN.x.abs();
    final ay = faceN.y.abs();
    final az = faceN.z.abs();

    vm.Vector2 projectUv(vm.Vector3 p) {
      if (ay >= ax && ay >= az) {
        return vm.Vector2(
          ((p.x - minX) / spanX).clamp(0.0, 1.0),
          ((p.z - minZ) / spanZ).clamp(0.0, 1.0),
        );
      }
      if (ax >= az) {
        return vm.Vector2(
          ((p.z - minZ) / spanZ).clamp(0.0, 1.0),
          (p.y / spanY).clamp(0.0, 1.0),
        );
      }
      return vm.Vector2(
        ((p.x - minX) / spanX).clamp(0.0, 1.0),
        (p.y / spanY).clamp(0.0, 1.0),
      );
    }

    int emitCorner(int idx) {
      final p = displaced[idx];
      // Blend 72% smooth normal + 28% face normal for subtle chiseled rock feel.
      final n = (smoothNormals[idx] * 0.72 + faceN * 0.28)..normalize();
      final h = (p.y / spanY).clamp(0.0, 1.0);
      final ao = 0.72 + 0.28 * _smoothstep(0.0, 0.55, h);
      final tint = vm.Vector4(ao, ao * 0.99, ao * 0.96, 1.0);
      return builder.addVertex(
        position: p,
        normal: n,
        uv: projectUv(p),
        color: tint,
      );
    }

    final v0 = emitCorner(i0);
    final v1 = emitCorner(i1);
    final v2 = emitCorner(i2);
    builder.addTriangle(v0, v1, v2);
  }

  return builder.build(computeTangents: true);
}

/// Builds the weathered tropical beach pier/dock extending `5.4 m` along `+Z`:
/// * [WoodenDockMeshParts.wood]: 8 seabed-anchored timber pilings (`y = -2.4 m`),
///   under-deck stringers/cross-beams, 24 beveled individual deck planks with
///   natural gaps & micro-jitter, shore entry ramp planks, 4 corner mooring
///   bollards, 2 mid handrail posts, and 2 tall seaward lantern posts with
///   cantilevered bracket arms & lantern caps.
/// * [WoodenDockMeshParts.ropes]: coiled mooring rope wraps around all 4
///   bollards plus sagging catenary rope handrails linking side posts.
/// * [WoodenDockMeshParts.lanternGlass]: 2 octagonal nautical lantern glass
///   globes centered at [WoodenDockMeshParts.lanternOffsets].
WoodenDockMeshParts buildWoodenDockParts() {
  final wood = _MeshDataBuilder();
  final ropes = _MeshDataBuilder();
  final glass = _MeshDataBuilder();
  final rng = math.Random(42);

  const deckWidth = 1.75;
  const halfW = deckWidth * 0.5;
  const pierLength = 5.40;
  const pilingBottomY = -2.42;

  // ---- 1. 8 sturdy seabed-anchored pilings (4 pairs) ----
  const pilingZ = <double>[0.45, 2.05, 3.65, 5.15];
  const pilingX = <double>[-0.76, 0.76];
  for (var iz = 0; iz < pilingZ.length; iz++) {
    final pz = pilingZ[iz];
    for (final px in pilingX) {
      // Corner pilings rise above deck as mooring bollards; mid pilings anchor
      // below deck while dedicated side posts carry the rope rail cleanly.
      final isShoreBollard = iz == 0;
      final isMidPost = iz == 1 || iz == 2;
      final isSeawardLanternPost = iz == 3;
      final topY = isSeawardLanternPost
          ? 1.92
          : isShoreBollard
              ? 0.80
              : isMidPost
                  ? 0.74
                  : -0.04;
      final radius = isSeawardLanternPost ? 0.088 : 0.082;
      _addWeatheredPiling(
        wood,
        x: px,
        z: pz,
        bottomY: pilingBottomY,
        topY: topY,
        radiusBottom: radius * 1.12,
        radiusTop: radius * 0.94,
        segments: 8,
        seed: iz * 17 + (px > 0 ? 3 : 1),
      );
    }
  }

  // Two extra mooring bollards slightly inboard of the seaward lantern posts
  // so the pier head has 4 classic rope-wrapped bollards + 2 tall lantern posts.
  const bollardCoords = <(double, double)>[
    (-0.76, 0.45),
    (0.76, 0.45),
    (-0.76, 4.58),
    (0.76, 4.58),
  ];
  for (var i = 2; i < bollardCoords.length; i++) {
    final (bx, bz) = bollardCoords[i];
    _addWeatheredPiling(
      wood,
      x: bx,
      z: bz,
      bottomY: -0.26,
      topY: 0.78,
      radiusBottom: 0.085,
      radiusTop: 0.076,
      segments: 8,
      seed: 90 + i,
    );
  }

  // ---- 2. Under-deck longitudinal stringers & transverse cross-beams ----
  final beamCol = vm.Vector4(0.76, 0.71, 0.65, 1.0);
  for (final sx in const <double>[-0.68, 0.0, 0.68]) {
    _addOrientedBeam(
      wood,
      center: vm.Vector3(sx, -0.11, pierLength * 0.5 - 0.12),
      size: vm.Vector3(0.11, 0.14, pierLength + 0.24),
      color: beamCol,
      uvScale: 0.45,
    );
  }
  for (final bz in pilingZ) {
    _addOrientedBeam(
      wood,
      center: vm.Vector3(0.0, -0.21, bz),
      size: vm.Vector3(deckWidth + 0.08, 0.13, 0.12),
      color: vm.Vector4(0.68, 0.64, 0.58, 1.0),
      uvScale: 0.45,
    );
  }

  // ---- 3. 24 beveled individual timber deck planks with natural gaps ----
  const plankCount = 24;
  const plankPitch = pierLength / plankCount; // 0.225 m
  const plankDepth = 0.194; // leaves crisp ~0.031 m daylight gap
  const plankThick = 0.056;
  for (var i = 0; i < plankCount; i++) {
    final z = (i + 0.5) * plankPitch;
    final jitterY = (rng.nextDouble() - 0.5) * 0.014;
    final jitterLen = (rng.nextDouble() - 0.5) * 0.05;
    final tiltZ = (rng.nextDouble() - 0.5) * 0.012;
    final shade = 0.84 + rng.nextDouble() * 0.24;
    final warm = 0.95 + rng.nextDouble() * 0.10;
    final col = vm.Vector4(
      shade * warm,
      shade * 0.96,
      shade * 0.89,
      1.0,
    );
    _addBeveledPlank(
      wood,
      center: vm.Vector3((rng.nextDouble() - 0.5) * 0.02, -0.02 + jitterY, z),
      lengthX: deckWidth + jitterLen,
      heightY: plankThick,
      widthZ: plankDepth,
      tiltRoll: tiltZ,
      color: col,
      uvOffset: vm.Vector2(rng.nextDouble() * 0.7, i * 0.19),
    );
  }

  // Shore entry transition ramp (3 gently stepped planks meeting beach sand).
  for (var i = 0; i < 3; i++) {
    final t = (i + 1) / 3.0;
    _addBeveledPlank(
      wood,
      center: vm.Vector3(0.0, -0.04 - t * 0.15, -0.22 * (i + 1)),
      lengthX: deckWidth - 0.06,
      heightY: plankThick,
      widthZ: plankDepth,
      tiltRoll: 0.0,
      color: vm.Vector4(0.86, 0.82, 0.74, 1.0),
      uvOffset: vm.Vector2(i * 0.25, 0.5),
    );
  }

  // ---- 4. Seaward lantern post bracket arms, caps & glass globes ----
  final lanternOffsets = <vm.Vector3>[
    vm.Vector3(-0.56, 1.62, 5.15),
    vm.Vector3(0.56, 1.62, 5.15),
  ];
  for (var i = 0; i < 2; i++) {
    final sign = i == 0 ? -1.0 : 1.0;
    final postX = sign * 0.76;
    final lPos = lanternOffsets[i];
    // Horizontal bracket arm reaching inboard from post to lantern hook.
    _addOrientedBeam(
      wood,
      center: vm.Vector3((postX + lPos.x) * 0.5 - sign * 0.04, 1.84, 5.15),
      size: vm.Vector3(0.42, 0.065, 0.065),
      color: vm.Vector4(0.72, 0.66, 0.58, 1.0),
      uvScale: 0.8,
    );
    // Short vertical hanging stem + lantern top hood & bottom plinth.
    _addWeatheredPiling(
      wood,
      x: lPos.x,
      z: lPos.z,
      bottomY: lPos.y + 0.11,
      topY: 1.84,
      radiusBottom: 0.018,
      radiusTop: 0.018,
      segments: 6,
      seed: 120 + i,
    );
    _addConeCap(
      wood,
      center: vm.Vector3(lPos.x, lPos.y + 0.11, lPos.z),
      radius: 0.125,
      height: 0.085,
      segments: 8,
      color: vm.Vector4(0.32, 0.29, 0.26, 1.0),
    );
    _addWeatheredPiling(
      wood,
      x: lPos.x,
      z: lPos.z,
      bottomY: lPos.y - 0.145,
      topY: lPos.y - 0.105,
      radiusBottom: 0.092,
      radiusTop: 0.098,
      segments: 8,
      seed: 130 + i,
    );

    // Octagonal warm coastal lantern glass globe.
    _addLanternGlobe(
      glass,
      center: lPos,
      radiusBottom: 0.072,
      radiusTop: 0.092,
      height: 0.21,
      segments: 8,
      color: vm.Vector4(1.0, 0.86, 0.54, 1.0),
    );
  }

  // ---- 5. Mooring rope coils around bollards + sagging rope handrails ----
  final ropeCol = vm.Vector4(0.78, 0.68, 0.50, 1.0);
  for (final (bx, bz) in bollardCoords) {
    // 3 stacked snug mooring rope wraps around each bollard.
    for (var turn = 0; turn < 3; turn++) {
      final y = 0.36 + turn * 0.052;
      _addRopeTorus(
        ropes,
        center: vm.Vector3(bx, y, bz),
        majorRadius: 0.102,
        minorRadius: 0.022,
        majorSegs: 8,
        minorSegs: 4,
        color: ropeCol,
      );
    }
  }

  // Sagging catenary handrail rope spans along both left and right sides.
  const railZ = <double>[0.45, 2.05, 3.65, 4.58];
  for (final sx in pilingX) {
    for (var i = 0; i < railZ.length - 1; i++) {
      final z0 = railZ[i];
      final z1 = railZ[i + 1];
      final sag = (z1 - z0) * 0.11;
      _addCatenaryRope(
        ropes,
        start: vm.Vector3(sx, 0.64, z0),
        end: vm.Vector3(sx, 0.64, z1),
        sag: sag,
        radius: 0.020,
        lengthSegs: 6,
        radialSegs: 4,
        color: ropeCol,
      );
    }
  }

  // Subtle decorative bollard top rim caps to protect against end-grain look.
  // (Already capped smoothly by _addWeatheredPiling.)
  assert(halfW > 0);

  return WoodenDockMeshParts(
    wood: wood.build(computeTangents: true),
    ropes: ropes.build(computeTangents: true),
    lanternGlass: glass.build(computeTangents: true),
    lanternOffsets: lanternOffsets,
  );
}

/// Builds a curved mid-poly tropical wooden fishing skiff (`~2.6 m` long,
/// pointed bow at `+Z`, flared chine sides, flat transom stern at `-Z`,
/// hollowed interior with ribs & floorboards, painted gunwale rail, bench
/// thwarts, and coiled bow mooring rope).
BoatMeshParts buildMooredSkiffParts() {
  final hull = _MeshDataBuilder();
  final trim = _MeshDataBuilder();

  const stations = 9; // 10 longitudinal cross-sections from stern (-1.25) to bow (+1.35)
  const zMin = -1.25;
  const zMax = 1.35;
  const wallThick = 0.042;

  // Profile curves along u in [0 (stern), 1 (bow)].
  double halfBeamAt(double u) {
    // Broad midship (~0.56 m), gently pinched transom (~0.36 m), pointed bow (0.015 m).
    if (u < 0.55) {
      final t = u / 0.55;
      return 0.36 + 0.21 * math.sin(t * math.pi * 0.5);
    }
    final t = (u - 0.55) / 0.45;
    return 0.57 * math.pow(1.0 - t, 0.78) + 0.014;
  }

  double chineBeamAt(double u) => halfBeamAt(u) * (0.74 - 0.12 * u);

  double keelYAt(double u) {
    // Rocker: deepest midships (-0.20), lifting smoothly toward stern & bow.
    final c = (u - 0.46) * 2.0;
    return -0.20 + 0.11 * c * c + 0.06 * math.pow(u, 3.0);
  }

  double sheerYAt(double u) {
    // Sweeping sheer line: rises gracefully toward the pointed tropical bow.
    final c = (u - 0.42) * 2.0;
    return 0.24 + 0.09 * c * c + 0.14 * math.pow(u, 2.4);
  }

  // 5-point cross section from port sheer -> port chine -> keel -> stbd chine -> stbd sheer.
  List<vm.Vector3> outerProfile(double u) {
    final z = zMin + (zMax - zMin) * u;
    final hb = halfBeamAt(u);
    final cb = chineBeamAt(u);
    final ky = keelYAt(u);
    final sy = sheerYAt(u);
    final cy = ky + (sy - ky) * 0.28;
    return <vm.Vector3>[
      vm.Vector3(-hb, sy, z),
      vm.Vector3(-cb, cy, z),
      vm.Vector3(0.0, ky, z),
      vm.Vector3(cb, cy, z),
      vm.Vector3(hb, sy, z),
    ];
  }

  List<vm.Vector3> innerProfile(double u) {
    final outer = outerProfile(u);
    final inset = (1.0 - u * 0.75).clamp(0.25, 1.0);
    final t = wallThick * inset;
    return <vm.Vector3>[
      vm.Vector3(outer[0].x + t, outer[0].y - 0.015, outer[0].z),
      vm.Vector3(outer[1].x + t, outer[1].y + 0.032, outer[1].z),
      vm.Vector3(0.0, outer[2].y + 0.042, outer[2].z),
      vm.Vector3(outer[3].x - t, outer[3].y + 0.032, outer[3].z),
      vm.Vector3(outer[4].x - t, outer[4].y - 0.015, outer[4].z),
    ];
  }

  final outerRows = <List<vm.Vector3>>[
    for (var s = 0; s <= stations; s++) outerProfile(s / stations),
  ];
  final innerRows = <List<vm.Vector3>>[
    for (var s = 0; s <= stations; s++) innerProfile(s / stations),
  ];

  // Outer hull planking (CCW outward).
  const crossPts = 5;
  final outerStart = hull.vertexCount;
  for (var s = 0; s <= stations; s++) {
    final u = s / stations;
    for (var k = 0; k < crossPts; k++) {
      final p = outerRows[s][k];
      final v = k / (crossPts - 1);
      final wetTint = _smoothstep(-0.20, 0.16, p.y);
      final col = vm.Vector4(
        0.58 + 0.34 * wetTint,
        0.54 + 0.32 * wetTint,
        0.48 + 0.28 * wetTint,
        1.0,
      );
      hull.addVertex(
        position: p,
        uv: vm.Vector2(u * 2.2, v),
        color: col,
      );
    }
  }
  for (var s = 0; s < stations; s++) {
    for (var k = 0; k < crossPts - 1; k++) {
      final a = outerStart + s * crossPts + k;
      final b = outerStart + (s + 1) * crossPts + k;
      final c = outerStart + (s + 1) * crossPts + k + 1;
      final d = outerStart + s * crossPts + k + 1;
      hull
        ..addTriangle(a, c, b)
        ..addTriangle(a, d, c);
    }
  }

  // Inner hull lining (reversed winding so normals face inward/upward).
  final innerStart = hull.vertexCount;
  for (var s = 0; s <= stations; s++) {
    final u = s / stations;
    for (var k = 0; k < crossPts; k++) {
      final p = innerRows[s][k];
      final v = k / (crossPts - 1);
      final ao = 0.66 + 0.24 * (k == 0 || k == 4 ? 1.0 : 0.4);
      hull.addVertex(
        position: p,
        uv: vm.Vector2(u * 2.2, v),
        color: vm.Vector4(ao * 0.92, ao * 0.85, ao * 0.72, 1.0),
      );
    }
  }
  for (var s = 0; s < stations; s++) {
    for (var k = 0; k < crossPts - 1; k++) {
      final a = innerStart + s * crossPts + k;
      final b = innerStart + (s + 1) * crossPts + k;
      final c = innerStart + (s + 1) * crossPts + k + 1;
      final d = innerStart + s * crossPts + k + 1;
      hull
        ..addTriangle(a, b, c)
        ..addTriangle(a, c, d);
    }
  }

  // Flat wooden transom stern (both exterior -Z and interior +Z faces).
  final sOut = outerRows.first;
  final sIn = innerRows.first;
  _addConvexPolygon(
    hull,
    points: <vm.Vector3>[sOut[4], sOut[3], sOut[2], sOut[1], sOut[0]],
    normal: vm.Vector3(0, 0, -1),
    color: vm.Vector4(0.84, 0.79, 0.70, 1.0),
  );
  _addConvexPolygon(
    hull,
    points: <vm.Vector3>[sIn[0], sIn[1], sIn[2], sIn[3], sIn[4]],
    normal: vm.Vector3(0, 0, 1),
    color: vm.Vector4(0.72, 0.66, 0.56, 1.0),
  );

  // Interior bilge floorboard slats (3 lengthwise wooden planks).
  for (final fx in const <double>[-0.14, 0.0, 0.14]) {
    _addOrientedBeam(
      hull,
      center: vm.Vector3(fx, -0.11, -0.10),
      size: vm.Vector3(0.11, 0.025, 1.55),
      color: vm.Vector4(0.74, 0.67, 0.56, 1.0),
      uvScale: 0.7,
    );
  }

  // 4 curved interior hull frame ribs hugging the inner bilge & flared sides.
  final ribCol = vm.Vector4(0.68, 0.61, 0.50, 1.0);
  for (final station in const <int>[2, 4, 6, 7]) {
    final row = innerRows[station];
    for (var k = 0; k < crossPts - 1; k++) {
      final a = row[k];
      final b = row[k + 1];
      final mid = (a + b) * 0.5;
      final segLen = (b - a).length;
      if (segLen < 0.03) continue;
      // Offset rib slightly inward along +Y/+X center direction.
      final dir = (b - a)..normalize();
      final inward = vm.Vector3(dir.y, -dir.x, 0.0);
      if (inward.y < 0) inward.negate();
      inward.normalize();
      final oA = a + inward * 0.028;
      final oB = b + inward * 0.028;
      final zBack = vm.Vector3(0, 0, -0.022);
      final zFront = vm.Vector3(0, 0, 0.022);
      // Exposed inner top, front, and back faces of the hull rib.
      _addQuadFlat(hull, oA + zBack, oB + zBack, oB + zFront, oA + zFront, ribCol);
      _addQuadFlat(hull, a + zFront, b + zFront, oB + zFront, oA + zFront, ribCol);
      _addQuadFlat(hull, oA + zBack, oB + zBack, b + zBack, a + zBack, ribCol);
      assert(mid.z.isFinite);
    }
  }

  // ---- Trim: painted gunwale cap rail, bench thwarts, bow foredeck, rope ----
  final trimPaint = vm.Vector4(0.24, 0.58, 0.62, 1.0); // Sun-faded coastal teal
  final benchWood = vm.Vector4(0.82, 0.74, 0.60, 1.0);

  // Port & starboard gunwale rails connecting outer sheer to inner sheer.
  for (final isStarboard in const <bool>[false, true]) {
    final k = isStarboard ? 4 : 0;
    for (var s = 0; s < stations; s++) {
      final o0 = outerRows[s][k];
      final o1 = outerRows[s + 1][k];
      final i0 = innerRows[s][k];
      final i1 = innerRows[s + 1][k];
      final top = vm.Vector3(0, 0.025, 0);
      if (isStarboard) {
        _addQuadFlat(trim, i0 + top, i1 + top, o1 + top, o0 + top, trimPaint);
        _addQuadFlat(trim, o0 + top, o1 + top, o1, o0, trimPaint);
        _addQuadFlat(trim, i1 + top, i0 + top, i0, i1, trimPaint);
      } else {
        _addQuadFlat(trim, o0 + top, o1 + top, i1 + top, i0 + top, trimPaint);
        _addQuadFlat(trim, o1 + top, o0 + top, o0, o1, trimPaint);
        _addQuadFlat(trim, i0 + top, i1 + top, i1, i0, trimPaint);
      }
    }
  }
  // Transom top cap rail.
  _addOrientedBeam(
    trim,
    center: vm.Vector3(0.0, sheerYAt(0.0) + 0.012, zMin + 0.02),
    size: vm.Vector3(halfBeamAt(0.0) * 2.02, 0.036, 0.06),
    color: trimPaint,
    uvScale: 1.0,
  );

  // 2 bench thwarts (stern seat + midship rowing thwart) + bow foredeck plank.
  for (final uBench in const <double>[0.16, 0.48]) {
    final z = zMin + (zMax - zMin) * uBench;
    final w = halfBeamAt(uBench) * 1.82;
    final y = sheerYAt(uBench) - 0.10;
    _addOrientedBeam(
      trim,
      center: vm.Vector3(0.0, y, z),
      size: vm.Vector3(w, 0.038, 0.28),
      color: benchWood,
      uvScale: 0.9,
    );
  }
  // Bow forepeak deck cap.
  final bowU = 0.78;
  final bowZ = zMin + (zMax - zMin) * bowU;
  final bowY = sheerYAt(bowU) - 0.04;
  _addOrientedBeam(
    trim,
    center: vm.Vector3(0.0, bowY, bowZ + 0.14),
    size: vm.Vector3(halfBeamAt(bowU) * 1.35, 0.035, 0.36),
    color: benchWood,
    uvScale: 1.0,
  );

  // Coiled bow mooring line resting on the bow forepeak.
  _addRopeTorus(
    trim,
    center: vm.Vector3(0.0, bowY + 0.032, bowZ + 0.14),
    majorRadius: 0.095,
    minorRadius: 0.022,
    majorSegs: 10,
    minorSegs: 5,
    color: vm.Vector4(0.80, 0.71, 0.52, 1.0),
  );

  return BoatMeshParts(
    hull: hull.build(computeTangents: true),
    trim: trim.build(computeTangents: true),
  );
}

/// Builds a lightweight nautical channel buoy (`~120` tris) floating on the sea.
MeshData buildCoastalBuoyMeshData() {
  final builder = _MeshDataBuilder();
  // Tapered marine hull float + top beacon cage.
  _addWeatheredPiling(
    builder,
    x: 0.0,
    z: 0.0,
    bottomY: -0.35,
    topY: 0.28,
    radiusBottom: 0.24,
    radiusTop: 0.32,
    segments: 10,
    seed: 5,
    color: vm.Vector4(0.86, 0.24, 0.18, 1.0),
  );
  _addWeatheredPiling(
    builder,
    x: 0.0,
    z: 0.0,
    bottomY: 0.28,
    topY: 0.74,
    radiusBottom: 0.19,
    radiusTop: 0.11,
    segments: 10,
    seed: 6,
    color: vm.Vector4(0.95, 0.94, 0.90, 1.0),
  );
  _addConeCap(
    builder,
    center: vm.Vector3(0.0, 0.74, 0.0),
    radius: 0.11,
    height: 0.16,
    segments: 8,
    color: vm.Vector4(0.96, 0.72, 0.16, 1.0),
  );
  return builder.build(computeTangents: true);
}

/// Spec for one distant horizon archipelago island.
class _HorizonIslandSpec {
  const _HorizonIslandSpec({
    required this.distance,
    required this.azimuth,
    required this.radius,
    required this.peakHeight,
    required this.shoulderOffset,
    required this.shoulderHeight,
    required this.hasBeacon,
  });

  final double distance;
  final double azimuth;
  final double radius;
  final double peakHeight;
  final double shoulderOffset;
  final double shoulderHeight;
  final bool hasBeacon;
}

const List<_HorizonIslandSpec> _kHorizonIslands = <_HorizonIslandSpec>[
  // 1. Twin-peaked volcanic island off the sunlit cove right flank.
  _HorizonIslandSpec(
    distance: 196.0,
    azimuth: 0.24,
    radius: 36.0,
    peakHeight: 27.0,
    shoulderOffset: 0.42,
    shoulderHeight: 16.5,
    hasBeacon: true,
  ),
  // 2. Broad saddle-ridge tropical island across the eastern bay.
  _HorizonIslandSpec(
    distance: 248.0,
    azimuth: 1.44,
    radius: 44.0,
    peakHeight: 34.0,
    shoulderOffset: -0.46,
    shoulderHeight: 22.0,
    hasBeacon: false,
  ),
  // 3. Tall distant volcanic caldera cone on the far northern horizon.
  _HorizonIslandSpec(
    distance: 316.0,
    azimuth: 2.66,
    radius: 46.0,
    peakHeight: 45.0,
    shoulderOffset: 0.38,
    shoulderHeight: 24.0,
    hasBeacon: false,
  ),
  // 4. Low coral island + rounded volcanic shoulder behind the headland.
  _HorizonIslandSpec(
    distance: 214.0,
    azimuth: -2.04,
    radius: 34.0,
    peakHeight: 22.0,
    shoulderOffset: -0.35,
    shoulderHeight: 13.0,
    hasBeacon: false,
  ),
  // 5. Sweeping volcanic ridge silhouette framing golden-hour west horizon.
  _HorizonIslandSpec(
    distance: 282.0,
    azimuth: -0.84,
    radius: 42.0,
    peakHeight: 32.0,
    shoulderOffset: 0.45,
    shoulderHeight: 19.5,
    hasBeacon: true,
  ),
];

/// Returns the 2 world-space night beacon positions perched on the lower
/// coastal headlands of the horizon archipelago.
List<vm.Vector3> buildHorizonBeaconPositions({int seed = 53}) {
  final beacons = <vm.Vector3>[];
  for (var idx = 0; idx < _kHorizonIslands.length; idx++) {
    final spec = _kHorizonIslands[idx];
    if (!spec.hasBeacon) continue;
    // Place the beacon on the inner coastal shelf facing the main island.
    final inward = spec.azimuth + math.pi + (idx == 0 ? 0.22 : -0.18);
    final cx = math.cos(spec.azimuth) * spec.distance;
    final cz = math.sin(spec.azimuth) * spec.distance;
    final rOffset = spec.radius * 0.56;
    beacons.add(
      vm.Vector3(
        cx + math.cos(inward) * rOffset,
        5.8 + (idx % 2) * 1.4,
        cz + math.sin(inward) * rOffset,
      ),
    );
  }
  return beacons;
}

/// Builds 5 distinct distant volcanic/tropical islands arranged around the
/// horizon (`r = 165..345 m`, every vertex strictly within `140..380 m`,
/// `1,300` triangles total) with ridged peaks, coastal sandy shelves, submerged
/// base skirts (`y = -4.2 m`), and elevation-encoded vertex colors.
MeshData buildHorizonArchipelagoMeshData({int seed = 53}) {
  final builder = _MeshDataBuilder();
  const rings = 7; // 1 center + 7 concentric rings -> 260 tris per island * 5 = 1,300 tris
  const segs = 20;

  for (var idx = 0; idx < _kHorizonIslands.length; idx++) {
    final spec = _kHorizonIslands[idx];
    final rng = math.Random(seed * 131 + idx * 977);
    final phaseA = rng.nextDouble() * math.pi * 2.0;
    final phaseB = rng.nextDouble() * math.pi * 2.0;
    final cx = math.cos(spec.azimuth) * spec.distance;
    final cz = math.sin(spec.azimuth) * spec.distance;

    // Tangent axis perpendicular to radial line so twin peaks read clearly
    // in silhouette from the main island!
    final tanX = -math.sin(spec.azimuth);
    final tanZ = math.cos(spec.azimuth);
    final shX = tanX * spec.radius * spec.shoulderOffset;
    final shZ = tanZ * spec.radius * spec.shoulderOffset;

    double islandHeight(double lx, double lz, double normR, double theta) {
      if (normR >= 0.999) return -4.2;
      // Primary volcanic ridge with radial erosion gullies.
      final gullies = 1.0 +
          0.14 * math.sin(theta * 3.0 + phaseA) +
          0.08 * math.cos(theta * 5.0 + phaseB);
      final mainPeak =
          spec.peakHeight * math.pow(math.max(0.0, 1.0 - normR), 1.55) * gullies;
      // Secondary volcanic shoulder peak offset laterally across the silhouette.
      final dx = lx - shX;
      final dz = lz - shZ;
      final dSh = math.sqrt(dx * dx + dz * dz) / (spec.radius * 0.58);
      final shoulder = dSh < 1.0
          ? spec.shoulderHeight * math.pow(1.0 - dSh * dSh, 1.35)
          : 0.0;
      // Lower sandy coastal shelf near normR = 0.72..0.88.
      final shelf = 1.3 * _smoothstep(0.95, 0.78, normR);
      final raw = math.max(mainPeak, shoulder) + shelf;
      // Dip outer skirt smoothly below sea level (-1.35 m).
      final skirt = _smoothstep(0.84, 1.0, normR);
      return raw * (1.0 - skirt) - 4.2 * skirt;
    }

    vm.Vector4 colorForHeight(double y) {
      if (y < 0.9) {
        // Pale warm coastal beach sand shelf.
        return vm.Vector4(0.76, 0.70, 0.56, 1.0);
      }
      if (y < 14.0) {
        final t = ((y - 0.9) / 13.1).clamp(0.0, 1.0);
        // Lush tropical mid-slope canopy transitioning to deeper mountain green.
        return vm.Vector4(
          0.22 - 0.07 * t,
          0.36 - 0.09 * t,
          0.17 - 0.03 * t,
          1.0,
        );
      }
      final t = ((y - 14.0) / 26.0).clamp(0.0, 1.0);
      // Exposed weathered volcanic basalt & misty ridge crest.
      return vm.Vector4(
        0.15 + 0.16 * t,
        0.27 + 0.03 * t,
        0.14 + 0.16 * t,
        1.0,
      );
    }

    final centerY = islandHeight(0.0, 0.0, 0.0, 0.0);
    final centerIdx = builder.addVertex(
      position: vm.Vector3(cx, centerY, cz),
      uv: vm.Vector2(0.5, 0.5),
      color: colorForHeight(centerY),
    );

    final ringStarts = <int>[];
    const ringFractions = <double>[0.18, 0.34, 0.52, 0.68, 0.80, 0.91, 1.00];
    for (var r = 0; r < rings; r++) {
      final frac = ringFractions[r];
      ringStarts.add(builder.vertexCount);
      for (var s = 0; s < segs; s++) {
        final theta = (s / segs) * math.pi * 2.0;
        // Organic non-circular coastal outline.
        final coastMod = 1.0 +
            0.16 * math.sin(theta * 2.0 + phaseA) +
            0.10 * math.cos(theta * 3.0 + phaseB);
        // Elongate slightly along the horizon tangent for dramatic wide silhouettes.
        final localAlong = math.cos(theta) * spec.radius * frac * 1.12 * coastMod;
        final localAcross = math.sin(theta) * spec.radius * frac * 0.78 * coastMod;
        final lx = tanX * localAlong + math.cos(spec.azimuth) * localAcross;
        final lz = tanZ * localAlong + math.sin(spec.azimuth) * localAcross;
        final y = islandHeight(lx, lz, frac, theta);
        builder.addVertex(
          position: vm.Vector3(cx + lx, y, cz + lz),
          uv: vm.Vector2(
            0.5 + 0.5 * frac * math.cos(theta),
            0.5 + 0.5 * frac * math.sin(theta),
          ),
          color: colorForHeight(y),
        );
      }
    }

    // Center cap fan (CCW viewed from +Y).
    final firstRing = ringStarts.first;
    for (var s = 0; s < segs; s++) {
      final sNext = (s + 1) % segs;
      builder.addTriangle(centerIdx, firstRing + s, firstRing + sNext);
    }

    // Concentric slope bands (CCW viewed from +Y).
    for (var r = 0; r < rings - 1; r++) {
      final r0 = ringStarts[r];
      final r1 = ringStarts[r + 1];
      for (var s = 0; s < segs; s++) {
        final sNext = (s + 1) % segs;
        final i00 = r0 + s;
        final i01 = r0 + sNext;
        final i10 = r1 + s;
        final i11 = r1 + sNext;
        builder
          ..addTriangle(i00, i10, i11)
          ..addTriangle(i00, i11, i01);
      }
    }
  }

  return builder.build(generateSmoothNormals: true, computeTangents: false);
}

/// Builds a 4-blade arching coastal dune sea-oat tuft (`0.54..0.82 m` tall,
/// 16 tris total) with swollen golden seed-head tips and cool-root to
/// golden-straw vertex colors for Early-Z `grass.fmat` rendering.
MeshData buildSeaOatTuftMeshData() {
  final builder = _MeshDataBuilder();
  final rng = math.Random(17);

  final colRoot = vm.Vector4(0.075, 0.135, 0.048, 1.0);
  final colMid = vm.Vector4(0.24, 0.30, 0.095, 1.0);
  final colPlume = vm.Vector4(0.68, 0.56, 0.22, 1.0);
  final colTip = vm.Vector4(0.86, 0.74, 0.36, 1.0);

  const blades = 4;
  for (var i = 0; i < blades; i++) {
    final angle = (i / blades) * math.pi * 2.0 + rng.nextDouble() * 0.52;
    final out = vm.Vector3(math.cos(angle), 0.0, math.sin(angle));
    final side = vm.Vector3(-math.sin(angle), 0.0, math.cos(angle));
    final height = 0.54 + 0.24 * (i / (blades - 1)) + rng.nextDouble() * 0.04;
    final archOut = 0.18 + 0.14 * rng.nextDouble();
    final baseW = 0.050 + 0.012 * rng.nextDouble();
    final root = out * (0.02 + 0.025 * rng.nextDouble());
    final normal = (vm.Vector3(0, 1, 0) * 0.78 + out * 0.42)..normalize();

    // 4-tri symmetric arching culm: anchored root -> lower-mid stem -> swollen
    // golden seed-head plume -> drooping sunlit tip.
    final c1 = root + out * (archOut * 0.34) + vm.Vector3(0, height * 0.36, 0);
    final p1L = c1 - side * (baseW * 0.44);
    final p1R = c1 + side * (baseW * 0.44);

    final c2 = root + out * (archOut * 0.76) + vm.Vector3(0, height * 0.78, 0);
    final p2L = c2 - side * (baseW * 0.56);
    final p2R = c2 + side * (baseW * 0.56);

    final pTip = root + out * (archOut * 1.12) + vm.Vector3(0, height * 0.96, 0);

    final iRoot = builder.addVertex(
      position: root,
      normal: normal,
      uv: vm.Vector2(0.5, 0.0),
      color: colRoot,
    );
    final i1L = builder.addVertex(
      position: p1L,
      normal: normal,
      uv: vm.Vector2(0.0, 0.38),
      color: colMid,
    );
    final i1R = builder.addVertex(
      position: p1R,
      normal: normal,
      uv: vm.Vector2(1.0, 0.38),
      color: colMid,
    );
    final i2L = builder.addVertex(
      position: p2L,
      normal: normal,
      uv: vm.Vector2(0.0, 0.78),
      color: colPlume,
    );
    final i2R = builder.addVertex(
      position: p2R,
      normal: normal,
      uv: vm.Vector2(1.0, 0.78),
      color: colPlume,
    );
    final iTip = builder.addVertex(
      position: pTip,
      normal: normal,
      uv: vm.Vector2(0.5, 1.0),
      color: colTip,
    );

    builder
      ..addTriangle(iRoot, i1R, i1L)
      ..addTriangle(i1L, i1R, i2R)
      ..addTriangle(i1L, i2R, i2L)
      ..addTriangle(i2L, i2R, iTip);
  }

  return builder.build(computeTangents: false);
}

/// Builds a 6-frond sculpted arching tropical fern rosette (`0.42..0.64 m`
/// radius, 24 tris total) with tapered diamond/lanceolate blades, lush
/// deep-emerald root -> bright tropical-green mid -> sunlit lime-green tip
/// vertex colors, upward-biased organic normals, and valid `[0, 1]` UVs so
/// `grass.fmat` renders it with full hardware Early-Z and zero `discard`.
MeshData buildTropicalFernClusterMeshData() {
  final builder = _MeshDataBuilder();
  final rng = math.Random(29);
  const fronds = 6;

  final colRoot = vm.Vector4(0.018, 0.068, 0.016, 1.0);
  final colMid = vm.Vector4(0.048, 0.195, 0.036, 1.0);
  final colUpper = vm.Vector4(0.095, 0.255, 0.046, 1.0);
  final colTip = vm.Vector4(0.165, 0.335, 0.068, 1.0);

  for (var i = 0; i < fronds; i++) {
    final isOuter = i.isEven;
    final az = (i / fronds) * math.pi * 2.0 + (rng.nextDouble() - 0.5) * 0.26;
    final dirH = vm.Vector3(math.cos(az), 0.0, math.sin(az));
    final sideH = vm.Vector3(-math.sin(az), 0.0, math.cos(az));
    final reach = isOuter
        ? 0.54 + rng.nextDouble() * 0.08
        : 0.42 + rng.nextDouble() * 0.06;
    final archHeight = isOuter
        ? 0.24 + rng.nextDouble() * 0.04
        : 0.31 + rng.nextDouble() * 0.05;
    final maxHalfWidth = isOuter
        ? 0.145 + rng.nextDouble() * 0.02
        : 0.125 + rng.nextDouble() * 0.02;

    // 4-tri sculpted tapered/diamond arching frond with cupped edges and
    // upward-biased normals that catch directional light & subsurface glow.
    final p0 = dirH * 0.02;

    final r1 = reach * 0.34;
    final y1 = archHeight * math.sin(0.34 * math.pi * 0.78) + 0.014;
    final hw1 = maxHalfWidth * 0.92;
    final p1C = dirH * r1 + vm.Vector3(0.0, y1, 0.0);
    final p1L = p1C - sideH * hw1 - vm.Vector3(0.0, 0.014, 0.0);
    final p1R = p1C + sideH * hw1 - vm.Vector3(0.0, 0.014, 0.0);

    final r2 = reach * 0.68;
    final y2 = archHeight * math.sin(0.68 * math.pi * 0.78) + 0.010;
    final hw2 = maxHalfWidth * 0.74;
    final p2C = dirH * r2 + vm.Vector3(0.0, y2, 0.0);
    final p2L = p2C - sideH * hw2 - vm.Vector3(0.0, 0.010, 0.0);
    final p2R = p2C + sideH * hw2 - vm.Vector3(0.0, 0.010, 0.0);

    final y3 = archHeight * math.sin(math.pi * 0.78);
    final p3 = dirH * reach + vm.Vector3(0.0, y3, 0.0);

    final n0 = (vm.Vector3(0, 1, 0) * 0.92 + dirH * 0.24)..normalize();
    final n1L = (vm.Vector3(0, 1, 0) * 0.86 + dirH * 0.24 - sideH * 0.34)
      ..normalize();
    final n1R = (vm.Vector3(0, 1, 0) * 0.86 + dirH * 0.24 + sideH * 0.34)
      ..normalize();
    final n2L = (vm.Vector3(0, 1, 0) * 0.82 + dirH * 0.36 - sideH * 0.34)
      ..normalize();
    final n2R = (vm.Vector3(0, 1, 0) * 0.82 + dirH * 0.36 + sideH * 0.34)
      ..normalize();
    final n3 = (vm.Vector3(0, 1, 0) * 0.74 + dirH * 0.52)..normalize();

    final i0 = builder.addVertex(
      position: p0,
      normal: n0,
      uv: vm.Vector2(0.5, 0.0),
      color: colRoot,
    );
    final i1L = builder.addVertex(
      position: p1L,
      normal: n1L,
      uv: vm.Vector2(0.0, 0.34),
      color: colMid,
    );
    final i1R = builder.addVertex(
      position: p1R,
      normal: n1R,
      uv: vm.Vector2(1.0, 0.34),
      color: colMid,
    );
    final i2L = builder.addVertex(
      position: p2L,
      normal: n2L,
      uv: vm.Vector2(0.0, 0.68),
      color: colUpper,
    );
    final i2R = builder.addVertex(
      position: p2R,
      normal: n2R,
      uv: vm.Vector2(1.0, 0.68),
      color: colUpper,
    );
    final i3 = builder.addVertex(
      position: p3,
      normal: n3,
      uv: vm.Vector2(0.5, 1.0),
      color: colTip,
    );

    builder
      ..addTriangle(i0, i1R, i1L)
      ..addTriangle(i1L, i1R, i2R)
      ..addTriangle(i1L, i2R, i2L)
      ..addTriangle(i2L, i2R, i3);
  }

  return builder.build(computeTangents: false);
}

/// Builds a refined 3-blade coastal turf tuft (`0.35..0.56 m` tall, 9 tris)
/// compatible with `grass.fmat` (pure CPU [MeshData] twin of Super Ultra's
/// 3-blade lawn tuft).
MeshData buildCoastalTurfTuftMeshData() {
  final builder = _MeshDataBuilder();
  final rng = math.Random(13);
  final colBase = vm.Vector4(0.030, 0.072, 0.018, 1.0);
  final colMid = vm.Vector4(0.074, 0.188, 0.042, 1.0);
  final colTip = vm.Vector4(0.21, 0.31, 0.082, 1.0);

  for (var i = 0; i < 3; i++) {
    final angle = i * (2.0 * math.pi / 3.0) + rng.nextDouble() * 0.55;
    final out = vm.Vector3(math.cos(angle), 0, math.sin(angle));
    final side = vm.Vector3(-math.sin(angle), 0, math.cos(angle));
    final height = 0.35 + 0.21 * rng.nextDouble();
    final lean = 0.10 + 0.13 * rng.nextDouble();
    final width = 0.052 + 0.015 * rng.nextDouble();
    final root = out * (0.02 + 0.03 * rng.nextDouble());
    final normal = (vm.Vector3(0, 1, 0) * 0.82 + out * 0.34)..normalize();

    final bL = root - side * (width * 0.5);
    final bR = root + side * (width * 0.5);
    final mC = root + out * (lean * 0.38) + vm.Vector3(0, height * 0.52, 0);
    final mL = mC - side * (width * 0.35);
    final mR = mC + side * (width * 0.35);
    final tip = root + out * lean + vm.Vector3(0, height, 0);

    final a = builder.addVertex(
      position: bL,
      normal: normal,
      uv: vm.Vector2(0.0, 0.0),
      color: colBase,
    );
    final b = builder.addVertex(
      position: bR,
      normal: normal,
      uv: vm.Vector2(1.0, 0.0),
      color: colBase,
    );
    final c = builder.addVertex(
      position: mR,
      normal: normal,
      uv: vm.Vector2(1.0, 0.55),
      color: colMid,
    );
    final d = builder.addVertex(
      position: mL,
      normal: normal,
      uv: vm.Vector2(0.0, 0.55),
      color: colMid,
    );
    final e = builder.addVertex(
      position: tip,
      normal: normal,
      uv: vm.Vector2(0.5, 1.0),
      color: colTip,
    );
    builder
      ..addTriangle(a, b, c)
      ..addTriangle(a, c, d)
      ..addTriangle(d, c, e);
  }

  return builder.build(computeTangents: false);
}

// ---------------------------------------------------------------------------
// Internal pure-CPU mesh building helpers
// ---------------------------------------------------------------------------

class _MeshDataBuilder {
  final List<double> _positions = <double>[];
  final List<double> _normals = <double>[];
  final List<bool> _normalAuthored = <bool>[];
  final List<double> _uvs = <double>[];
  final List<double> _colors = <double>[];
  final List<int> _indices = <int>[];

  int get vertexCount => _positions.length ~/ 3;

  int addVertex({
    required vm.Vector3 position,
    vm.Vector3? normal,
    vm.Vector2? uv,
    vm.Vector4? color,
  }) {
    final idx = vertexCount;
    _positions
      ..add(position.x)
      ..add(position.y)
      ..add(position.z);
    if (normal != null) {
      _normalAuthored.add(true);
      final n = normal.length2 > 1e-10 ? normal.normalized() : vm.Vector3(0, 1, 0);
      _normals
        ..add(n.x)
        ..add(n.y)
        ..add(n.z);
    } else {
      _normalAuthored.add(false);
      _normals
        ..add(0.0)
        ..add(0.0)
        ..add(0.0);
    }
    final t = uv ?? vm.Vector2.zero();
    _uvs
      ..add(t.x)
      ..add(t.y);
    final c = color ?? vm.Vector4(1.0, 1.0, 1.0, 1.0);
    _colors
      ..add(c.x)
      ..add(c.y)
      ..add(c.z)
      ..add(c.w);
    return idx;
  }

  void addTriangle(int a, int b, int c) {
    _indices
      ..add(a)
      ..add(b)
      ..add(c);
  }

  MeshData build({
    bool generateSmoothNormals = false,
    bool computeTangents = true,
  }) {
    final posList = Float32List.fromList(_positions);
    final uvList = Float32List.fromList(_uvs);
    final colList = Float32List.fromList(_colors);
    final idxList = List<int>.of(_indices);
    final count = posList.length ~/ 3;

    final anyUnauthored = _normalAuthored.contains(false);
    Float32List normList;
    if (generateSmoothNormals || !_normalAuthored.contains(true)) {
      final built = MeshData.build(
        positions: posList,
        texCoords: uvList,
        colors: colList,
        indices: idxList,
      );
      normList = built.normals ?? Float32List(count * 3);
    } else if (!anyUnauthored) {
      normList = Float32List.fromList(_normals);
    } else {
      // Mixed mode: keep authored normals on flat faces, fill smooth generated
      // normals on any vertex added without an explicit normal.
      final generated = MeshData.build(
        positions: posList,
        indices: idxList,
      ).normals!;
      normList = Float32List.fromList(_normals);
      for (var v = 0; v < count; v++) {
        if (!_normalAuthored[v]) {
          normList[v * 3] = generated[v * 3];
          normList[v * 3 + 1] = generated[v * 3 + 1];
          normList[v * 3 + 2] = generated[v * 3 + 2];
        }
      }
    }

    // Ensure every normal is unit-length (guard zero-area degenerate faces).
    for (var v = 0; v < count; v++) {
      final i = v * 3;
      final nx = normList[i];
      final ny = normList[i + 1];
      final nz = normList[i + 2];
      final len = math.sqrt(nx * nx + ny * ny + nz * nz);
      if (len < 1e-5 || !len.isFinite) {
        normList[i] = 0.0;
        normList[i + 1] = 1.0;
        normList[i + 2] = 0.0;
      } else if ((len - 1.0).abs() > 1e-3) {
        normList[i] = nx / len;
        normList[i + 1] = ny / len;
        normList[i + 2] = nz / len;
      }
    }

    final tangents = computeTangents
        ? _computeTangents(posList, normList, uvList, idxList, count)
        : null;

    return MeshData(
      positions: posList,
      vertexCount: count,
      normals: normList,
      texCoords: uvList,
      colors: colList,
      tangents: tangents,
      indices: idxList,
    );
  }
}

Float32List _computeTangents(
  Float32List positions,
  Float32List normals,
  Float32List uvs,
  List<int> indices,
  int vertexCount,
) {
  final tan1 = Float32List(vertexCount * 3);
  final tan2 = Float32List(vertexCount * 3);

  for (var t = 0; t + 2 < indices.length; t += 3) {
    final i0 = indices[t];
    final i1 = indices[t + 1];
    final i2 = indices[t + 2];

    final x1 = positions[i1 * 3] - positions[i0 * 3];
    final y1 = positions[i1 * 3 + 1] - positions[i0 * 3 + 1];
    final z1 = positions[i1 * 3 + 2] - positions[i0 * 3 + 2];

    final x2 = positions[i2 * 3] - positions[i0 * 3];
    final y2 = positions[i2 * 3 + 1] - positions[i0 * 3 + 1];
    final z2 = positions[i2 * 3 + 2] - positions[i0 * 3 + 2];

    final s1 = uvs[i1 * 2] - uvs[i0 * 2];
    final t1 = uvs[i1 * 2 + 1] - uvs[i0 * 2 + 1];
    final s2 = uvs[i2 * 2] - uvs[i0 * 2];
    final t2 = uvs[i2 * 2 + 1] - uvs[i0 * 2 + 1];

    final det = s1 * t2 - s2 * t1;
    if (det.abs() < 1e-8) continue;
    final inv = 1.0 / det;

    final sx = (t2 * x1 - t1 * x2) * inv;
    final sy = (t2 * y1 - t1 * y2) * inv;
    final sz = (t2 * z1 - t1 * z2) * inv;

    final tx = (s1 * x2 - s2 * x1) * inv;
    final ty = (s1 * y2 - s2 * y1) * inv;
    final tz = (s1 * z2 - s2 * z1) * inv;

    for (final i in <int>[i0, i1, i2]) {
      tan1[i * 3] += sx;
      tan1[i * 3 + 1] += sy;
      tan1[i * 3 + 2] += sz;
      tan2[i * 3] += tx;
      tan2[i * 3 + 1] += ty;
      tan2[i * 3 + 2] += tz;
    }
  }

  final out = Float32List(vertexCount * 4);
  for (var v = 0; v < vertexCount; v++) {
    final nx = normals[v * 3];
    final ny = normals[v * 3 + 1];
    final nz = normals[v * 3 + 2];
    final tx = tan1[v * 3];
    final ty = tan1[v * 3 + 1];
    final tz = tan1[v * 3 + 2];

    // Gram-Schmidt orthogonalize T against N.
    final dot = nx * tx + ny * ty + nz * tz;
    var ox = tx - nx * dot;
    var oy = ty - ny * dot;
    var oz = tz - nz * dot;
    var len = math.sqrt(ox * ox + oy * oy + oz * oz);
    if (len < 1e-6 || !len.isFinite) {
      // Deterministic tangent fallback perpendicular to N.
      if (nx.abs() < 0.9) {
        ox = 0.0;
        oy = -nz;
        oz = ny;
      } else {
        ox = -ny;
        oy = nx;
        oz = 0.0;
      }
      len = math.sqrt(ox * ox + oy * oy + oz * oz);
      if (len < 1e-6) {
        ox = 1.0;
        oy = 0.0;
        oz = 0.0;
        len = 1.0;
      }
    }
    ox /= len;
    oy /= len;
    oz /= len;

    final cx = ny * tz - nz * ty;
    final cy = nz * tx - nx * tz;
    final cz = nx * ty - ny * tx;
    final w = (cx * tan2[v * 3] + cy * tan2[v * 3 + 1] + cz * tan2[v * 3 + 2]) < 0.0
        ? -1.0
        : 1.0;

    out[v * 4] = ox;
    out[v * 4 + 1] = oy;
    out[v * 4 + 2] = oz;
    out[v * 4 + 3] = w;
  }
  return out;
}

class _Icosphere {
  const _Icosphere(this.vertices, this.indices);
  final List<vm.Vector3> vertices;
  final List<int> indices;
}

_Icosphere _buildIcosphere({required int subdivisions}) {
  final phi = (1.0 + math.sqrt(5.0)) * 0.5;
  final verts = <vm.Vector3>[
    vm.Vector3(-1, phi, 0)..normalize(),
    vm.Vector3(1, phi, 0)..normalize(),
    vm.Vector3(-1, -phi, 0)..normalize(),
    vm.Vector3(1, -phi, 0)..normalize(),
    vm.Vector3(0, -1, phi)..normalize(),
    vm.Vector3(0, 1, phi)..normalize(),
    vm.Vector3(0, -1, -phi)..normalize(),
    vm.Vector3(0, 1, -phi)..normalize(),
    vm.Vector3(phi, 0, -1)..normalize(),
    vm.Vector3(phi, 0, 1)..normalize(),
    vm.Vector3(-phi, 0, -1)..normalize(),
    vm.Vector3(-phi, 0, 1)..normalize(),
  ];

  var indices = <int>[
    0, 11, 5, 0, 5, 1, 0, 1, 7, 0, 7, 10, 0, 10, 11,
    1, 5, 9, 5, 11, 4, 11, 10, 2, 10, 7, 6, 7, 1, 8,
    3, 9, 4, 3, 4, 2, 3, 2, 6, 3, 6, 8, 3, 8, 9,
    4, 9, 5, 2, 4, 11, 6, 2, 10, 8, 6, 7, 9, 8, 1,
  ];

  for (var s = 0; s < subdivisions; s++) {
    final midCache = <int, int>{};
    int midpoint(int a, int b) {
      final lo = math.min(a, b);
      final hi = math.max(a, b);
      final key = (lo << 16) | hi;
      final cached = midCache[key];
      if (cached != null) return cached;
      final m = (verts[lo] + verts[hi])..normalize();
      final idx = verts.length;
      verts.add(m);
      midCache[key] = idx;
      return idx;
    }

    final next = <int>[];
    for (var i = 0; i < indices.length; i += 3) {
      final a = indices[i];
      final b = indices[i + 1];
      final c = indices[i + 2];
      final ab = midpoint(a, b);
      final bc = midpoint(b, c);
      final ca = midpoint(c, a);
      next.addAll(<int>[
        a, ab, ca,
        b, bc, ab,
        c, ca, bc,
        ab, bc, ca,
      ]);
    }
    indices = next;
  }

  // Verify every triangle points outward from origin.
  for (var i = 0; i < indices.length; i += 3) {
    final a = verts[indices[i]];
    final b = verts[indices[i + 1]];
    final c = verts[indices[i + 2]];
    final fn = (b - a).cross(c - a);
    if (fn.dot(a + b + c) < 0) {
      final tmp = indices[i + 1];
      indices[i + 1] = indices[i + 2];
      indices[i + 2] = tmp;
    }
  }

  return _Icosphere(verts, indices);
}

void _addOvoidCoconut(
  _MeshDataBuilder builder, {
  required vm.Vector3 center,
  required double rx,
  required double ry,
  required double rz,
  required double phase,
  required vm.Vector4 color,
}) {
  const latSteps = 3;
  const lonSteps = 6;
  final start = builder.vertexCount;

  for (var lat = 0; lat <= latSteps; lat++) {
    final v = lat / latSteps;
    final theta = v * math.pi; // 0 = top pole, pi = bottom pole
    final sinT = math.sin(theta);
    final cosT = math.cos(theta);
    for (var lon = 0; lon <= lonSteps; lon++) {
      final u = lon / lonSteps;
      final phi = u * math.pi * 2.0;
      // Subtle botanical 3-lobed husk contour.
      final lobe = 1.0 + 0.045 * math.cos(3.0 * phi + phase) * sinT;
      final nx = sinT * math.cos(phi);
      final ny = cosT;
      final nz = sinT * math.sin(phi);
      final pos = vm.Vector3(
        center.x + nx * rx * lobe,
        center.y + ny * ry,
        center.z + nz * rz * lobe,
      );
      final normal = vm.Vector3(nx / rx, ny / ry, nz / rz)..normalize();
      final shade = 0.78 + 0.22 * (ny * 0.5 + 0.5);
      builder.addVertex(
        position: pos,
        normal: normal,
        uv: vm.Vector2(u, v),
        color: vm.Vector4(color.x * shade, color.y * shade, color.z * shade, 1.0),
      );
    }
  }

  final stride = lonSteps + 1;
  for (var lat = 0; lat < latSteps; lat++) {
    for (var lon = 0; lon < lonSteps; lon++) {
      final a = start + lat * stride + lon;
      final b = start + lat * stride + lon + 1;
      final c = start + (lat + 1) * stride + lon + 1;
      final d = start + (lat + 1) * stride + lon;
      // Top pole (lat == 0) and bottom pole (lat == latSteps - 1) emit single
      // non-degenerate triangles, mid bands emit full quads.
      if (lat > 0) {
        builder.addTriangle(a, b, c);
      }
      if (lat < latSteps - 1) {
        builder.addTriangle(a, c, d);
      }
    }
  }
}

void _addWeatheredPiling(
  _MeshDataBuilder builder, {
  required double x,
  required double z,
  required double bottomY,
  required double topY,
  required double radiusBottom,
  required double radiusTop,
  required int segments,
  required int seed,
  vm.Vector4? color,
}) {
  final rings = 3; // Slight weathered midsection & dark waterline zone.
  final height = math.max(topY - bottomY, 0.05);
  final starts = <int>[];
  for (var r = 0; r <= rings; r++) {
    final t = r / rings;
    final y = bottomY + height * t;
    final rad = radiusBottom + (radiusTop - radiusBottom) * t;
    // Salt-water darkened timber below waterline/splash zone, bleached above.
    final wetTint = _smoothstep(-0.70, 0.05, y);
    final baseCol = color ??
        vm.Vector4(
          0.42 + 0.44 * wetTint,
          0.39 + 0.41 * wetTint,
          0.34 + 0.37 * wetTint,
          1.0,
        );
    starts.add(builder.vertexCount);
    for (var s = 0; s <= segments; s++) {
      final u = s / segments;
      final phi = u * math.pi * 2.0;
      final wobble = 1.0 + 0.03 * math.sin(phi * 3.0 + seed + t * 4.0);
      final dx = math.cos(phi);
      final dz = -math.sin(phi);
      builder.addVertex(
        position: vm.Vector3(x + dx * rad * wobble, y, z + dz * rad * wobble),
        normal: vm.Vector3(dx, 0.0, dz),
        uv: vm.Vector2(u, t * math.max(1.0, height * 0.75)),
        color: baseCol,
      );
    }
  }
  for (var r = 0; r < rings; r++) {
    final r0 = starts[r];
    final r1 = starts[r + 1];
    for (var s = 0; s < segments; s++) {
      builder
        ..addTriangle(r0 + s, r0 + s + 1, r1 + s + 1)
        ..addTriangle(r0 + s, r1 + s + 1, r1 + s);
    }
  }
  // Slightly domed chamfered top cap so bollard tops read sculpted.
  final capCol = color ?? vm.Vector4(0.84, 0.78, 0.68, 1.0);
  final centerTop = builder.addVertex(
    position: vm.Vector3(x, topY + 0.018, z),
    normal: vm.Vector3(0, 1, 0),
    uv: vm.Vector2(0.5, 0.5),
    color: capCol,
  );
  final topRow = starts.last;
  for (var s = 0; s < segments; s++) {
    builder.addTriangle(topRow + s, topRow + s + 1, centerTop);
  }
}

void _addBeveledPlank(
  _MeshDataBuilder builder, {
  required vm.Vector3 center,
  required double lengthX,
  required double heightY,
  required double widthZ,
  required double tiltRoll,
  required vm.Vector4 color,
  required vm.Vector2 uvOffset,
}) {
  final hx = lengthX * 0.5;
  final hy = heightY * 0.5;
  final hz = widthZ * 0.5;
  final bevel = math.min(heightY * 0.28, widthZ * 0.14);
  final cosR = math.cos(tiltRoll);
  final sinR = math.sin(tiltRoll);

  vm.Vector3 xform(double lx, double ly, double lz) {
    final rx = lx * cosR - ly * sinR;
    final ry = lx * sinR + ly * cosR;
    return vm.Vector3(center.x + rx, center.y + ry, center.z + lz);
  }

  // 6-point cross-section in YZ (beveled top edges catch grazing sunlight!).
  final profile = <(double, double)>[
    (-hy, -hz), // 0: bottom-back
    (hy - bevel, -hz), // 1: side-back upper
    (hy, -hz + bevel), // 2: top-back bevel
    (hy, hz - bevel), // 3: top-front bevel
    (hy - bevel, hz), // 4: side-front upper
    (-hy, hz), // 5: bottom-front
  ];

  final leftPts = <vm.Vector3>[
    for (final (ly, lz) in profile) xform(-hx, ly, lz),
  ];
  final rightPts = <vm.Vector3>[
    for (final (ly, lz) in profile) xform(hx, ly, lz),
  ];

  // Sweep the 6 side faces along X with wood-grain U along lengthX.
  for (var i = 0; i < profile.length; i++) {
    final j = (i + 1) % profile.length;
    _addQuadFlat(
      builder,
      leftPts[i],
      leftPts[j],
      rightPts[j],
      rightPts[i],
      color,
      uSpan: 0.22,
      vSpan: lengthX * 0.55,
      uvOffset: uvOffset,
    );
  }
  // Left (-X) and right (+X) plank end caps.
  _addConvexPolygon(
    builder,
    points: leftPts.reversed.toList(),
    normal: vm.Vector3(-cosR, -sinR, 0),
    color: vm.Vector4(color.x * 0.82, color.y * 0.80, color.z * 0.76, 1.0),
  );
  _addConvexPolygon(
    builder,
    points: rightPts,
    normal: vm.Vector3(cosR, sinR, 0),
    color: vm.Vector4(color.x * 0.82, color.y * 0.80, color.z * 0.76, 1.0),
  );
}

void _addOrientedBeam(
  _MeshDataBuilder builder, {
  required vm.Vector3 center,
  required vm.Vector3 size,
  required vm.Vector4 color,
  double uvScale = 0.5,
}) {
  final hx = size.x * 0.5;
  final hy = size.y * 0.5;
  final hz = size.z * 0.5;

  final p000 = vm.Vector3(center.x - hx, center.y - hy, center.z - hz);
  final p100 = vm.Vector3(center.x + hx, center.y - hy, center.z - hz);
  final p110 = vm.Vector3(center.x + hx, center.y + hy, center.z - hz);
  final p010 = vm.Vector3(center.x - hx, center.y + hy, center.z - hz);
  final p001 = vm.Vector3(center.x - hx, center.y - hy, center.z + hz);
  final p101 = vm.Vector3(center.x + hx, center.y - hy, center.z + hz);
  final p111 = vm.Vector3(center.x + hx, center.y + hy, center.z + hz);
  final p011 = vm.Vector3(center.x - hx, center.y + hy, center.z + hz);

  final uX = size.x * uvScale;
  final uY = size.y * uvScale;
  final uZ = size.z * uvScale;

  // +Y top, -Y bottom, +Z front, -Z back, +X right, -X left (all CCW outward).
  _addQuadFlat(builder, p011, p111, p110, p010, color, uSpan: uX, vSpan: uZ);
  _addQuadFlat(builder, p000, p100, p101, p001, color, uSpan: uX, vSpan: uZ);
  _addQuadFlat(builder, p001, p101, p111, p011, color, uSpan: uX, vSpan: uY);
  _addQuadFlat(builder, p100, p000, p010, p110, color, uSpan: uX, vSpan: uY);
  _addQuadFlat(builder, p101, p100, p110, p111, color, uSpan: uZ, vSpan: uY);
  _addQuadFlat(builder, p000, p001, p011, p010, color, uSpan: uZ, vSpan: uY);
}

void _addConeCap(
  _MeshDataBuilder builder, {
  required vm.Vector3 center,
  required double radius,
  required double height,
  required int segments,
  required vm.Vector4 color,
}) {
  final apex = vm.Vector3(center.x, center.y + height, center.z);
  for (var s = 0; s < segments; s++) {
    final a0 = (s / segments) * math.pi * 2.0;
    final a1 = ((s + 1) / segments) * math.pi * 2.0;
    final p0 = vm.Vector3(
      center.x + math.cos(a0) * radius,
      center.y,
      center.z - math.sin(a0) * radius,
    );
    final p1 = vm.Vector3(
      center.x + math.cos(a1) * radius,
      center.y,
      center.z - math.sin(a1) * radius,
    );
    final fn = (p1 - p0).cross(apex - p0)..normalize();
    final i0 = builder.addVertex(
      position: p0,
      normal: fn,
      uv: vm.Vector2(s / segments, 0.0),
      color: color,
    );
    final i1 = builder.addVertex(
      position: p1,
      normal: fn,
      uv: vm.Vector2((s + 1) / segments, 0.0),
      color: color,
    );
    final iTop = builder.addVertex(
      position: apex,
      normal: fn,
      uv: vm.Vector2(0.5, 1.0),
      color: color,
    );
    builder.addTriangle(i0, i1, iTop);
  }
}

void _addLanternGlobe(
  _MeshDataBuilder builder, {
  required vm.Vector3 center,
  required double radiusBottom,
  required double radiusTop,
  required double height,
  required int segments,
  required vm.Vector4 color,
}) {
  final y0 = center.y - height * 0.5;
  final y1 = center.y + height * 0.5;
  final start = builder.vertexCount;
  for (var row = 0; row <= 1; row++) {
    final y = row == 0 ? y0 : y1;
    final rad = row == 0 ? radiusBottom : radiusTop;
    for (var s = 0; s <= segments; s++) {
      final u = s / segments;
      final phi = u * math.pi * 2.0;
      final dx = math.cos(phi);
      final dz = -math.sin(phi);
      builder.addVertex(
        position: vm.Vector3(center.x + dx * rad, y, center.z + dz * rad),
        normal: vm.Vector3(dx, 0.0, dz),
        uv: vm.Vector2(u, row.toDouble()),
        color: color,
      );
    }
  }
  final stride = segments + 1;
  for (var s = 0; s < segments; s++) {
    final a = start + s;
    final b = start + s + 1;
    final c = start + stride + s + 1;
    final d = start + stride + s;
    builder
      ..addTriangle(a, b, c)
      ..addTriangle(a, c, d);
  }
}

void _addRopeTorus(
  _MeshDataBuilder builder, {
  required vm.Vector3 center,
  required double majorRadius,
  required double minorRadius,
  required int majorSegs,
  required int minorSegs,
  required vm.Vector4 color,
}) {
  final start = builder.vertexCount;
  for (var i = 0; i <= majorSegs; i++) {
    final u = i / majorSegs;
    final theta = u * math.pi * 2.0;
    final cosT = math.cos(theta);
    final sinT = -math.sin(theta);
    for (var j = 0; j <= minorSegs; j++) {
      final v = j / minorSegs;
      final phi = v * math.pi * 2.0;
      final cosP = math.cos(phi);
      final sinP = math.sin(phi);
      final r = majorRadius + minorRadius * cosP;
      final px = center.x + r * cosT;
      final py = center.y + minorRadius * sinP;
      final pz = center.z + r * sinT;
      final n = vm.Vector3(cosP * cosT, sinP, cosP * sinT)..normalize();
      builder.addVertex(
        position: vm.Vector3(px, py, pz),
        normal: n,
        uv: vm.Vector2(u * 3.0, v),
        color: color,
      );
    }
  }
  final stride = minorSegs + 1;
  for (var i = 0; i < majorSegs; i++) {
    for (var j = 0; j < minorSegs; j++) {
      final a = start + i * stride + j;
      final b = start + (i + 1) * stride + j;
      final c = start + (i + 1) * stride + j + 1;
      final d = start + i * stride + j + 1;
      builder
        ..addTriangle(a, b, c)
        ..addTriangle(a, c, d);
    }
  }
}

void _addCatenaryRope(
  _MeshDataBuilder builder, {
  required vm.Vector3 start,
  required vm.Vector3 end,
  required double sag,
  required double radius,
  required int lengthSegs,
  required int radialSegs,
  required vm.Vector4 color,
}) {
  vm.Vector3 pointAt(double t) {
    final p = start + (end - start) * t;
    p.y -= sag * 4.0 * t * (1.0 - t);
    return p;
  }

  final baseIdx = builder.vertexCount;
  for (var i = 0; i <= lengthSegs; i++) {
    final t = i / lengthSegs;
    final c = pointAt(t);
    final prev = pointAt((t - 0.02).clamp(0.0, 1.0));
    final next = pointAt((t + 0.02).clamp(0.0, 1.0));
    final tan = (next - prev)..normalize();
    var right = tan.cross(vm.Vector3(0, 1, 0));
    if (right.length2 < 1e-6) {
      right = vm.Vector3(1, 0, 0);
    } else {
      right.normalize();
    }
    final up = right.cross(tan)..normalize();

    for (var s = 0; s <= radialSegs; s++) {
      final u = s / radialSegs;
      final phi = u * math.pi * 2.0;
      final dir = (right * math.cos(phi) + up * math.sin(phi))..normalize();
      builder.addVertex(
        position: c + dir * radius,
        normal: dir,
        uv: vm.Vector2(t * 4.0, u),
        color: color,
      );
    }
  }

  final stride = radialSegs + 1;
  for (var i = 0; i < lengthSegs; i++) {
    for (var s = 0; s < radialSegs; s++) {
      final a = baseIdx + i * stride + s;
      final b = baseIdx + i * stride + s + 1;
      final c = baseIdx + (i + 1) * stride + s + 1;
      final d = baseIdx + (i + 1) * stride + s;
      builder
        ..addTriangle(a, c, b)
        ..addTriangle(a, d, c);
    }
  }
}

void _addQuadFlat(
  _MeshDataBuilder builder,
  vm.Vector3 a,
  vm.Vector3 b,
  vm.Vector3 c,
  vm.Vector3 d,
  vm.Vector4 color, {
  double uSpan = 1.0,
  double vSpan = 1.0,
  vm.Vector2? uvOffset,
}) {
  final off = uvOffset ?? vm.Vector2.zero();
  var n = (b - a).cross(c - a);
  if (n.length2 > 1e-10) {
    n.normalize();
  } else {
    n = vm.Vector3(0, 1, 0);
  }
  final ia = builder.addVertex(
    position: a,
    normal: n,
    uv: vm.Vector2(off.x, off.y),
    color: color,
  );
  final ib = builder.addVertex(
    position: b,
    normal: n,
    uv: vm.Vector2(off.x + uSpan, off.y),
    color: color,
  );
  final ic = builder.addVertex(
    position: c,
    normal: n,
    uv: vm.Vector2(off.x + uSpan, off.y + vSpan),
    color: color,
  );
  final id = builder.addVertex(
    position: d,
    normal: n,
    uv: vm.Vector2(off.x, off.y + vSpan),
    color: color,
  );
  builder
    ..addTriangle(ia, ib, ic)
    ..addTriangle(ia, ic, id);
}

void _addConvexPolygon(
  _MeshDataBuilder builder, {
  required List<vm.Vector3> points,
  required vm.Vector3 normal,
  required vm.Vector4 color,
}) {
  if (points.length < 3) return;
  final n = normal.length2 > 1e-10 ? normal.normalized() : vm.Vector3(0, 1, 0);
  final idxs = <int>[];
  for (var i = 0; i < points.length; i++) {
    final t = i / points.length;
    idxs.add(
      builder.addVertex(
        position: points[i],
        normal: n,
        uv: vm.Vector2(0.5 + 0.4 * math.cos(t * math.pi * 2.0),
            0.5 + 0.4 * math.sin(t * math.pi * 2.0)),
        color: color,
      ),
    );
  }
  for (var i = 1; i < idxs.length - 1; i++) {
    builder.addTriangle(idxs[0], idxs[i], idxs[i + 1]);
  }
}

double _smoothstep(double edge0, double edge1, double x) {
  final t = ((x - edge0) / (edge1 - edge0)).clamp(0.0, 1.0);
  return t * t * (3.0 - 2.0 * t);
}
