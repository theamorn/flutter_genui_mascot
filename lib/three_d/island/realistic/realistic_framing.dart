/// Filmic aspect-aware camera framing, sky elevation, fireworks bounds, and
/// film-LUT blend curves for Super Ultra Realistic mode.
///
/// Pure Dart + `vector_math`; no `flutter_gpu` imports so every framing and
/// frustum guarantee can be verified headlessly via `flutter test`.
library;

import 'dart:math' as math;

import 'package:gen_ui/three_d/island/super_ultra/sky_path.dart'
    show kMoonTransitHour;
import 'package:vector_math/vector_math.dart' as vm;

/// Latitude used by `DayNightCycleComponent` in Realistic mode so midday sun
/// peaks near `15.5°` (90° - 74.5°), sitting cleanly inside the `40°` vertical
/// viewport with `polar = -0.02 rad` (`21.15°` top edge).
const double kRealisticSunLatitude = 74.5;

/// Peak lunar transit elevation (14.5°) so the moon at `01:30` stays well
/// below the `40°` viewport's top edge.
const double kRealisticMoonPeakElevation = 14.5 * math.pi / 180.0;

/// Filmic landscape vertical FOV in degrees for orbit mode.
const double kRealisticOrbitFovDegrees = 40.0;

/// Filmic vertical FOV in degrees for over-the-shoulder (OTS) chase camera.
const double kRealisticOtsFovDegrees = 42.0;

/// Camera far clip plane in metres, covering the 480 m extended ocean and
/// distant horizon archipelago (`r = 160..360 m`) with comfortable margin.
const double kRealisticFarPlane = 760.0;

/// Resolved orbit camera framing parameters for a given viewport aspect ratio.
class RealisticCameraFraming {
  const RealisticCameraFraming({
    required this.fovDegrees,
    required this.distance,
    required this.polar,
    required this.target,
    required this.minDistance,
    required this.maxDistance,
    required this.farPlane,
  });

  final double fovDegrees;
  final double distance;
  final double polar;
  final vm.Vector3 target;
  final double minDistance;
  final double maxDistance;
  final double farPlane;

  /// Visible vertical world span at the orbit target plane.
  double get verticalSpanAtTarget =>
      2.0 * distance * math.tan(fovDegrees * math.pi / 360.0);

  /// Visible horizontal world span at the orbit target plane for [aspectRatio].
  double horizontalSpanAtTarget(double aspectRatio) =>
      verticalSpanAtTarget * aspectRatio;
}

/// Computes cinematic aspect-aware orbit framing for Realistic mode.
///
/// * Landscape (`aspectRatio >= 1.0`): tight filmic `40°` vertical FOV at
///   `38 m` fullscreen (`34 m` inline preview), slight upward tilt
///   `polar = -0.02 rad`, `target = (0, 3.4, 0)`.
/// * Portrait (`aspectRatio < 1.0`): smoothly opens framing and pulls distance
///   out (clamped cleanly to ~52–68 m on typical portrait phones) so the
///   horizontal world span at island center stays `>= 28.0 m` and the cove,
///   dock, wet shoreline, and `฿X` fireworks never crop.
RealisticCameraFraming computeRealisticOrbitFraming({
  required double aspectRatio,
  required bool inlinePreview,
}) {
  final aspect = (aspectRatio.isFinite && aspectRatio > 0.1)
      ? aspectRatio
      : 1.0;
  final baseDistance = inlinePreview ? 34.0 : 38.0;
  final target = vm.Vector3(0.0, 3.4, 0.0);

  if (aspect >= 1.0) {
    return RealisticCameraFraming(
      fovDegrees: kRealisticOrbitFovDegrees,
      distance: baseDistance,
      polar: -0.02,
      target: target,
      minDistance: 16.0,
      maxDistance: 96.0,
      farPlane: kRealisticFarPlane,
    );
  }

  // Smoothly widen vertical FOV slightly on tall portrait viewports (40° -> 52°,
  // still more cinematic than Super Ultra's 58°) while widening orbit distance
  // so horizontal world span at island center stays >= 28.0 m within ~52..68 m.
  final portraitT = ((1.0 - aspect) / (1.0 - 0.45)).clamp(0.0, 1.0);
  final smoothT = portraitT * portraitT * (3.0 - 2.0 * portraitT);
  final fovDegrees = kRealisticOrbitFovDegrees + 12.0 * smoothT;
  final halfFovRad = fovDegrees * math.pi / 360.0;
  final minHorizontalSpan = inlinePreview ? 26.5 : 28.4;
  final neededDistance =
      minHorizontalSpan / (2.0 * math.tan(halfFovRad) * aspect);
  final distance = neededDistance.clamp(baseDistance, 74.0);

  return RealisticCameraFraming(
    fovDegrees: fovDegrees,
    distance: distance,
    polar: -0.02,
    target: target,
    minDistance: 16.0,
    maxDistance: 96.0,
    farPlane: kRealisticFarPlane,
  );
}

/// World-space placement and glyph half-extents for `฿X` sky fireworks.
class RealisticFireworksLayout {
  const RealisticFireworksLayout({
    required this.blastCenter,
    required this.textHalfWidth,
    required this.textHalfHeight,
  });

