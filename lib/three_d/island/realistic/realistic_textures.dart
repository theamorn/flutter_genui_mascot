/// CC0 photogrammetry texture asset constants, pure-CPU seamless cloud/mask
/// bakers, botanical palm/fern frond cutout generators, and the 32³ tropical
/// cinema `.cube` 3D LUT generator for Super Ultra Realistic Island Mode.
///
/// Pure Dart and completely free of `flutter_gpu` imports so all bakers can
/// run on background isolates (`compute`) and headless `flutter test`.
library;

import 'dart:math' as math;
import 'dart:typed_data';

import '../super_ultra/procedural_textures.dart';

// ---------------------------------------------------------------- asset paths

/// CC0 Poly Haven 1K beach sand diffuse albedo (`aerial_beach_01`).
const String kRealisticSandAlbedoAsset =
    'assets/textures/realistic/sand_albedo.jpg';

/// CC0 Poly Haven 1K beach sand OpenGL normal map (`aerial_beach_01`).
const String kRealisticSandNormalAsset =
    'assets/textures/realistic/sand_normal.jpg';

/// CC0 Poly Haven 1K weathered coastal cliff rock diffuse (`rock_face_03`).
const String kRealisticRockAlbedoAsset =
    'assets/textures/realistic/rock_albedo.jpg';

/// CC0 Poly Haven 1K weathered coastal cliff rock OpenGL normal (`rock_face_03`).
const String kRealisticRockNormalAsset =
    'assets/textures/realistic/rock_normal.jpg';

/// CC0 Poly Haven 1K lush coastal turf/grass diffuse (`aerial_grass_rock`).
const String kRealisticGrassAlbedoAsset =
    'assets/textures/realistic/grass_albedo.jpg';

/// CC0 Poly Haven 1K ringed coconut palm bark diffuse (`palm_tree_bark`).
const String kRealisticBarkAlbedoAsset =
    'assets/textures/realistic/bark_albedo.jpg';

/// CC0 Poly Haven 1K ringed coconut palm bark OpenGL normal (`palm_tree_bark`).
const String kRealisticBarkNormalAsset =
    'assets/textures/realistic/bark_normal.jpg';

/// CC0 Poly Haven 1K weathered wooden pier planks diffuse (`weathered_planks`).
const String kRealisticWoodAlbedoAsset =
    'assets/textures/realistic/wood_albedo.jpg';

/// CC0 Poly Haven 1K weathered wooden pier planks OpenGL normal (`weathered_planks`).
const String kRealisticWoodNormalAsset =
    'assets/textures/realistic/wood_normal.jpg';

/// 32³ sRGB display-referred `.cube` 3D LUT tuned for AgX tropical coasts.
const String kRealisticCinemaLutAsset = 'assets/luts/tropical_cinema.cube';

// --------------------------------------------------------------- baked bundle

/// All procedural RGBA8 textures baked for Realistic mode in one isolate hop.
class RealisticBakedTextureSet {
  const RealisticBakedTextureSet({
    required this.cloudMap,
    required this.masksCloud,
    required this.palmFrondAlbedo,
    required this.palmFrondNormal,
    required this.fernFrondAlbedo,
  });

  /// Seamless tileable 256×256 RGBA8 cloud atlas:
  /// - `R`: cumulus cloud density
  /// - `G`: Worley billowing edge erosion detail
  /// - `B`: high-altitude wispy cirrus streaks
  /// - `A`: macro weather / cloud coverage modulation
  final PixelImage cloudMap;

  /// Seamless tileable 256×256 RGBA8 combined terrain mask & cloud shadow map
  /// keeping `island_ground_realistic.fmat` within Metal's 7-custom-sampler cap:
  /// - `R`: rock cracks / micro-bump
  /// - `G`: coastal bubble foam / micro-speckle
  /// - `B`: underwater caustics web
  /// - `A`: drifting cloud shadow coverage
  final PixelImage masksCloud;

  /// 512×512 RGBA8 pinnate coconut palm frond albedo + cutout alpha (`AlphaMode.mask`).
  final PixelImage palmFrondAlbedo;

  /// 512×512 RGBA8 matching tangent-space normal map with leaflet rib/pleat relief.
  final PixelImage palmFrondNormal;

  /// 256×256 RGBA8 serrated tropical fern frond albedo + cutout alpha (`AlphaMode.mask`).
  final PixelImage fernFrondAlbedo;
}

