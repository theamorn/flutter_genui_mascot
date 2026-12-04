import 'dart:io';
import 'dart:math' as math;

// ignore: implementation_imports
import 'package:flutter_scene/src/post_process/color_lut.dart'
    show parseCubeTable;
import 'package:flutter_test/flutter_test.dart';
import 'package:gen_ui/three_d/island/realistic/realistic_textures.dart';
import 'package:gen_ui/three_d/island/super_ultra/procedural_textures.dart';

void main() {
  group('CC0 photogrammetry PBR textures & credits', () {
    const expectedTextureAssets = <String>[
      kRealisticSandAlbedoAsset,
      kRealisticSandNormalAsset,
      kRealisticRockAlbedoAsset,
      kRealisticRockNormalAsset,
      kRealisticGrassAlbedoAsset,
      kRealisticBarkAlbedoAsset,
      kRealisticBarkNormalAsset,
      kRealisticWoodAlbedoAsset,
      kRealisticWoodNormalAsset,
    ];

    test('all 9 CC0 PBR textures exist as valid non-empty JPEGs (> 10 KB)', () {
      for (final assetPath in expectedTextureAssets) {
        final file = File(assetPath);
        expect(file.existsSync(), isTrue, reason: 'Missing texture $assetPath');
        final bytes = file.readAsBytesSync();
        expect(
          bytes.length,
          greaterThan(10 * 1024),
          reason: '$assetPath should be a real 1K texture (> 10 KB)',
        );
        // Valid JPEG SOI marker (0xFF 0xD8 0xFF).
        expect(
          bytes[0] == 0xFF && bytes[1] == 0xD8 && bytes[2] == 0xFF,
          isTrue,
          reason: '$assetPath must start with valid JPEG magic bytes',
        );
      }
    });

    test('assets/textures/CREDITS.txt documents CC0 license and all files', () {
      final creditsFile = File('assets/textures/CREDITS.txt');
      expect(creditsFile.existsSync(), isTrue);
      final text = creditsFile.readAsStringSync();
      expect(text.length, greaterThan(400));
      expect(text, contains('CC0'));
      expect(text, contains('Poly Haven'));
      for (final assetPath in expectedTextureAssets) {
        final fileName = assetPath.split('/').last;
        expect(
          text,
          contains(fileName),
          reason: 'CREDITS.txt must document $fileName',
        );
      }
    });
  });

  group('32³ tropical cinema .cube 3D LUT', () {
    test(
      'assets/luts/tropical_cinema.cube matches generator and parses cleanly',
      () {
        final lutFile = File(kRealisticCinemaLutAsset);
        expect(lutFile.existsSync(), isTrue);
        final diskContent = lutFile.readAsStringSync();
        expect(diskContent, equals(generateTropicalCinemaCubeLut(size: 32)));

        final table = parseCubeTable(diskContent);
        expect(table.size, 32);
        expect(table.values.length, 32 * 32 * 32 * 3);

        // Every LUT entry must be finite and within [0, 1].
        for (var i = 0; i < table.values.length; i++) {
          final v = table.values[i];
          expect(v.isFinite, isTrue);
          expect(v, inInclusiveRange(0.0, 1.0));
        }

        // Helper to sample exact grid point (ri, gi, bi) in red-fastest order.
        (double, double, double) at(int ri, int gi, int bi) {
          final idx = ((bi * table.size + gi) * table.size + ri) * 3;
          return (
            table.values[idx],
            table.values[idx + 1],
            table.values[idx + 2],
          );
        }

        // Neutral endpoints stay anchored (no crushed milky black or clipped white).
        final black = at(0, 0, 0);
        expect(black.$1, lessThanOrEqualTo(0.02));
        expect(black.$2, lessThanOrEqualTo(0.02));
        expect(black.$3, lessThanOrEqualTo(0.02));

        final white = at(31, 31, 31);
        expect(white.$1, greaterThanOrEqualTo(0.95));
        expect(white.$2, greaterThanOrEqualTo(0.95));
        expect(white.$3, greaterThanOrEqualTo(0.95));

        // Mid-grey (~0.5) stays cleanly inside 0.35..0.65.
        final mid = at(16, 16, 16);
        expect(mid.$1, inInclusiveRange(0.35, 0.65));
        expect(mid.$2, inInclusiveRange(0.35, 0.65));
        expect(mid.$3, inInclusiveRange(0.35, 0.65));

        // Subtle cyan-teal shadow depth: cool blue/teal exceeds red in dark neutral.
        final shadow = at(6, 6, 6);
        expect(shadow.$3, greaterThan(shadow.$1));

        // Warm golden-amber highlight richness: warm red exceeds blue in bright neutral.
        final highlight = at(25, 25, 25);
        expect(highlight.$1, greaterThan(highlight.$3));

        // Monotonic luminance along the neutral diagonal.
        var prevLum = -1.0;
        for (var i = 0; i < table.size; i++) {
          final c = at(i, i, i);
          final lum = 0.2126 * c.$1 + 0.7152 * c.$2 + 0.0722 * c.$3;
          expect(lum, greaterThanOrEqualTo(prevLum - 1e-5));
          prevLum = lum;
        }
      },
    );
  });

  group('Seamless cloud & ground mask bakers', () {
    test(
      'generateRealisticCloudMap produces seamless RGBA8 with 4 active channels',
      () {
        const size = 128;
        final img = generateRealisticCloudMap(size: size, seed: 41);
        expect(img.width, size);
        expect(img.height, size);
        expect(img.pixels.length, size * size * 4);

        final stats = _channelStats(img);
        for (var c = 0; c < 4; c++) {
          expect(
            stats.max[c] - stats.min[c],
            greaterThan(90),
            reason: 'Cloud channel $c must have strong non-flat variance',
          );
          expect(
            stats.stdDev[c],
            greaterThan(18.0),
            reason: 'Cloud channel $c must carry rich spatial contrast',
          );
        }

        // Seamless tileability across horizontal and vertical wrap borders.
        expect(_seamAverageDiff(img), lessThan(22.0));
      },
    );

    test(
      'generateRealisticMasksCloud packs cracks/foam/caustics/cloud seamlessly',
      () {
        const size = 128;
        final img = generateRealisticMasksCloud(
          size: size,
          seed: 37,
          cloudSeed: 41,
        );
        expect(img.width, size);
        expect(img.height, size);
        expect(img.pixels.length, size * size * 4);

        final stats = _channelStats(img);
        // R: cracks, G: bubble foam/speckle, B: caustics, A: cloud shadow coverage.
        expect(stats.max[0] - stats.min[0], greaterThan(100));
        expect(stats.max[1] - stats.min[1], greaterThan(80));
        expect(stats.max[2] - stats.min[2], greaterThan(120));
        expect(stats.max[3] - stats.min[3], greaterThan(90));
        expect(_seamAverageDiff(img), lessThan(24.0));
      },
    );
  });

  group('Botanical palm & fern frond cutout textures', () {
    test(
      'generatePalmFrondTextures produces pinnate green cutout & tangent normal',
      () {
        const size = 256;
        final palm = generatePalmFrondTextures(size: size, seed: 17);
        expect(palm.albedo.width, size);
        expect(palm.albedo.height, size);
        expect(palm.albedo.pixels.length, size * size * 4);
        expect(palm.normal.width, size);
        expect(palm.normal.height, size);
        expect(palm.normal.pixels.length, size * size * 4);

        const totalPixels = size * size;
        var transparentCount = 0;
        var opaqueCount = 0;
        var opaqueR = 0.0;
        var opaqueG = 0.0;
        var opaqueB = 0.0;
        var normalBMean = 0.0;
        var normalReliefSpread = 0.0;

        for (var i = 0; i < totalPixels; i++) {
          final p = i * 4;
          final r = palm.albedo.pixels[p];
          final g = palm.albedo.pixels[p + 1];
          final b = palm.albedo.pixels[p + 2];
          final a = palm.albedo.pixels[p + 3];
          if (a == 0) {
            transparentCount++;
          } else if (a > 200) {
            opaqueCount++;
            opaqueR += r;
            opaqueG += g;
            opaqueB += b;
            final nx = (palm.normal.pixels[p] - 128).abs();
            final ny = (palm.normal.pixels[p + 1] - 128).abs();
            normalReliefSpread += nx + ny;
          }
          normalBMean += palm.normal.pixels[p + 2];
        }

        final transparentFrac = transparentCount / totalPixels;
        final opaqueFrac = opaqueCount / totalPixels;
        expect(transparentFrac, greaterThan(0.25));
        expect(opaqueFrac, greaterThan(0.20));

        // Opaque leaflet interior must be richly green-dominant.
        final meanR = opaqueR / opaqueCount;
        final meanG = opaqueG / opaqueCount;
        final meanB = opaqueB / opaqueCount;
        expect(meanG, greaterThan(meanR * 1.25));
        expect(meanG, greaterThan(meanB * 1.8));

        // Normal map points outward (+Z: B > 128 mean) with genuine leaflet rib relief.
        expect(normalBMean / totalPixels, greaterThan(200.0));
        expect(normalReliefSpread / opaqueCount, greaterThan(6.0));
      },
    );

    test(
      'generateFernFrondTexture produces serrated green cutout silhouette',
      () {
        const size = 128;
        final fern = generateFernFrondTexture(size: size, seed: 23);
        expect(fern.width, size);
        expect(fern.height, size);
        expect(fern.pixels.length, size * size * 4);

        const totalPixels = size * size;
        var transparentCount = 0;
        var opaqueCount = 0;
        var opaqueR = 0.0;
        var opaqueG = 0.0;
        var opaqueB = 0.0;

        for (var i = 0; i < totalPixels; i++) {
          final p = i * 4;
          final a = fern.pixels[p + 3];
          if (a == 0) {
            transparentCount++;
          } else if (a > 200) {
            opaqueCount++;
            opaqueR += fern.pixels[p];
            opaqueG += fern.pixels[p + 1];
            opaqueB += fern.pixels[p + 2];
          }
        }

        expect(transparentCount / totalPixels, greaterThan(0.25));
        expect(opaqueCount / totalPixels, greaterThan(0.20));
        expect(opaqueG / opaqueCount, greaterThan((opaqueR / opaqueCount) * 1.25));
        expect(opaqueG / opaqueCount, greaterThan((opaqueB / opaqueCount) * 1.8));
      },
    );

    test('generateRealisticBakedTextures produces complete isolate bundle', () {
      final set = generateRealisticBakedTextures(7);
      expect(set.cloudMap.width, 256);
      expect(set.cloudMap.height, 256);
      expect(set.masksCloud.width, 256);
      expect(set.masksCloud.height, 256);
      expect(set.palmFrondAlbedo.width, 512);
      expect(set.palmFrondAlbedo.height, 512);
      expect(set.palmFrondNormal.width, 512);
      expect(set.palmFrondNormal.height, 512);
      expect(set.fernFrondAlbedo.width, 256);
      expect(set.fernFrondAlbedo.height, 256);
    });
  });
}