  final vm.Vector3 blastCenter;
  final double textHalfWidth;
  final double textHalfHeight;
}

/// Computes `฿X` sky fireworks placement and half-extents guaranteed to stay
/// comfortably inside the vertical & horizontal frustum on both portrait phones
/// (`393×852`) and compact inline GenUI chat cards (`340×248`).
RealisticFireworksLayout computeRealisticFireworksLayout({
  required double aspectRatio,
  required bool inlinePreview,
}) {
  final aspect = (aspectRatio.isFinite && aspectRatio > 0.1)
      ? aspectRatio
      : 1.0;
  final framing = computeRealisticOrbitFraming(
    aspectRatio: aspect,
    inlinePreview: inlinePreview,
  );

  // Center the detonation closely over the island so any orbit azimuth keeps
  // the full `฿X` banner symmetrically framed without side-edge clipping.
  final blastY = inlinePreview ? 8.0 : 8.6;
  final blastCenter = vm.Vector3(0.2, blastY, -0.5);
  final radialOffset = math.sqrt(
    blastCenter.x * blastCenter.x + blastCenter.z * blastCenter.z,
  );
  final dy = blastCenter.y - framing.target.y;
  final cosPolar = math.cos(framing.polar);
  final sinPolar = math.sin(framing.polar);

  // Worst-case closest view-space depth across all orbit azimuths.
  final minDepth = math.max(
    1.0,
    framing.distance + dy * (-sinPolar) - radialOffset * cosPolar,
  );

  // Respect the tighter of the active FOV and the nominal 40° FOV so glyphs
  // remain safely unclipped under both envelopes.
  final tightHalfFovRad =
      math.min(framing.fovDegrees, kRealisticOrbitFovDegrees) * math.pi / 360.0;
  final frustumHalfHeight = minDepth * math.tan(tightHalfFovRad);
  final frustumHalfWidth = frustumHalfHeight * aspect;

  final desiredHalfWidth = inlinePreview ? 5.4 : 6.2;
  final desiredHalfHeight = inlinePreview ? 3.5 : 4.1;

  final maxHalfWidth = math.max(1.5, frustumHalfWidth * 0.82 - radialOffset);
  final maxHalfHeight = math.max(
    1.2,
    frustumHalfHeight * 0.85 - (dy * cosPolar + radialOffset * sinPolar.abs()),
  );

  final textHalfWidth = math.min(desiredHalfWidth, maxHalfWidth);
  final textHalfHeight = math.min(
    desiredHalfHeight,
    math.min(maxHalfHeight, textHalfWidth * 0.72),
  );

  return RealisticFireworksLayout(
    blastCenter: blastCenter,
    textHalfWidth: textHalfWidth,
    textHalfHeight: textHalfHeight,
  );
}

/// Unit direction vector toward the moon at [timeOfDay] (`0..24`), transiting
/// at [kMoonTransitHour] (`01:30`) at [kRealisticMoonPeakElevation] (`14.5°`).
vm.Vector3 realisticMoonDirectionFor(double timeOfDay) {
  var hourAngle = (timeOfDay - kMoonTransitHour) / 24.0 * 2.0 * math.pi;
  hourAngle = math.atan2(math.sin(hourAngle), math.cos(hourAngle));
  final elevation = kRealisticMoonPeakElevation * math.cos(hourAngle);
  final azimuth = math.pi - hourAngle;
  return vm.Vector3(
    math.cos(elevation) * math.sin(azimuth),
    math.sin(elevation),
    math.cos(elevation) * math.cos(azimuth),
  );
}

/// Smooth 3D film LUT blend strength for Realistic mode:
/// `~0.72` in clear daylight / golden hour, easing down to `0.55` in heavy
/// rain and `0.45` at night so dark scenes stay clean and uncrushed.
double realisticLutBlendFor({required double night, required double rain}) {
  final n = night.clamp(0.0, 1.0);
  final r = rain.clamp(0.0, 1.0);
  final clearBlend = 0.72 + (0.45 - 0.72) * n;
  final rainBlend = 0.55 + (0.45 - 0.55) * n;
  return (clearBlend + (rainBlend - clearBlend) * r).clamp(0.0, 1.0);
}

/// Computes the `OrbitCameraController.dollyBy` input that smoothly eases an
/// existing attached controller from [currentDistance] to [targetDistance]
/// without replacing the controller instance.
double computeInPlaceDollyAmount({
  required double currentDistance,
  required double targetDistance,
  required double dollySpeed,
}) {
  if (dollySpeed <= 0.0) {
    return 0.0;
  }
  final safeCurrent = math.max(currentDistance, 1e-3);
  final safeTarget = math.max(targetDistance, 1e-3);
  return -math.log(safeTarget / safeCurrent) / dollySpeed;
}

/// Clamps [rawPolar] into `[minPolar, maxPolar]` matching
/// `OrbitCameraController`'s constructor clamping so a subsequent
/// `orbitBy(turn, targetPolar - startPolar)` lands on [targetPolar] without
/// overshooting when exiting Realistic mode (`polar = -0.02`) into Normal/Ultra
/// (`minPolar = 0.12`).
double clampOrbitStartPolar({
  required double rawPolar,
  required double minPolar,
  required double maxPolar,
}) =>
    rawPolar.clamp(minPolar, maxPolar);