/// Bakes the full Realistic procedural texture set. Top-level with a single
/// argument so it can be handed directly to Flutter's `compute(...)`.
RealisticBakedTextureSet generateRealisticBakedTextures(int seed) {
  final cloud = generateRealisticCloudMap(seed: seed + 41);
  final groundMasks = generateGroundMasks(seed: seed + 37);
  final masksCloud = _combineMasksAndCloud(
    groundMasks: groundMasks,
    cloudMap: cloud,
    foamSeed: seed + 53,
  );
  final palm = generatePalmFrondTextures(seed: seed + 17);
  final fern = generateFernFrondTexture(seed: seed + 23);
  return RealisticBakedTextureSet(
    cloudMap: cloud,
    masksCloud: masksCloud,
    palmFrondAlbedo: palm.albedo,
    palmFrondNormal: palm.normal,
    fernFrondAlbedo: fern,
  );
}

// ------------------------------------------------------------ cloud & masks

/// Bakes a seamless tileable RGBA8 cloud map sampled by `island_sky_realistic.fmat`
/// and `ocean_realistic.fmat`:
/// - `R`: trade-wind cumulus density (Perlin-Worley hybrid)
/// - `G`: crisp Worley billowing edge erosion detail
/// - `B`: high-altitude wind-sheared wispy cirrus streaks
/// - `A`: smooth macro weather / cloud coverage envelope
PixelImage generateRealisticCloudMap({int size = 256, int seed = 41}) {
  final baseNoise = TileableNoise(seed);
  final detailNoise = TileableNoise(seed + 101);
  final cirrusNoise = TileableNoise(seed + 211);
  final pixels = Uint8List(size * size * 4);

  for (var y = 0; y < size; y++) {
    final v = y / size;
    for (var x = 0; x < size; x++) {
      final u = x / size;

      // Smooth periodic domain warp for natural billowing flow.
      final warpU = u + 0.045 * baseNoise.fbm(u, v, period: 3, octaves: 3);
      final warpV =
          v + 0.045 * detailNoise.fbm(u + 0.31, v + 0.67, period: 3, octaves: 3);

      // R: Cumulus density — Perlin-Worley cauliflower clouds with clear gaps.
      final perlinMacro =
          0.5 + 0.5 * baseNoise.fbm(warpU, warpV, period: 3, octaves: 4);
      final wCoarse =
          1.0 - (baseNoise.worley(warpU, warpV, cells: 4).f1 * 1.15).clamp(0.0, 1.0);
      final wMid = 1.0 -
          (detailNoise.worley(warpU, warpV, cells: 8).f1 * 1.20).clamp(0.0, 1.0);
      final rawCumulus = 0.54 * perlinMacro + 0.30 * wCoarse + 0.16 * wMid;
      final cumulus = _smoothstep(0.32, 0.78, rawCumulus);

      // G: Crisp billowing Worley edge detail for sunlit lobe erosion.
      final wFine1 = 1.0 -
          (detailNoise.worley(u, v, cells: 10).f1 * 1.22).clamp(0.0, 1.0);
      final wFine2 = 1.0 -
          (baseNoise.worley(u + 0.17, v + 0.43, cells: 18).f1 * 1.25)
              .clamp(0.0, 1.0);
      final fbmFine = 0.5 + 0.5 * detailNoise.fbm(u, v, period: 12, octaves: 3);
      final billow = _smoothstep(
        0.18,
        0.86,
        0.48 * wFine1 + 0.32 * wFine2 + 0.20 * fbmFine,
      );

      // B: High-altitude wispy cirrus streaks using integer-periodic wind shear
      // `(u + 2v, 2u - v)` so every tile wraps with zero seam.
      final cWarp = 0.08 * cirrusNoise.fbm(u, v, period: 3, octaves: 2);
      final shearU = u + 2.0 * v + cWarp;
      final shearV = 2.0 * u - v - cWarp * 0.7;
      final streakBase = cirrusNoise.fbm(shearU, shearV, period: 3, octaves: 4);
      final filaments = math
          .pow((1.0 - streakBase.abs() * 1.65).clamp(0.0, 1.0), 1.6)
          .toDouble();
      final cirrusEnvelope = _smoothstep(
        0.34,
        0.74,
        0.5 + 0.5 * cirrusNoise.fbm(u + 0.5, v + 0.2, period: 2, octaves: 3),
      );
      final cirrus = (filaments * cirrusEnvelope * 1.15).clamp(0.0, 1.0);

      // A: Smooth macro weather coverage modulation for cloud decks & shadows.
      final macroLow =
          0.5 + 0.5 * baseNoise.fbm(u + 0.19, v + 0.73, period: 2, octaves: 3);
      final macroMed =
          0.5 + 0.5 * detailNoise.fbm(u, v, period: 4, octaves: 2);
      final coverage = _smoothstep(0.20, 0.82, 0.65 * macroLow + 0.35 * macroMed);

      final idx = (y * size + x) * 4;
      pixels[idx] = _toByte(cumulus);
      pixels[idx + 1] = _toByte(billow);
      pixels[idx + 2] = _toByte(cirrus);
      pixels[idx + 3] = _toByte(coverage);
    }
  }
  return PixelImage(pixels, size, size);
}

