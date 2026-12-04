/// The Super Ultra sea's wave table, shared by the GPU and the CPU.
///
/// `assets/materials/ocean.fmat` displaces the sea in its `vertex { }` block;
/// buoys and balls ask [WaterSurfaceComponent.evaluateAt] on the CPU. Both read
/// the waves from here and are driven by the same clock, so a crate never bobs
/// out of phase with the water it sits in. The GPU formula is transliterated
/// in [oceanDisplacementFromPacked] so a unit test can hold the two together.
library;

import 'dart:math' as math;

import 'package:flutter_scene/kit.dart' show GerstnerWave;
import 'package:vector_math/vector_math.dart' as vm;

/// The ocean shader evaluates up to this many directional Gerstner waves:
/// waves 0..3 in `mat4 wave_shape`/`wave_motion`, waves 4..5 in extra `vec4`s.
const int kOceanWaveCount = 6;

/// Gravity used by `WaterSurfaceComponent` for the deep-water dispersion
/// relation. Must match the engine, or the GPU and CPU drift apart over time.
const double kOceanGravity = 9.81;

/// Radius where the GPU starts fading the waves out. Beyond it the sea mesh is
/// too coarse to carry them, and a 2 m wave on a 10 m grid aliases into noise.
/// Every CPU sample point (buoys, balls) sits well inside it.
const double kOceanWaveFadeStart = 70.0;
const double kOceanWaveFadeEnd = 150.0;

/// Six directional Gerstner waves, longest deep-ocean swell to tight wind chop.
/// Total crest amplitude stays sheltered so the clear turquoise seabed, coral,
/// starfish, and swimming reef fish remain crisp.
List<GerstnerWave> superUltraWaves() => <GerstnerWave>[
      GerstnerWave(
        direction: vm.Vector2(0.92, -0.38)..normalize(),
        amplitude: 0.145,
        wavelength: 24.0,
        speed: 0.85,
        steepness: 0.42,
      ),
      GerstnerWave(
        direction: vm.Vector2(1.0, 0.25)..normalize(),
        amplitude: 0.125,
        wavelength: 14.5,
        speed: 0.92,
        steepness: 0.50,
      ),
      GerstnerWave(
        direction: vm.Vector2(0.45, 0.9)..normalize(),
        amplitude: 0.075,
        wavelength: 8.4,
        speed: 1.0,
        steepness: 0.55,
      ),
      GerstnerWave(
        direction: vm.Vector2(-0.6, 0.8)..normalize(),
        amplitude: 0.042,
        wavelength: 4.5,
        speed: 1.08,
        steepness: 0.48,
      ),
      GerstnerWave(
        direction: vm.Vector2(0.85, -0.5)..normalize(),
        amplitude: 0.022,
        wavelength: 2.5,
        speed: 1.18,
        steepness: 0.44,
      ),
      GerstnerWave(
        direction: vm.Vector2(-0.35, -0.94)..normalize(),
        amplitude: 0.013,
        wavelength: 1.45,
        speed: 1.28,
        steepness: 0.38,
      ),
    ];

/// Packed GPU parameters for up to [kOceanWaveCount] Gerstner waves.
typedef PackedOceanWaves = ({
  vm.Matrix4 shape,
  vm.Matrix4 motion,
  vm.Vector4 shape4,
  vm.Vector4 motion4,
  vm.Vector4 shape5,
  vm.Vector4 motion5,
});

/// Packs [waves] into the `mat4` + extra `vec4` parameters `ocean.fmat` and
/// `ocean_simple.fmat` read.
///
/// Each wave's `shape` is `(dir.x, dir.z, amplitude, k)` and `motion` is
/// `(omega, q * amplitude, q * k * amplitude, 0)`, where `k = 2π / wavelength`,
/// `omega = speed * sqrt(g / k) * k`, and
/// `q = steepness / (k * amplitude * waveCount)` — the exact terms
/// `WaterSurfaceComponent.evaluateAt` uses, precomputed so the vertex shader
/// does no square roots.
PackedOceanWaves packOceanWaves(List<GerstnerWave> waves) {
  if (waves.length > kOceanWaveCount) {
    throw ArgumentError.value(
      waves.length,
      'waves',
      'the ocean shader evaluates at most $kOceanWaveCount waves',
    );
  }
  final shape = vm.Matrix4.zero();
  final motion = vm.Matrix4.zero();
  final shape4 = vm.Vector4.zero();
  final motion4 = vm.Vector4.zero();
  final shape5 = vm.Vector4.zero();
  final motion5 = vm.Vector4.zero();
  final count = waves.length;
  for (var i = 0; i < count; i++) {
    final wave = waves[i];
    if (wave.amplitude <= 0.0 || wave.wavelength <= 0.0) {
      continue;
    }
    final k = 2 * math.pi / wave.wavelength;
    final omega = wave.speed * math.sqrt(kOceanGravity / k) * k;
    final q = wave.steepness / (k * wave.amplitude * count);
    final sVec = vm.Vector4(wave.direction.x, wave.direction.y, wave.amplitude, k);
    final mVec = vm.Vector4(omega, q * wave.amplitude, q * k * wave.amplitude, 0.0);
    if (i < 4) {
      shape.setColumn(i, sVec);
      motion.setColumn(i, mVec);
    } else if (i == 4) {
      shape4.setFrom(sVec);
      motion4.setFrom(mVec);
    } else if (i == 5) {
      shape5.setFrom(sVec);
      motion5.setFrom(mVec);
    }
  }
  return (
    shape: shape,
    motion: motion,
    shape4: shape4,
    motion4: motion4,
    shape5: shape5,
    motion5: motion5,
  );
}

/// The ocean shader's displacement, in Dart. Test-only: it exists so a test
/// can prove the packed parameters reproduce `WaterSurfaceComponent`.
///
/// Ignores the far-field fade, which starts at [kOceanWaveFadeStart].
vm.Vector3 oceanDisplacementFromPacked(
  PackedOceanWaves packed,
  vm.Vector2 position,
  double time,
) {
  final displacement = vm.Vector3.zero();
  void accumulate(vm.Vector4 s, vm.Vector4 m) {
    if (s.z <= 0.0) return;
    final phase = s.w * (s.x * position.x + s.y * position.y) - m.x * time;
    final c = math.cos(phase);
    final sn = math.sin(phase);
    displacement.x += m.y * s.x * c;
    displacement.y += s.z * sn;
    displacement.z += m.y * s.y * c;
  }

  for (var i = 0; i < 4; i++) {
    accumulate(packed.shape.getColumn(i), packed.motion.getColumn(i));
  }
  accumulate(packed.shape4, packed.motion4);
  accumulate(packed.shape5, packed.motion5);
  return displacement;
}
