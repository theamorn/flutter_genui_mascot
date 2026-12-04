/// Real-time coastal foam & wet-sand persistence buffer driven at
/// `RenderStage.beforeScene` (`flutter_scene 0.24.6`).
///
/// Runs right before the shadow/depth/scene passes each frame and updates a
/// world-space 2D RGBA8 texture covering `[-halfExtent, +halfExtent]` around
/// the island so `island_ground.fmat` and `ocean.fmat` sample the exact same
/// frame's lingering wet-sand mirror trails, dissolving backwash foam sheets,
/// and player shoreline splash/footprint wakes:
///
///   R = accumulated wet-sand memory (instant saturate on wave surge, ~4.2 s
///       exponential drying tail)
///   G = lingering lacy beach foam (deposited at surf run-up lip, ~3.4 s
///       erosion decay during backwash)
///   B = player wading / footprint disturbance trail (~2.8 s decay)
///   A = 1.0 inside active coastal map bounds
library;

import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter_scene/gpu.dart' show SamplerAddressMode;
import 'package:flutter_scene/scene.dart';
import 'package:gen_ui/three_d/island/super_ultra/island_terrain.dart';
import 'package:vector_math/vector_math.dart' as vm;

/// Half-width (in metres) of the world-space XZ square covered by the shore
/// persistence map (`[-20, 20]` m covers the entire island rim, beaches, and
/// shallow surf shelf).
const double kShoreMapHalfExtent = 20.0;

/// Pure-CPU simulation grid for coastal wetness, lingering backwash foam, and
/// player wake persistence. Kept free of GPU calls so unit tests can step and
/// assert decay/deposit physics headlessly.
class ShorePersistenceField {
  ShorePersistenceField({
    required IslandTerrain terrain,
    required this.seaY,
    this.resolution = 128,
    this.halfExtent = kShoreMapHalfExtent,
  }) : _wet = Float32List(resolution * resolution),
       _foam = Float32List(resolution * resolution),
       _wake = Float32List(resolution * resolution),
       pixels = Uint8List(resolution * resolution * 4),
       _activeIndices = <int>[],
       _activeHeight = <double>[],
       _activeRadius = <double>[],
       _activeCoveBias = <double>[] {
    final step = (halfExtent * 2.0) / resolution;
    for (var y = 0; y < resolution; y++) {
      final wz = -halfExtent + (y + 0.5) * step;
      for (var x = 0; x < resolution; x++) {
        final wx = -halfExtent + (x + 0.5) * step;
        final idx = y * resolution + x;
        final pIdx = idx * 4;
        pixels[pIdx + 3] = 255;

        final r = math.sqrt(wx * wx + wz * wz);
        // Active coastal ring: just inside the beach lip out to shallow surf.
        if (r >= 8.2 && r <= 18.6) {
          final h = terrain.height(wx, wz);
          if (h >= seaY - 0.85 && h <= seaY + 1.45) {
            final theta = math.atan2(wz, wx);
            final coveBias =
                0.12 * math.sin(theta * 3.0 + 0.7) +
                0.06 * math.cos(theta * 5.0 - 0.4);
            _activeIndices.add(idx);
            _activeHeight.add(h);
            _activeRadius.add(r);
            _activeCoveBias.add(coveBias);
          }
        }
      }
    }
  }

  final double seaY;
  final int resolution;
  final double halfExtent;

  /// Tightly packed RGBA8 pixel buffer uploaded to the GPU each frame.
  final Uint8List pixels;

  final Float32List _wet;
  final Float32List _foam;
  final Float32List _wake;

  final List<int> _activeIndices;
  final List<double> _activeHeight;
  final List<double> _activeRadius;
  final List<double> _activeCoveBias;

  /// Number of pre-indexed coastal texels updated each frame.
  int get activeCoastalCells => _activeIndices.length;

  /// Converts a world `(x, z)` coordinate into `[0, resolution - 1]` grid
  /// indices, or `null` if outside `[-halfExtent, +halfExtent]`.
  (int, int)? worldToCell(double x, double z) {
    final u = (x / (halfExtent * 2.0)) + 0.5;
    final v = (z / (halfExtent * 2.0)) + 0.5;
    if (u < 0.0 || u >= 1.0 || v < 0.0 || v >= 1.0) {
      return null;
    }
    return (
      (u * resolution).floor().clamp(0, resolution - 1),
      (v * resolution).floor().clamp(0, resolution - 1),
    );
  }