/// Bakes the seamless tileable RGBA8 `masks_cloud` texture sampled by
/// `island_ground_realistic.fmat`:
/// - `R`: rock cracks / micro-bump (reused from [generateGroundMasks])
/// - `G`: coastal bubble foam lace & fine micro-speckle
/// - `B`: underwater caustics web (reused from [generateGroundMasks])
/// - `A`: drifting cloud shadow coverage matched to [generateRealisticCloudMap]
PixelImage generateRealisticMasksCloud({
  int size = 256,
  int seed = 37,
  int cloudSeed = 41,
}) {
  final groundMasks = generateGroundMasks(size: size, seed: seed);
  final cloudMap = generateRealisticCloudMap(size: size, seed: cloudSeed);
  return _combineMasksAndCloud(
    groundMasks: groundMasks,
    cloudMap: cloudMap,
    foamSeed: seed + 16,
  );
}

PixelImage _combineMasksAndCloud({
  required PixelImage groundMasks,
  required PixelImage cloudMap,
  required int foamSeed,
}) {
  final size = groundMasks.width;
  final foamNoise = TileableNoise(foamSeed);
  final pixels = Uint8List(size * size * 4);

  for (var y = 0; y < size; y++) {
    final v = y / size;
    for (var x = 0; x < size; x++) {
      final u = x / size;
      final idx = (y * size + x) * 4;

      // R: rock cracks / micro-bump from Super Ultra's free-end Worley cracks.
      final crack = groundMasks.pixels[idx];

      // G: coastal bubble foam lace + fine grain speckle so shoreline surf
      // foam and sand micro-speckle share one rich linear channel.
      final speckle = groundMasks.pixels[idx + 1] / 255.0;
      final foamCells = foamNoise.worley(u, v, cells: 14);
      final foamLace = _smoothstep(0.18, 0.02, foamCells.f2 - foamCells.f1);
      final foamFine =
          1.0 - (foamNoise.worley(u, v, cells: 28).f1 * 1.4).clamp(0.0, 1.0);
      final foamCombined = (0.48 * speckle + 0.36 * foamLace + 0.16 * foamFine)
          .clamp(0.0, 1.0);

      // B: underwater caustics web.
      final caustics = groundMasks.pixels[idx + 2];

      // A: drifting cloud shadow density (cumulus core softened by macro deck).
      final cumulus = cloudMap.pixels[idx] / 255.0;
      final coverage = cloudMap.pixels[idx + 3] / 255.0;
      final shadowDensity =
          _smoothstep(0.16, 0.86, 0.68 * cumulus + 0.32 * coverage);

      pixels[idx] = crack;
      pixels[idx + 1] = _toByte(foamCombined);
      pixels[idx + 2] = caustics;
      pixels[idx + 3] = _toByte(shadowDensity);
    }
  }
  return PixelImage(pixels, size, size);
}

// -------------------------------------------------------- botanical fronds

class _LeafletSpec {
  const _LeafletSpec({
    required this.v0,
    required this.vMin,
    required this.vMax,
    required this.length,
    required this.sweep,
    required this.arch,
    required this.halfWidth,
    required this.hueShift,
    required this.lobeCount,
  });

  final double v0;
  final double vMin;
  final double vMax;
  final double length;
  final double sweep;
  final double arch;
  final double halfWidth;
  final double hueShift;
  final double lobeCount;
}

