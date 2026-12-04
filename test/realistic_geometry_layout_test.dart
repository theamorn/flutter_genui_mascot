import 'dart:math' as math;

import 'package:flutter_scene/scene.dart' show MeshData;
import 'package:flutter_test/flutter_test.dart';
import 'package:gen_ui/three_d/island/realistic/realistic_geometry.dart';
import 'package:gen_ui/three_d/island/realistic/realistic_layout.dart';
import 'package:vector_math/vector_math.dart' as vm;

void main() {
  void expectValidMeshData(
    MeshData mesh, {
    required String label,
    int? minTriangles,
    int? maxTriangles,
    bool requireUnitUvBounds = false,
  }) {
    expect(mesh.vertexCount, greaterThan(0), reason: '$label has vertices');
    expect(mesh.triangleCount, greaterThan(0), reason: '$label has triangles');
    if (minTriangles != null) {
      expect(
        mesh.triangleCount,
        greaterThanOrEqualTo(minTriangles),
        reason: '$label min triangles',
      );
    }
    if (maxTriangles != null) {
      expect(
        mesh.triangleCount,
        lessThanOrEqualTo(maxTriangles),
        reason: '$label max triangles',
      );
    }

    // All positions must be finite.
    expect(mesh.positions.length, mesh.vertexCount * 3);
    for (var i = 0; i < mesh.positions.length; i++) {
      expect(mesh.positions[i].isFinite, isTrue, reason: '$label pos[$i]');
    }

    // Normals must be present, finite, and unit length.
    final normals = mesh.normals;
    expect(normals, isNotNull, reason: '$label has normals');
    expect(normals!.length, mesh.vertexCount * 3);
    for (var v = 0; v < mesh.vertexCount; v++) {
      final nx = normals[v * 3];
      final ny = normals[v * 3 + 1];
      final nz = normals[v * 3 + 2];
      expect(nx.isFinite && ny.isFinite && nz.isFinite, isTrue);
      final len = math.sqrt(nx * nx + ny * ny + nz * nz);
      expect(len, inInclusiveRange(0.95, 1.05), reason: '$label normal[$v]');
    }

    // UVs must be present and finite; enforce [0, 1] where required.
    final uvs = mesh.texCoords;
    expect(uvs, isNotNull, reason: '$label has UVs');
    expect(uvs!.length, mesh.vertexCount * 2);
    for (var i = 0; i < uvs.length; i++) {
      expect(uvs[i].isFinite, isTrue, reason: '$label uv[$i]');
      if (requireUnitUvBounds) {
        expect(
          uvs[i],
          inInclusiveRange(-1e-4, 1.0 + 1e-4),
          reason: '$label uv[$i] in [0, 1]',
        );
      }
    }

    // Indices must be in bounds when indexed.
    final indices = mesh.indices;
    if (indices != null) {
      expect(indices.length % 3, 0, reason: '$label index triplet count');
      for (final idx in indices) {
        expect(idx, inInclusiveRange(0, mesh.vertexCount - 1));
      }
    }

    // Colors, when present, must be finite and length 4 * vertexCount.
    final colors = mesh.colors;
    if (colors != null) {
      expect(colors.length, mesh.vertexCount * 4);
      for (var i = 0; i < colors.length; i++) {
        expect(colors[i].isFinite, isTrue, reason: '$label color[$i]');
      }
    }

    // Tangents, when present, must be finite and unit xyz.
    final tangents = mesh.tangents;
    if (tangents != null) {
      expect(tangents.length, mesh.vertexCount * 4);
      for (var v = 0; v < mesh.vertexCount; v++) {
        final tx = tangents[v * 4];
        final ty = tangents[v * 4 + 1];
        final tz = tangents[v * 4 + 2];
        final tw = tangents[v * 4 + 3];
        expect(tx.isFinite && ty.isFinite && tz.isFinite && tw.isFinite, isTrue);
        final len = math.sqrt(tx * tx + ty * ty + tz * tz);
        expect(len, inInclusiveRange(0.95, 1.05), reason: '$label tangent[$v]');
      }
    }
  }

  group('Realistic coastal hero geometry', () {
    test('buildRealisticCoconutPalmParts produces curved trunk, V-folded fronds, and 5 coconuts', () {
      final palm = buildRealisticCoconutPalmParts(seed: 1);

      expect(palm.trunkHeight, inInclusiveRange(4.2, 6.2));
      expectValidMeshData(
        palm.trunk,
        label: 'palm.trunk',
        minTriangles: 140,
        maxTriangles: 240,
      );
      expectValidMeshData(
        palm.fronds,
        label: 'palm.fronds',
        minTriangles: 160,
        maxTriangles: 240,
        requireUnitUvBounds: true,
      );
      expectValidMeshData(
        palm.coconuts,
        label: 'palm.coconuts',
        minTriangles: 100,
        maxTriangles: 160,
        requireUnitUvBounds: true,
      );

      // Trunk should genuinely curve laterally (not a vertical cylinder).
      var maxLateralOffset = 0.0;
      var maxTrunkY = double.negativeInfinity;
      for (var v = 0; v < palm.trunk.vertexCount; v++) {
        final x = palm.trunk.positions[v * 3];
        final y = palm.trunk.positions[v * 3 + 1];
        final z = palm.trunk.positions[v * 3 + 2];
        maxLateralOffset = math.max(maxLateralOffset, math.sqrt(x * x + z * z));
        maxTrunkY = math.max(maxTrunkY, y);
      }
      expect(maxLateralOffset, greaterThan(0.55));
      expect(maxTrunkY, closeTo(palm.trunkHeight, 0.25));

      // Fronds should span full u in [0, 1] and v in [0, 1] for AlphaMode.mask cutout.
      final fUv = palm.fronds.texCoords!;
      var minU = double.infinity;
      var maxU = double.negativeInfinity;
      var minV = double.infinity;
      var maxV = double.negativeInfinity;
      for (var v = 0; v < palm.fronds.vertexCount; v++) {
        minU = math.min(minU, fUv[v * 2]);
        maxU = math.max(maxU, fUv[v * 2]);
        minV = math.min(minV, fUv[v * 2 + 1]);
        maxV = math.max(maxV, fUv[v * 2 + 1]);
      }
      expect(minU, closeTo(0.0, 1e-3));
      expect(maxU, closeTo(1.0, 1e-3));
      expect(minV, closeTo(0.0, 1e-3));
      expect(maxV, closeTo(1.0, 1e-3));

      // Trunk U wraps [0, 1] and V tiles >= 1.5 along height for bark PBR maps.
      final tUv = palm.trunk.texCoords!;
      var maxTrunkV = 0.0;
      for (var v = 0; v < palm.trunk.vertexCount; v++) {
        expect(tUv[v * 2], inInclusiveRange(-1e-4, 1.0 + 1e-4));
        maxTrunkV = math.max(maxTrunkV, tUv[v * 2 + 1]);
      }
      expect(maxTrunkV, greaterThanOrEqualTo(1.5));
    });

    test('buildCoastalBoulderMeshData produces 3 distinct sculpted boulder variants', () {
      final variants = <MeshData>[
        buildCoastalBoulderMeshData(variant: 0, seed: 11),
        buildCoastalBoulderMeshData(variant: 1, seed: 11),
        buildCoastalBoulderMeshData(variant: 2, seed: 11),
      ];

      final bounds = <(double, double, double)>[];
      for (var i = 0; i < variants.length; i++) {
        final mesh = variants[i];
        expectValidMeshData(
          mesh,
          label: 'boulder[$i]',
          minTriangles: 150,
          maxTriangles: 600,
          requireUnitUvBounds: true,
        );

        var minX = double.infinity;
        var maxX = double.negativeInfinity;
        var minY = double.infinity;
        var maxY = double.negativeInfinity;
        var minZ = double.infinity;
        var maxZ = double.negativeInfinity;
        for (var v = 0; v < mesh.vertexCount; v++) {
          final x = mesh.positions[v * 3];
          final y = mesh.positions[v * 3 + 1];
          final z = mesh.positions[v * 3 + 2];
          minX = math.min(minX, x);
          maxX = math.max(maxX, x);
          minY = math.min(minY, y);
          maxY = math.max(maxY, y);
          minZ = math.min(minZ, z);
          maxZ = math.max(maxZ, z);
        }
        // Flattened resting bottom sits near y = 0 so boulders anchor cleanly.
        expect(minY, inInclusiveRange(-0.06, 0.06));
        expect(maxY, greaterThan(0.55));
        bounds.add((maxX - minX, maxY - minY, maxZ - minZ));
      }

      // All 3 variants must have measurably distinct silhouettes.
      expect((bounds[0].$2 - bounds[1].$2).abs(), greaterThan(0.15));
      expect((bounds[0].$1 - bounds[2].$1).abs() + (bounds[0].$2 - bounds[2].$2).abs(), greaterThan(0.08));
    });

    test('buildWoodenDockParts builds anchored pier, ropes, and 2 coastal lanterns', () {
      final dock = buildWoodenDockParts();

      expectValidMeshData(dock.wood, label: 'dock.wood', minTriangles: 400, maxTriangles: 2200);
      expectValidMeshData(dock.ropes, label: 'dock.ropes', minTriangles: 100, maxTriangles: 1400);
      expectValidMeshData(
        dock.lanternGlass,
        label: 'dock.lanternGlass',
        minTriangles: 32,
        maxTriangles: 300,
      );
      expect(dock.lanternOffsets, hasLength(2));

      // Pilings must anchor down to y <= -2.35 m and pier must extend ~5.4 m along +Z.
      var minY = double.infinity;
      var maxY = double.negativeInfinity;
      var maxZ = double.negativeInfinity;
      for (var v = 0; v < dock.wood.vertexCount; v++) {
        final y = dock.wood.positions[v * 3 + 1];
        final z = dock.wood.positions[v * 3 + 2];
        minY = math.min(minY, y);
        maxY = math.max(maxY, y);
        maxZ = math.max(maxZ, z);
      }
      expect(minY, lessThanOrEqualTo(-2.35));
      expect(maxY, greaterThan(1.65));
      expect(maxZ, inInclusiveRange(5.1, 5.8));

      // Both lanterns sit elevated near the seaward pier head on opposite sides.
      expect(dock.lanternOffsets[0].x * dock.lanternOffsets[1].x, lessThan(0.0));
      for (final offset in dock.lanternOffsets) {
        expect(offset.y, greaterThan(1.2));
        expect(offset.z, greaterThan(4.2));
      }
    });

    test('buildMooredSkiffParts produces curved hull and painted trim', () {
      final skiff = buildMooredSkiffParts();

      expectValidMeshData(skiff.hull, label: 'skiff.hull', minTriangles: 200, maxTriangles: 700);
      expectValidMeshData(skiff.trim, label: 'skiff.trim', minTriangles: 60, maxTriangles: 500);

      var minZ = double.infinity;
      var maxZ = double.negativeInfinity;
      for (var v = 0; v < skiff.hull.vertexCount; v++) {
        final z = skiff.hull.positions[v * 3 + 2];
        minZ = math.min(minZ, z);
        maxZ = math.max(maxZ, z);
      }
      expect(maxZ - minZ, inInclusiveRange(2.3, 2.9));
    });

    test('buildHorizonArchipelagoMeshData places 5 islands within r = 140..380 m under 2,000 tris', () {
      final horizon = buildHorizonArchipelagoMeshData(seed: 53);

      expectValidMeshData(
        horizon,
        label: 'horizon',
        minTriangles: 800,
        maxTriangles: 1999,
      );
      expect(horizon.colors, isNotNull);
      expect(horizonBeaconPositions, hasLength(2));

      var minR = double.infinity;
      var maxR = double.negativeInfinity;
      var minY = double.infinity;
      var maxY = double.negativeInfinity;
      for (var v = 0; v < horizon.vertexCount; v++) {
        final x = horizon.positions[v * 3];
        final y = horizon.positions[v * 3 + 1];
        final z = horizon.positions[v * 3 + 2];
        final r = math.sqrt(x * x + z * z);
        minR = math.min(minR, r);
        maxR = math.max(maxR, r);
        minY = math.min(minY, y);
        maxY = math.max(maxY, y);
      }
      expect(minR, greaterThanOrEqualTo(140.0));
      expect(maxR, lessThanOrEqualTo(380.0));
      expect(minY, lessThan(-1.5));
      expect(maxY, greaterThan(18.0));

      for (final beacon in horizonBeaconPositions) {
        final br = math.sqrt(beacon.x * beacon.x + beacon.z * beacon.z);
        expect(br, inInclusiveRange(140.0, 380.0));
        expect(beacon.y, greaterThan(0.0));
      }
    });

    test('buildSeaOatTuftMeshData and buildTropicalFernClusterMeshData produce valid understory meshes', () {
      final seaOat = buildSeaOatTuftMeshData();
      expectValidMeshData(
        seaOat,
        label: 'seaOat',
        minTriangles: 12,
        maxTriangles: 24,
        requireUnitUvBounds: true,
      );
      expect(seaOat.triangleCount, equals(16));
      expect(seaOat.colors, isNotNull);
      var maxOatY = 0.0;
      for (var v = 0; v < seaOat.vertexCount; v++) {
        maxOatY = math.max(maxOatY, seaOat.positions[v * 3 + 1]);
      }
      expect(maxOatY, inInclusiveRange(0.50, 0.85));

      final fern = buildTropicalFernClusterMeshData();
      expectValidMeshData(
        fern,
        label: 'fern',
        minTriangles: 24,
        maxTriangles: 30,
        requireUnitUvBounds: true,
      );
      expect(fern.colors, isNotNull);
      var maxFernR = 0.0;
      var fernNormalYSum = 0.0;
      for (var v = 0; v < fern.vertexCount; v++) {
        final x = fern.positions[v * 3];
        final z = fern.positions[v * 3 + 2];
        maxFernR = math.max(maxFernR, math.sqrt(x * x + z * z));
        fernNormalYSum += fern.normals![v * 3 + 1];
        // Sculpted Early-Z fern vertex colors stay lush green-dominant.
        final r = fern.colors![v * 4];
        final g = fern.colors![v * 4 + 1];
        final b = fern.colors![v * 4 + 2];
        expect(g, greaterThan(r), reason: 'fern[$v] green > red');
        expect(g, greaterThan(b), reason: 'fern[$v] green > blue');
      }
      expect(maxFernR, inInclusiveRange(0.35, 0.72));
      expect(fernNormalYSum / fern.vertexCount, greaterThan(0.70));

      final turf = buildCoastalTurfTuftMeshData();
      expectValidMeshData(
        turf,
        label: 'turf',
        minTriangles: 9,
        maxTriangles: 12,
        requireUnitUvBounds: true,
      );
      expect(turf.triangleCount, equals(9));

      final buoy = buildCoastalBuoyMeshData();
      expectValidMeshData(
        buoy,
        label: 'buoy',
        minTriangles: 60,
        maxTriangles: 320,
      );
    });

    test('solid meshes maintain outward CCW triangle winding consistent with normals', () {
      void expectOutwardWinding(MeshData mesh, String label) {
        final indices = mesh.indices!;
        final pos = mesh.positions;
        final norms = mesh.normals!;
        var agreed = 0;
        var total = 0;
        for (var t = 0; t + 2 < indices.length; t += 3) {
          final i0 = indices[t];
          final i1 = indices[t + 1];
          final i2 = indices[t + 2];
          final a = vm.Vector3(pos[i0 * 3], pos[i0 * 3 + 1], pos[i0 * 3 + 2]);
          final b = vm.Vector3(pos[i1 * 3], pos[i1 * 3 + 1], pos[i1 * 3 + 2]);
          final c = vm.Vector3(pos[i2 * 3], pos[i2 * 3 + 1], pos[i2 * 3 + 2]);
          final fn = (b - a).cross(c - a);
          if (fn.length2 < 1e-12) continue;
          fn.normalize();
          final avgN = vm.Vector3(
            norms[i0 * 3] + norms[i1 * 3] + norms[i2 * 3],
            norms[i0 * 3 + 1] + norms[i1 * 3 + 1] + norms[i2 * 3 + 1],
            norms[i0 * 3 + 2] + norms[i1 * 3 + 2] + norms[i2 * 3 + 2],
          )..normalize();
          total++;
          if (fn.dot(avgN) > 0.2) agreed++;
        }
        expect(
          agreed / math.max(1, total),
          greaterThan(0.95),
          reason: '$label CCW winding agrees with outward vertex normals ($agreed/$total)',
        );
      }

      final palm = buildRealisticCoconutPalmParts(seed: 1);
      expectOutwardWinding(palm.trunk, 'palm.trunk');
      expectOutwardWinding(palm.fronds, 'palm.fronds');
      expectOutwardWinding(palm.coconuts, 'palm.coconuts');
      for (var v = 0; v < 3; v++) {
        expectOutwardWinding(buildCoastalBoulderMeshData(variant: v), 'boulder[$v]');
      }
      final dock = buildWoodenDockParts();
      expectOutwardWinding(dock.wood, 'dock.wood');
      expectOutwardWinding(dock.ropes, 'dock.ropes');
      expectOutwardWinding(dock.lanternGlass, 'dock.lanternGlass');
      final skiff = buildMooredSkiffParts();
      expectOutwardWinding(skiff.hull, 'skiff.hull');
      expectOutwardWinding(skiff.trim, 'skiff.trim');
      final horizon = buildHorizonArchipelagoMeshData(seed: 53);
      expectOutwardWinding(horizon, 'horizon');
      expectOutwardWinding(buildTropicalFernClusterMeshData(), 'fern');
      // Also confirm horizon archipelago normals point predominantly upward (+Y).
      var upSum = 0.0;
      for (var v = 0; v < horizon.vertexCount; v++) {
        upSum += horizon.normals![v * 3 + 1];
      }
      expect(upSum / horizon.vertexCount, greaterThan(0.45));
    });
  });

  group('Realistic world layout and foliage scatter', () {
    const seaLevel = -1.35;
    const coveAngle = 0.52;
    const bluffAngle = -2.35;

    double angleDiff(double a, double b) {
      var d = (a - b) % (2.0 * math.pi);
      if (d > math.pi) d -= 2.0 * math.pi;
      if (d < -math.pi) d += 2.0 * math.pi;
      return d.abs();
    }

    double smoothstep(double e0, double e1, double x) {
      final t = ((x - e0) / (e1 - e0)).clamp(0.0, 1.0);
      return t * t * (3.0 - 2.0 * t);
    }

    double rockiness(double theta) {
      final dBluff = angleDiff(theta, bluffAngle);
      return 1.0 - smoothstep(0.45, 1.15, dBluff);
    }

    double shorelineRadius(double theta) {
      final dCove = angleDiff(theta, coveAngle);
      final coveIndent = -1.1 * (1.0 - smoothstep(0.0, 0.85, dCove));
      final bluffBulge = 1.2 * rockiness(theta);
      return 12.2 + coveIndent + bluffBulge;
    }

    double dirtMask(double x, double z) {
      final p = vm.Vector2(x, z);
      final campfire = vm.Vector2(0.0, -0.45);
      final clearing = 1.0 - smoothstep(1.35, 2.2, (p - campfire).length);
      final trail = <vm.Vector2>[
        vm.Vector2(0.0, -0.45),
        vm.Vector2(1.3, -1.9),
        vm.Vector2(3.6, -4.3),
        vm.Vector2(5.0, -6.6),
        vm.Vector2(6.3, -8.2),
        vm.Vector2(7.6, -9.9),
      ];
      var nearest = double.infinity;
      for (var i = 0; i < trail.length - 1; i++) {
        final a = trail[i];
        final ab = trail[i + 1] - a;
        final t = ((p - a).dot(ab) / ab.length2).clamp(0.0, 1.0);
        nearest = math.min(nearest, (p - (a + ab * t)).length);
      }
      final path = 1.0 - smoothstep(0.42, 0.85, nearest);
      return math.max(clearing, path);
    }

    double duneMask(double x, double z) {
      final r = math.sqrt(x * x + z * z);
      final theta = math.atan2(z, x);
      final shore = shorelineRadius(theta);
      final ridgeCenter = shore - 3.6;
      final radial = math.exp(-math.pow((r - ridgeCenter) / 1.45, 2.0));
      final notRocky = 1.0 - rockiness(theta) * 0.85;
      final notTrail = 1.0 - dirtMask(x, z);
      return (radial * notRocky * notTrail).clamp(0.0, 1.0);
    }

    double heightAt(double x, double z) {
      final r = math.sqrt(x * x + z * z);
      if (r <= 3.6) return 0.0;
      final theta = math.atan2(z, x);
      final shore = shorelineRadius(theta);
      final rocky = rockiness(theta);
      if (r <= shore - 2.2) {
        final dune = 0.42 * duneMask(x, z);
        final bluff = 1.25 * rocky * smoothstep(4.5, 8.2, r) * (1.0 - smoothstep(shore - 3.2, shore - 1.5, r));
        return dune + bluff;
      }
      if (r <= shore) {
        final t = ((r - (shore - 2.2)) / 2.2).clamp(0.0, 1.0);
        return seaLevel * (t * t);
      }
      final d = r - shore;
      return seaLevel - 2.2 * (1.0 - math.exp(-d / 4.5));
    }

    test('buildRealisticWorldLayout places grounded palms, boulders, cove dock, skiffs, obstacles, and rainProps', () {
      final layout = buildRealisticWorldLayout(
        heightAt: heightAt,
        shorelineRadius: shorelineRadius,
        rockiness: rockiness,
        dirtMask: dirtMask,
        seaLevel: seaLevel,
        coveAngle: coveAngle,
      );

      expect(layout.palms.length, inInclusiveRange(12, 18));
      expect(layout.rocks.length, inInclusiveRange(16, 24));
      expect(layout.boats.length, greaterThanOrEqualTo(2));
      expect(layout.buoys.length, greaterThanOrEqualTo(2));

      // All palms strictly outside r = 3.8 m clearing, off trail, and grounded at heightAt - 0.08.
      for (final palm in layout.palms) {
        final x = palm.position.x;
        final z = palm.position.z;
        final r = math.sqrt(x * x + z * z);
        expect(r, greaterThan(3.8), reason: 'palm outside clearing');
        expect(dirtMask(x, z), lessThanOrEqualTo(0.18), reason: 'palm off trail');
        expect(
          palm.position.y,
          closeTo(heightAt(x, z) - 0.08, 1e-4),
          reason: 'palm grounded cleanly',
        );
        expect(heightAt(x, z), greaterThan(seaLevel + 0.35), reason: 'palm on dry land');
      }

      // All boulders strictly outside clearing, grounded at heightAt - 0.12, covering all 3 variants.
      final seenVariants = <int>{};
      var headlandRocks = 0;
      for (final rock in layout.rocks) {
        final x = rock.position.x;
        final z = rock.position.z;
        final r = math.sqrt(x * x + z * z);
        final theta = math.atan2(z, x);
        expect(r, greaterThan(3.8), reason: 'rock outside clearing');
        expect(dirtMask(x, z), lessThanOrEqualTo(0.18), reason: 'rock off trail');
        expect(
          rock.position.y,
          closeTo(heightAt(x, z) - 0.12, 1e-4),
          reason: 'rock grounded cleanly',
        );
        seenVariants.add(rock.variant);
        if (rockiness(theta) > 0.35) headlandRocks++;
      }
      expect(seenVariants, containsAll(<int>[0, 1, 2]));
      expect(headlandRocks, greaterThanOrEqualTo(8));

      // Dock positioned in the sunward crescent cove with deckY ≈ seaLevel + 0.65.
      final dockTheta = math.atan2(layout.dock.position.z, layout.dock.position.x);
      expect(angleDiff(dockTheta, coveAngle), lessThan(0.12));
      expect(layout.dock.position.y, inInclusiveRange(seaLevel + 0.50, seaLevel + 0.90));
      final dockR = math.sqrt(
        layout.dock.position.x * layout.dock.position.x +
            layout.dock.position.z * layout.dock.position.z,
      );
      expect(dockR, lessThan(shorelineRadius(coveAngle)));
      expect(heightAt(layout.dock.position.x, layout.dock.position.z), greaterThan(seaLevel));

      // Boats & buoys float cleanly outside the beach (r = shore + 3.5..6.5 m).
      for (final floating in [...layout.boats, ...layout.buoys]) {
        final theta = math.atan2(floating.position.z, floating.position.x);
        final r = math.sqrt(
          floating.position.x * floating.position.x +
              floating.position.z * floating.position.z,
        );
        final shore = shorelineRadius(theta);
        expect(r, inInclusiveRange(shore + 3.4, shore + 6.6));
        expect(floating.position.y, closeTo(seaLevel, 0.05));
      }

      // Obstacles include campfire + palms + boulders + dock shore posts.
      expect(
        layout.obstacles.any((o) => o.name == 'campfire'),
        isTrue,
      );
      expect(
        layout.obstacles.length,
        greaterThanOrEqualTo(1 + layout.palms.length + layout.rocks.length + 2),
      );
      expect(
        layout.rainProps.length,
        greaterThanOrEqualTo(layout.palms.length + layout.rocks.length),
      );
    });

    test('scatterRealisticFoliage stays within budget <= 2,800, grounded, dry, and clear of campfire clearing', () {
      final layout = buildRealisticWorldLayout(
        heightAt: heightAt,
        shorelineRadius: shorelineRadius,
        rockiness: rockiness,
        dirtMask: dirtMask,
        seaLevel: seaLevel,
        coveAngle: coveAngle,
      );

      final seamAnchors = <RealisticPropPlacement>[
        ...layout.palms,
        ...layout.rocks,
        layout.dock,
      ];

      final scatter = scatterRealisticFoliage(
        heightAt: heightAt,
        dirtMask: dirtMask,
        duneMask: duneMask,
        obstacles: layout.obstacles,
        seamAnchors: seamAnchors,
        seaLevel: seaLevel,
      );

      expect(scatter.totalTufts, lessThanOrEqualTo(2800));
      expect(scatter.totalTufts, greaterThanOrEqualTo(2200));
      expect(scatter.turf.length, inInclusiveRange(1200, 1600));
      expect(scatter.seaOats.length, inInclusiveRange(400, 750));
      expect(scatter.ferns.length, inInclusiveRange(250, 550));

      // Verify Early-Z mobile foliage triangle budget stays lean (< 35,000 tris
      // total across all 3 understory species, down from 73,220) and palm
      // alpha-discard fronds stay compact.
      final totalFoliageTriangles =
          scatter.turf.length * buildCoastalTurfTuftMeshData().triangleCount +
              scatter.seaOats.length * buildSeaOatTuftMeshData().triangleCount +
              scatter.ferns.length *
                  buildTropicalFernClusterMeshData().triangleCount;
      expect(
        totalFoliageTriangles,
        lessThan(35000),
        reason: 'total understory foliage triangles ($totalFoliageTriangles)',
      );
      final totalPalmFrondTriangles =
          layout.palms.length * buildRealisticCoconutPalmParts(seed: 1).fronds.triangleCount;
      expect(
        totalPalmFrondTriangles,
        lessThanOrEqualTo(3500),
        reason: 'total alpha-discard palm frond triangles ($totalPalmFrondTriangles)',
      );

      // Every single tuft across all 3 species must be grounded, strictly dry,
      // and outside the campfire clearing & dirt trail.
      for (final species in [
        ('turf', scatter.turf),
        ('seaOats', scatter.seaOats),
        ('ferns', scatter.ferns),
      ]) {
        for (final (transform, tint) in species.$2) {
          final pos = transform.getTranslation();
          final r = math.sqrt(pos.x * pos.x + pos.z * pos.z);
          final expectedY = heightAt(pos.x, pos.z);
          expect(
            pos.y,
            closeTo(expectedY, 1e-4),
            reason: '${species.$1} grounded at heightAt',
          );
          expect(
            expectedY,
            greaterThan(seaLevel + 0.30),
            reason: '${species.$1} strictly dry above shoreline',
          );
          expect(
            r,
            greaterThan(3.6),
            reason: '${species.$1} outside r = 3.6 m campfire clearing',
          );
          expect(
            dirtMask(pos.x, pos.z),
            lessThanOrEqualTo(0.18),
            reason: '${species.$1} off dirt trail',
          );
          expect(tint.x.isFinite && tint.y.isFinite && tint.z.isFinite && tint.w.isFinite, isTrue);
        }
      }

      // Sea oats should concentrate on the dune ridge (duneMask > 0.25).
      var oatsOnDunes = 0;
      for (final (transform, _) in scatter.seaOats) {
        final pos = transform.getTranslation();
        if (duneMask(pos.x, pos.z) > 0.25) oatsOnDunes++;
      }
      expect(oatsOnDunes / scatter.seaOats.length, greaterThan(0.85));

      // Ferns should nestle around seam anchors (palms, boulders, dock posts).
      var fernsNearAnchors = 0;
      for (final (transform, _) in scatter.ferns) {
        final pos = transform.getTranslation();
        var minDist = double.infinity;
        for (final anchor in seamAnchors) {
          final dx = pos.x - anchor.position.x;
          final dz = pos.z - anchor.position.z;
          minDist = math.min(minDist, math.sqrt(dx * dx + dz * dz));
        }
        if (minDist <= 1.35) fernsNearAnchors++;
      }
      expect(fernsNearAnchors / scatter.ferns.length, greaterThan(0.90));
    });
  });
}