  /// Advances the coastal persistence field by [deltaSeconds] using the live
  /// [oceanTime], [weather] (`0..1`), and [playerPosition].
  void step(
    double deltaSeconds, {
    required double oceanTime,
    required double weather,
    required vm.Vector3 playerPosition,
  }) {
    final dt = deltaSeconds.clamp(0.0, 0.05);
    if (dt <= 0.0) {
      return;
    }

    // Exponential decay factors: sand dries over ~4.2 s, foam dissolves over
    // ~3.4 s, player splashes/footprints fade over ~2.8 s.
    final wetDecay = math.exp(-dt / (4.2 + 3.0 * weather));
    final foamDecay = math.exp(-dt / 3.4);
    final wakeDecay = math.exp(-dt / 2.8);

    // 1. Update active coastal cells (wave run-up wetness & stranded foam).
    final count = _activeIndices.length;
    for (var i = 0; i < count; i++) {
      final idx = _activeIndices[i];
      final h = _activeHeight[i];
      final r = _activeRadius[i];
      final coveBias = _activeCoveBias[i];

      // Matches ocean.fmat & island_ground.fmat coastal swash clock.
      final rawCycle = oceanTime * 0.24 - r * 0.045 + coveBias;
      final cycle = rawCycle - rawCycle.floorToDouble();
      final double reach;
      final bool isRunup = cycle < 0.30;
      if (isRunup) {
        reach = math.pow(math.sin((cycle / 0.30) * (math.pi * 0.5)), 0.70).toDouble();
      } else {
        reach = math
            .pow(math.cos(((cycle - 0.30) / 0.70) * (math.pi * 0.5)), 1.45)
            .toDouble();
      }

      // Live swash waterline elevation climbs up the beach slope on surge.
      final swashLevel = seaY + 0.14 + 0.38 * reach;

      var wet = _wet[idx] * wetDecay;
      var foam = _foam[idx] * foamDecay;
      final wake = _wake[idx] * wakeDecay;

      // Instant saturation whenever the rushing water film covers this sand.
      final wetMargin = swashLevel - h;
      if (wetMargin > -0.05) {
        final surgeWet = ((wetMargin + 0.05) / 0.20).clamp(0.0, 1.0);
        if (surgeWet > wet) {
          wet = surgeWet;
        }
      }
      if (weather > 0.05) {
        final rainFloor = weather * 0.45;
        if (rainFloor > wet) {
          wet = rainFloor;
        }
      }

      // Deposit frothy foam right around the surging leading lip and surf band.
      final lipDist = (h - (swashLevel - 0.04)).abs();
      if (lipDist < 0.26 && reach > 0.22) {
        final lipStrength =
            (1.0 - lipDist / 0.26) * (isRunup ? 1.0 : 0.62) * (0.45 + 0.55 * reach);
        if (lipStrength > foam) {
          foam = lipStrength;
        }
      }

      _wet[idx] = wet;
      _foam[idx] = foam;
      _wake[idx] = wake;

      final pIdx = idx * 4;
      pixels[pIdx] = (wet.clamp(0.0, 1.0) * 255.0).round();
      pixels[pIdx + 1] = (foam.clamp(0.0, 1.0) * 255.0).round();
      pixels[pIdx + 2] = (wake.clamp(0.0, 1.0) * 255.0).round();
    }

    // 2. Stamp player wading / beach footprint wake into B channel (and subtle
    // foam splash into G when near the waterline).
    final cell = worldToCell(playerPosition.x, playerPosition.z);
    if (cell != null) {
      final (cx, cy) = cell;
      final wading = playerPosition.y <= seaY + 0.25;
      final radiusCells = wading ? 4 : 3;
      for (var dy = -radiusCells; dy <= radiusCells; dy++) {
        final ny = cy + dy;
        if (ny < 0 || ny >= resolution) continue;
        for (var dx = -radiusCells; dx <= radiusCells; dx++) {
          final nx = cx + dx;
          if (nx < 0 || nx >= resolution) continue;
          final dist = math.sqrt((dx * dx + dy * dy).toDouble());
          if (dist > radiusCells) continue;
          final falloff = 1.0 - dist / radiusCells;
          final idx = ny * resolution + nx;
          final nextWake = math.max(_wake[idx], falloff * (wading ? 1.0 : 0.92));
          _wake[idx] = nextWake;
          final pIdx = idx * 4;
          pixels[pIdx + 2] = (nextWake.clamp(0.0, 1.0) * 255.0).round();
          if (playerPosition.y <= seaY + 0.45) {
            final splashFoam =
                math.max(_foam[idx], falloff * (wading ? 0.78 : 0.55));
            _foam[idx] = splashFoam;
            pixels[pIdx + 1] = (splashFoam.clamp(0.0, 1.0) * 255.0).round();
          }
        }
      }
    }
  }