/// Generates a botanical pinnate coconut palm frond (`albedo` RGBA8 with cutout
/// alpha + matching tangent-space `normal` RGBA8 with V-folded leaflet rib
/// relief) ready for `AlphaMode.mask` / `alpha_to_coverage` foliage cards.
///
/// UV convention: `v = 0` is the petiole/stem base at the palm crown, `v = 1`
/// is the tapering frond tip, and `u = 0.5` follows the central midrib rachis.
({PixelImage albedo, PixelImage normal}) generatePalmFrondTextures({
  int size = 512,
  int seed = 17,
}) {
  final rng = math.Random(seed);
  final grainNoise = TileableNoise(seed + 71);

  const pairCount = 24;
  final leftLeaflets = <_LeafletSpec>[];
  final rightLeaflets = <_LeafletSpec>[];

  for (var i = 0; i < pairCount; i++) {
    final t = i / (pairCount - 1);
    // Natural coconut frond silhouette: short basal pinnae, lush broad mid-span,
    // gracefully tapering feathered apex.
    final baseRamp = _smoothstep(0.0, 0.20, t);
    final tipTaper =
        math.pow(1.0 - ((t - 0.44) / 0.56).clamp(0.0, 1.0), 0.65).toDouble();
    final spanEnvelope =
        (0.18 + 0.33 * baseRamp) * tipTaper + 0.055 * (1.0 - t);

    for (var side = 0; side < 2; side++) {
      final sideOffset = side == 0 ? 0.0 : 0.008;
      final v0 = (0.055 + 0.865 * t + sideOffset + (rng.nextDouble() - 0.5) * 0.005)
          .clamp(0.045, 0.94);
      final rawLen = spanEnvelope * (0.94 + 0.12 * rng.nextDouble());
      final length = rawLen.clamp(0.065, 0.475);
      // Forward sweep steepens toward the apex, damped near v = 1 so tips stay inside UV.
      final maxDeltaV = math.max(0.03, 0.98 - v0);
      final desiredSweep = 0.14 + 0.46 * t;
      final desiredArch = 0.09 + 0.05 * (1.0 - t);
      final totalForward = length * (desiredSweep + desiredArch);
      final damp = totalForward > maxDeltaV ? maxDeltaV / totalForward : 1.0;
      final sweep = desiredSweep * damp;
      final arch = desiredArch * damp;
      // Lush perpendicular half-width (~35-45% overall frond fill with crisp sunlit gaps).
      final halfW = (0.0155 * (0.72 + 0.34 * math.sin(t * math.pi)) +
              0.0012 * (rng.nextDouble() - 0.5))
          .clamp(0.009, 0.0178);

      final spec = _LeafletSpec(
        v0: v0,
        vMin: v0 - halfW * 1.8 - 0.012,
        vMax: v0 + length * (sweep + arch) + halfW * 1.8 + 0.012,
        length: length,
        sweep: sweep,
        arch: arch,
        halfWidth: halfW,
        hueShift: (rng.nextDouble() - 0.5) * 0.14,
        lobeCount: 0.0,
      );
      if (side == 0) {
        leftLeaflets.add(spec);
      } else {
        rightLeaflets.add(spec);
      }
    }
  }

  final albedo = Uint8List(size * size * 4);
  final heights = Float64List(size * size);
  final maskAlpha = Float64List(size * size);
  final aa = 1.8 / size;

  // Edge-padded lush palm green for transparent pixels so GPU bilinear filtering
  // and mipmaps never bleed dark black halos onto feathered leaflet edges.
  const padR = 42;
  const padG = 116;
  const padB = 22;

  for (var py = 0; py < size; py++) {
    final v = (py + 0.5) / size;
    final midX = 0.5 + 0.009 * math.sin(v * math.pi * 1.15);
    final rachisHalfW = (0.020 * (1.0 - 0.78 * v) + 0.0032) *
        _smoothstep(0.0, 0.018, v) *
        (1.0 - _smoothstep(0.955, 0.992, v));

    for (var px = 0; px < size; px++) {
      final u = (px + 0.5) / size;
      final idx = py * size + px;
      final p = idx * 4;

      final signedDx = u - midX;
      final dx = signedDx.abs();
      final isLeft = signedDx < 0.0;
      final leaflets = isLeft ? leftLeaflets : rightLeaflets;

      // 1. Evaluate central woody midrib (rachis).
      var bestAlpha = 0.0;
      var bestHeight = 0.0;
      var isRachis = false;
      var bestS = 0.0;
      var bestQ = 1.0;
      var bestHue = 0.0;

      if (rachisHalfW > 0.0 && dx < rachisHalfW + aa) {
        final rAlpha = 1.0 - _smoothstep(rachisHalfW - aa, rachisHalfW + aa, dx);
        if (rAlpha > 0.0) {
          final q = (dx / math.max(rachisHalfW, 1e-4)).clamp(0.0, 1.0);
          bestAlpha = rAlpha;
          bestHeight = 1.15 * math.sqrt(math.max(0.0, 1.0 - q * q));
          isRachis = rAlpha > 0.5;
          bestQ = q;
        }
      }

      // 2. Evaluate nearby arched pinnate leaflets on this side.
      for (var i = 0; i < leaflets.length; i++) {
        final lf = leaflets[i];
        if (v < lf.vMin || v > lf.vMax || dx > lf.length + aa) {
          continue;
        }
        final s = (dx / lf.length).clamp(0.0, 1.0);
        final vCenter = lf.v0 + lf.length * (lf.sweep * s + lf.arch * s * s);
        final slope = lf.sweep + 2.0 * lf.arch * s;
        final invSec = 1.0 / math.sqrt(1.0 + slope * slope);
        // Lanceolate blade profile: slightly cinched at rachis, full lush
        // blade through mid-span, crisp tapered spear point at outer tip.
        final basePinch = 0.72 + 0.28 * _smoothstep(0.0, 0.12, s);
        final tipPoint = math.pow(1.0 - s, 0.46).toDouble();
        final localHalfW = lf.halfWidth * basePinch * tipPoint;
        if (localHalfW <= 1e-4) {
          continue;
        }
        final perpDist = (v - vCenter).abs() * invSec;
        if (perpDist < localHalfW + aa) {
          final edgeAlpha =
              1.0 - _smoothstep(localHalfW - aa, localHalfW + aa, perpDist);
          final tipAlpha =
              1.0 - _smoothstep(lf.length - aa * 2.0, lf.length + aa, dx);
          final a = edgeAlpha * tipAlpha;
          if (a > bestAlpha * 0.98) {
            final q = (perpDist / localHalfW).clamp(0.0, 1.0);
            // Reduplicate V-folded palm leaflet cross-section: raised sharp
            // midvein at q=0 sloping to blade margins at q=1, plus fine pleats.
            final vFold = 1.0 - 0.78 * q;
            final veinRipple = 0.055 * math.sin(q * math.pi * 5.0) * (1.0 - q);
            final h = (0.28 + 0.62 * vFold + veinRipple) *
                (0.55 + 0.45 * (1.0 - 0.4 * s));
            if (a > bestAlpha) {
              bestAlpha = a;
            }
            if (!isRachis || h > bestHeight) {
              bestHeight = math.max(bestHeight, h);
              if (!isRachis) {
                bestS = s;
                bestQ = q;
                bestHue = lf.hueShift;
              }
            }
          }
        }
      }

      // Snap near-zero margin alpha cleanly to 0 for crisp AlphaMode.mask cutout.
      final finalAlpha = bestAlpha < 0.04 ? 0.0 : bestAlpha.clamp(0.0, 1.0);
      maskAlpha[idx] = finalAlpha;
      heights[idx] = finalAlpha > 0.0 ? bestHeight : 0.0;

      if (finalAlpha == 0.0) {
        albedo[p] = padR;
        albedo[p + 1] = padG;
        albedo[p + 2] = padB;
        albedo[p + 3] = 0;
      } else {
        final micro =
            0.5 + 0.5 * grainNoise.fbm(u * 4.0, v * 4.0, period: 16, octaves: 2);
        double r;
        double g;
        double b;
        if (isRachis) {
          // Sunlit woody olive-gold central rachis fading fresher toward tip.
          final stemShade = 0.76 + 0.24 * (1.0 - bestQ * bestQ);
          final tipGreen = _smoothstep(0.25, 0.90, v);
          r = (0.43 - 0.16 * tipGreen + 0.05 * micro) * stemShade;
          g = (0.49 + 0.07 * tipGreen + 0.05 * micro) * stemShade;
          b = (0.16 - 0.04 * tipGreen + 0.03 * micro) * stemShade;
        } else {
          // Lush sunlit tropical coconut palm green: deeper chlorophyll near
          // rachis, warm luminous yellow-green along raised midvein & sunlit tips.
          final midveinGlow = math.pow(1.0 - bestQ, 2.4).toDouble();
          final sunTip = _smoothstep(0.18, 0.95, bestS);
          final striation = 0.04 * math.sin(bestQ * math.pi * 6.0);
          r = 0.115 +
              0.115 * sunTip +
              0.095 * midveinGlow +
              0.045 * bestHue +
              0.03 * micro +
              striation;
          g = 0.345 +
              0.165 * sunTip +
              0.115 * midveinGlow +
              0.05 * bestHue +
              0.04 * micro +
              striation;
          b = 0.058 +
              0.045 * sunTip +
              0.035 * midveinGlow +
              0.015 * micro;
          // Subtle warm sun-kissed drying right at very tips of a few leaflets.
          if (bestHue > 0.03 && bestS > 0.80) {
            final dryTip = _smoothstep(0.80, 1.0, bestS) * (bestHue * 5.0);
            r += 0.14 * dryTip;
            g += 0.07 * dryTip;
          }
        }
        albedo[p] = _toByte(r);
        albedo[p + 1] = _toByte(g);
        albedo[p + 2] = _toByte(b);
        albedo[p + 3] = _toByte(finalAlpha);
      }
    }
  }

  // Bake matching tangent-space normal map from the frond heightfield.
  final normal = Uint8List(size * size * 4);
  const strength = 5.5;
  double hAt(int x, int y) {
    final cx = x.clamp(0, size - 1);
    final cy = y.clamp(0, size - 1);
    return heights[cy * size + cx];
  }

  for (var py = 0; py < size; py++) {
    for (var px = 0; px < size; px++) {
      final idx = py * size + px;
      final p = idx * 4;
      final a = maskAlpha[idx];
      if (a <= 0.01) {
        normal[p] = 128;
        normal[p + 1] = 128;
        normal[p + 2] = 255;
        normal[p + 3] = 255;
        continue;
      }
      final dx = (hAt(px + 1, py) - hAt(px - 1, py)) * 0.5 * strength * a;
      final dy = (hAt(px, py + 1) - hAt(px, py - 1)) * 0.5 * strength * a;
      final inv = 1.0 / math.sqrt(dx * dx + dy * dy + 1.0);
      normal[p] = ((-dx * inv * 0.5 + 0.5) * 255.0).round().clamp(0, 255);
      normal[p + 1] = ((-dy * inv * 0.5 + 0.5) * 255.0).round().clamp(0, 255);
      normal[p + 2] = ((inv * 0.5 + 0.5) * 255.0).round().clamp(0, 255);
      normal[p + 3] = 255;
    }
  }

  return (
    albedo: PixelImage(albedo, size, size),
    normal: PixelImage(normal, size, size),
  );
}