({List<int> min, List<int> max, List<double> stdDev}) _channelStats(
  PixelImage image,
) {
  final minV = List<int>.filled(4, 255);
  final maxV = List<int>.filled(4, 0);
  final sum = List<double>.filled(4, 0.0);
  final sumSq = List<double>.filled(4, 0.0);
  final n = image.width * image.height;
  for (var i = 0; i < n; i++) {
    final p = i * 4;
    for (var c = 0; c < 4; c++) {
      final v = image.pixels[p + c];
      if (v < minV[c]) minV[c] = v;
      if (v > maxV[c]) maxV[c] = v;
      sum[c] += v;
      sumSq[c] += v * v;
    }
  }
  final stdDev = List<double>.generate(4, (c) {
    final mean = sum[c] / n;
    return math.sqrt(math.max(0.0, sumSq[c] / n - mean * mean));
  });
  return (min: minV, max: maxV, stdDev: stdDev);
}

double _seamAverageDiff(PixelImage image) {
  final w = image.width;
  final h = image.height;
  var diffSum = 0.0;
  var count = 0;
  for (var y = 0; y < h; y++) {
    final left = (y * w) * 4;
    final right = (y * w + (w - 1)) * 4;
    for (var c = 0; c < 4; c++) {
      diffSum += (image.pixels[left + c] - image.pixels[right + c]).abs();
      count++;
    }
  }
  for (var x = 0; x < w; x++) {
    final top = x * 4;
    final bottom = ((h - 1) * w + x) * 4;
    for (var c = 0; c < 4; c++) {
      diffSum += (image.pixels[top + c] - image.pixels[bottom + c]).abs();
      count++;
    }
  }
  return diffSum / count;
}