  /// Reads `(wet, foam, wake)` at world `(x, z)` in `0..1`, for diagnostics &
  /// unit tests.
  ({double wet, double foam, double wake}) sampleAt(double x, double z) {
    final cell = worldToCell(x, z);
    if (cell == null) {
      return (wet: 0.0, foam: 0.0, wake: 0.0);
    }
    final idx = cell.$2 * resolution + cell.$1;
    return (wet: _wet[idx], foam: _foam[idx], wake: _wake[idx]);
  }
}

/// `flutter_scene 0.24.6` [CustomRenderPass] scheduled at
/// [RenderStage.beforeScene] so the coastal foam/wet-sand persistence texture
/// uploads before shadow, depth, and scene passes — allowing `island_ground.fmat`
/// and `ocean.fmat` to sample live lingering swash trails on the very same
/// frame.
class ShorePersistencePass extends CustomRenderPass {
  ShorePersistencePass({
    required IslandTerrain terrain,
    required double seaY,
    required this.oceanTime,
    required this.weather,
    required this.playerPosition,
    int resolution = 128,
    double halfExtent = kShoreMapHalfExtent,
    this.minUploadInterval = 1.0 / 30.0,
  }) : field = ShorePersistenceField(
         terrain: terrain,
         seaY: seaY,
         resolution: resolution,
         halfExtent: halfExtent,
       ) {
    // Warm the coastal buffer with 2 seconds of swash history so the first
    // visible frame already shows natural wet-sand & foam trails.
    for (var i = 0; i < 40; i++) {
      field.step(
        0.05,
        oceanTime: i * 0.05,
        weather: 0.0,
        playerPosition: vm.Vector3.zero(),
      );
    }
    texture = Texture2D.fromData(
      field.pixels,
      field.resolution,
      field.resolution,
      format: DataTextureFormat.rgba8,
      sampling: const TextureSampling(
        mipmaps: false,
        addressMode: SamplerAddressMode.clampToEdge,
      ),
    );
  }

  final double Function() oceanTime;
  final double Function() weather;
  final vm.Vector3 Function() playerPosition;

  /// Minimum interval (seconds) between host-to-GPU uploads. 1/30 s on Metal;
  /// 0.10 s (10 Hz) on Android Vulkan to prevent synchronous queue stalls.
  final double minUploadInterval;

  final ShorePersistenceField field;
  late final Texture2D texture;

  double? _lastOceanTime;
  double _accumulatedDt = 0.0;

  @override
  String get name => 'shore_persistence_before_scene';

  @override
  RenderStage get stage => RenderStage.beforeScene;

  @override
  void execute(RenderPassContext context) {
    final now = oceanTime();
    final prev = _lastOceanTime;
    _lastOceanTime = now;
    final dt = prev == null ? minUploadInterval : (now - prev).clamp(0.0, 0.05);
    if (dt <= 0.0) {
      return;
    }
    _accumulatedDt += dt;
    if (_accumulatedDt < minUploadInterval) {
      return;
    }
    final stepDt = _accumulatedDt.clamp(0.0, 0.12);
    _accumulatedDt = 0.0;
    field.step(
      stepDt,
      oceanTime: now,
      weather: weather(),
      playerPosition: playerPosition(),
    );
    texture.gpuTexture.overwrite(ByteData.sublistView(field.pixels));
  }
}