/// Generates a crisp serrated tropical understory fern frond (`RGBA8` albedo +
/// cutout alpha) ready for crossed `AlphaMode.mask` fern cluster cards.
PixelImage generateFernFrondTexture({int size = 256, int seed = 23}) {
  final rng = math.Random(seed);
  final leafNoise = TileableNoise(seed + 83);

  const pairCount = 16;
  final leftPinnae = <_LeafletSpec>[];
  final rightPinnae = <_LeafletSpec>[];

  for (var i = 0; i < pairCount; i++) {
    final t = i / (pairCount - 1);
    // Lush sword-fern teardrop envelope: broad lower-mid body tapering to a fine tip.
    final rise = _smoothstep(0.0, 0.18, t);
    final fall =
        math.pow(1.0 - ((t - 0.30) / 0.70).clamp(0.0, 1.0), 0.72).toDouble();
    final span = (0.19 + 0.28 * rise) * fall + 0.055 * (1.0 - t);

    for (var side = 0; side < 2; side++) {
      final v0 =
          (0.08 + 0.84 * t + (side == 0 ? 0.0 : 0.011) + (rng.nextDouble() - 0.5) * 0.006)
              .clamp(0.06, 0.935);
      final length = (span * (0.93 + 0.14 * rng.nextDouble())).clamp(0.055, 0.465);
      final maxDeltaV = math.max(0.028, 0.98 - v0);
      final desiredSweep = 0.12 + 0.36 * t;
      final desiredArch = 0.06;
      final totalF = length * (desiredSweep + desiredArch);
      final damp = totalF > maxDeltaV ? maxDeltaV / totalF : 1.0;
      final halfW = (0.032 * (0.66 + 0.40 * math.sin(t * math.pi)) +
              0.002 * (rng.nextDouble() - 0.5))
          .clamp(0.014, 0.036);
      final lobes = (5.0 + 7.0 * (length / 0.44)).roundToDouble();

      final spec = _LeafletSpec(
        v0: v0,
        vMin: v0 - halfW * 1.8 - 0.015,
        vMax: v0 + length * (desiredSweep + desiredArch) * damp + halfW * 1.8 + 0.015,
        length: length,
        sweep: desiredSweep * damp,
        arch: desiredArch * damp,
        halfWidth: halfW,
        hueShift: (rng.nextDouble() - 0.5) * 0.14,
        lobeCount: lobes,
      );
      if (side == 0) {
        leftPinnae.add(spec);
      } else {
        rightPinnae.add(spec);
      }
    }
  }

  final pixels = Uint8List(size * size * 4);
  final aa = 1.8 / size;
  const padR = 32;
  const padG = 104;
  const padB = 22;

  for (var py = 0; py < size; py++) {
    final v = (py + 0.5) / size;
    final midX = 0.5 + 0.007 * math.sin(v * math.pi * 1.4);
    final stemHalfW = (0.014 * (1.0 - 0.72 * v) + 0.0028) *
        _smoothstep(0.0, 0.03, v) *
        (1.0 - _smoothstep(0.94, 0.985, v));

    for (var px = 0; px < size; px++) {
      final u = (px + 0.5) / size;
      final p = (py * size + px) * 4;
      final signedDx = u - midX;
      final dx = signedDx.abs();
      final pinnae = signedDx < 0.0 ? leftPinnae : rightPinnae;

      var bestAlpha = 0.0;
      var isStem = false;
      var bestS = 0.0;
      var bestQ = 1.0;
      var bestHue = 0.0;

      if (stemHalfW > 0.0 && dx < stemHalfW + aa) {
        final sAlpha = 1.0 - _smoothstep(stemHalfW - aa, stemHalfW + aa, dx);
        if (sAlpha > 0.0) {
          bestAlpha = sAlpha;
          isStem = sAlpha > 0.5;
          bestQ = (dx / math.max(stemHalfW, 1e-4)).clamp(0.0, 1.0);
        }
      }

      for (var i = 0; i < pinnae.length; i++) {
        final pn = pinnae[i];
        if (v < pn.vMin || v > pn.vMax || dx > pn.length + aa) {
          continue;
        }
        final s = (dx / pn.length).clamp(0.0, 1.0);
        final vCenter = pn.v0 + pn.length * (pn.sweep * s + pn.arch * s * s);
        final slope = pn.sweep + 2.0 * pn.arch * s;
        final invSec = 1.0 / math.sqrt(1.0 + slope * slope);
        // Serrated / crenate fern pinna lobes along both margins!
        final serration = 0.78 +
            0.28 *
                math.sin(s * math.pi * pn.lobeCount + 0.4).abs() *
                (1.0 - 0.30 * s);
        final taper = (0.80 + 0.20 * _smoothstep(0.0, 0.12, s)) *
            math.pow(1.0 - s, 0.38).toDouble();
        final localHalfW = pn.halfWidth * taper * serration;
        if (localHalfW <= 1e-4) {
          continue;
        }
        final perpDist = (v - vCenter).abs() * invSec;
        if (perpDist < localHalfW + aa) {
          final edgeAlpha =
              1.0 - _smoothstep(localHalfW - aa, localHalfW + aa, perpDist);
          final tipAlpha =
              1.0 - _smoothstep(pn.length - aa * 2.0, pn.length + aa, dx);
          final a = edgeAlpha * tipAlpha;
          if (a > bestAlpha) {
            bestAlpha = a;
            if (!isStem) {
              bestS = s;
              bestQ = (perpDist / localHalfW).clamp(0.0, 1.0);
              bestHue = pn.hueShift;
            }
          }
        }
      }

      final finalAlpha = bestAlpha < 0.04 ? 0.0 : bestAlpha.clamp(0.0, 1.0);
      if (finalAlpha == 0.0) {
        pixels[p] = padR;
        pixels[p + 1] = padG;
        pixels[p + 2] = padB;
        pixels[p + 3] = 0;
      } else {
        final micro =
            0.5 + 0.5 * leafNoise.fbm(u * 4.0, v * 4.0, period: 12, octaves: 2);
        double r;
        double g;
        double b;
        if (isStem) {
          final shade = 0.72 + 0.28 * (1.0 - bestQ * bestQ);
          r = (0.18 + 0.04 * micro) * shade;
          g = (0.31 + 0.05 * micro) * shade;
          b = (0.09 + 0.02 * micro) * shade;
        } else {
          // Deep shaded jungle emerald near base warming to crisp backlit fern green.
          final vein = math.pow(1.0 - bestQ, 2.2).toDouble();
          final edgeGlow = _smoothstep(0.25, 0.95, bestS) * 0.65 +
              _smoothstep(0.25, 0.90, v) * 0.35;
          r = 0.085 + 0.115 * edgeGlow + 0.075 * vein + 0.04 * bestHue + 0.03 * micro;
          g = 0.305 + 0.205 * edgeGlow + 0.105 * vein + 0.05 * bestHue + 0.04 * micro;
          b = 0.055 + 0.045 * edgeGlow + 0.030 * vein + 0.015 * micro;
        }
        pixels[p] = _toByte(r);
        pixels[p + 1] = _toByte(g);
        pixels[p + 2] = _toByte(b);
        pixels[p + 3] = _toByte(finalAlpha);
      }
    }
  }

  return PixelImage(pixels, size, size);
}

// --------------------------------------------------- 32³ tropical cinema LUT

/// Generates a deterministic Adobe/IRIDAS `.cube` 3D LUT string (`red`-fastest)
/// tuned as a display-referred sRGB companion to `ToneMappingMode.agx` for
/// sunlit, golden-hour, and moonlit tropical coastal scenes:
/// - Anchored filmic S-curve (clean black floor & mid-grey, velvety highlight rolloff)
/// - Subtle cyan-teal shadow depth for coastal shade & deep lagoon water
/// - Warm golden-amber sunlit highlight richness for coral sand & sunset clouds
/// - Gentle adaptive coastal vibrance + natural filmic foliage/aqua refinement
String generateTropicalCinemaCubeLut({int size = 32}) {
  if (size < 2 || size > 64) {
    throw ArgumentError.value(size, 'size', 'Must be in 2..64.');
  }

  final out = StringBuffer()
    ..writeln('# Tropical Cinema 3D LUT (${size}x${size}x$size, sRGB display-referred)')
    ..writeln('# Deterministic AgX companion grade for Super Ultra Realistic Island Mode')
    ..writeln('TITLE "Tropical Cinema"')
    ..writeln('DOMAIN_MIN 0.0 0.0 0.0')
    ..writeln('DOMAIN_MAX 1.0 1.0 1.0')
    ..writeln('LUT_3D_SIZE $size');

  final denom = size - 1;
  for (var bi = 0; bi < size; bi++) {
    final bIn = bi / denom;
    for (var gi = 0; gi < size; gi++) {
      final gIn = gi / denom;
      for (var ri = 0; ri < size; ri++) {
        final rIn = ri / denom;

        // 1. Anchored filmic S-curve (preserves 0.0, 0.5, and 1.0 cleanly).
        var r = _filmicSCurve(rIn, 0.16);
        var g = _filmicSCurve(gIn, 0.16);
        var b = _filmicSCurve(bIn, 0.16);

        // 2. Luminance-weighted coastal split-tone:
        //    - Cool cyan-teal depth in shadows (fades to 0 at pure black).
        //    - Warm golden-amber glow in highlights (eases cleanly near pure white).
        final luma = 0.2126 * r + 0.7152 * g + 0.0722 * b;
        final shadowW = (1.0 - _smoothstep(0.06, 0.50, luma)) *
            _smoothstep(0.0, 0.14, luma);
        final highW = _smoothstep(0.46, 0.86, luma) *
            (1.0 - 0.60 * _smoothstep(0.92, 1.0, luma));

        r += -0.022 * shadowW + 0.030 * highW;
        g += 0.007 * shadowW + 0.011 * highW;
        b += 0.028 * shadowW - 0.022 * highW;

        // 3. Adaptive coastal vibrance (lifts muted hues gently without clipping).
        final maxC = math.max(r, math.max(g, b));
        final minC = math.min(r, math.min(g, b));
        final sat = (maxC - minC).clamp(0.0, 1.0);
        final midMask = _smoothstep(0.04, 0.20, luma) *
            (1.0 - _smoothstep(0.85, 0.99, luma));
        final vib = 0.08 * (1.0 - sat) * midMask;
        final newLuma = 0.2126 * r + 0.7152 * g + 0.0722 * b;
        r += (r - newLuma) * vib;
        g += (g - newLuma) * vib;
        b += (b - newLuma) * vib;

        // 4. Subtle Kodak-inspired coastal hue finesse:
        //    - Crystal aqua clarity in turquoise ocean tones (g & b > r).
        //    - Organic sunlit olive-emerald warmth in tropical palm greens.
        final aquaAffinity =
            ((math.min(g, b) - r) * 2.4).clamp(0.0, 1.0) * midMask;
        r -= 0.010 * aquaAffinity;
        g += 0.008 * aquaAffinity;
        b += 0.006 * aquaAffinity;

        final foliageAffinity =
            ((g - math.max(r, b)) * 2.2).clamp(0.0, 1.0) * midMask;
        r += 0.007 * foliageAffinity;
        g += 0.004 * foliageAffinity;
        b -= 0.009 * foliageAffinity;

        out
          ..write(r.clamp(0.0, 1.0).toStringAsFixed(6))
          ..write(' ')
          ..write(g.clamp(0.0, 1.0).toStringAsFixed(6))
          ..write(' ')
          ..writeln(b.clamp(0.0, 1.0).toStringAsFixed(6));
      }
    }
  }

  return out.toString();
}

// ----------------------------------------------------------------- helpers

double _filmicSCurve(double x, double strength) {
  final c = x.clamp(0.0, 1.0);
  final s = c * c * (3.0 - 2.0 * c);
  return c + (s - c) * strength;
}

double _smoothstep(double edge0, double edge1, double x) {
  final t = ((x - edge0) / (edge1 - edge0)).clamp(0.0, 1.0);
  return t * t * (3.0 - 2.0 * t);
}

int _toByte(double v) => (v.clamp(0.0, 1.0) * 255.0).round();
