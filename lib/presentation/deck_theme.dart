// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_deck/flutter_deck.dart';

/// Official GDG DevFest 2026 Brand Guidelines color tokens (bright-projector
/// first, restrained pastel bias for calm high-contrast readability).
class DevFestColors {
  DevFestColors._();

  // Canvas & Ink
  static const Color offWhite = Color(0xFFF0F0F0);
  static const Color pureWhite = Color(0xFFFFFFFF);
  static const Color black02 = Color(0xFF1E1E1E);
  static const Color inkMuted = Color(0xFF4A4A4A);
  static const Color darkCard = Color(0xFF27272A);
  static const Color darkInkMuted = Color(0xFFB8B8C2);

  // Core Google Accents
  static const Color blue = Color(0xFF4285F4);
  static const Color green = Color(0xFF34A853);
  static const Color yellow = Color(0xFFF9AB00);
  static const Color red = Color(0xFFEA4335);

  // Official DevFest 2026 Soft Pastels (primary button/card/section fills)
  static const Color pastelBlue = Color(0xFFC3ECF6);
  static const Color pastelGreen = Color(0xFFCCF6C5);
  static const Color pastelYellow = Color(0xFFFFE7A5);
  static const Color pastelRed = Color(0xFFF8D8D8);

  // Official DevFest 2026 Halftones (sparingly for dots & syntax accents)
  static const Color halftoneBlue = Color(0xFF57CAFF);
  static const Color halftoneGreen = Color(0xFF5CDB6D);
  static const Color halftoneYellow = Color(0xFFFFD427);
  static const Color halftonePink = Color(0xFFFF7DAF);

  // Dark-mode adaptive section backgrounds
  static const Color darkPastelBlue = Color(0xFF172A36);
  static const Color darkPastelGreen = Color(0xFF1B2E22);
  static const Color darkPastelPink = Color(0xFF331F25);

  // Live Demo Dark Stage Bezel
  static const Color stageBg = Color(0xFF0D1117);
  static const Color stageCard = Color(0xFF161B22);
  static const Color stageBorder = Color(0xFF30363D);

  // Muted modality card tokens (Slide 7)
  static const Color mutedSurface = Color(0xFFE7E9ED);
  static const Color mutedInk = Color(0xFF475569);
  static const Color mutedSubInk = Color(0xFF64748B);
  static const Color mutedBorder = Color(0xFF94A3B8);
}

const List<String> kDevFestDisplayFontFallback = <String>[
  'Google Sans',
  'Plus Jakarta Sans',
  '.SF Pro Display',
  'Helvetica Neue',
  'sans-serif',
];

const List<String> kDevFestMonoFontFallback = <String>[
  'JetBrains Mono',
  'SF Mono',
  'Menlo',
  'Roboto Mono',
  'monospace',
];

bool devFestIsDark(BuildContext context) =>
    Theme.of(context).brightness == Brightness.dark;

Color devFestCanvasColor(BuildContext context) =>
    devFestIsDark(context) ? DevFestColors.black02 : DevFestColors.offWhite;

Color devFestCardColor(BuildContext context) =>
    devFestIsDark(context) ? DevFestColors.darkCard : DevFestColors.pureWhite;

Color devFestInkColor(BuildContext context) =>
    devFestIsDark(context) ? DevFestColors.offWhite : DevFestColors.black02;

Color devFestMutedInkColor(BuildContext context) =>
    devFestIsDark(context) ? DevFestColors.darkInkMuted : DevFestColors.inkMuted;

Color devFestBorderColor(BuildContext context) =>
    devFestIsDark(context) ? DevFestColors.offWhite : DevFestColors.black02;

TextStyle devFestDisplayStyle({
  double fontSize = 40,
  FontWeight fontWeight = FontWeight.w800,
  Color? color,
  double height = 1.12,
  double? letterSpacing,
}) {
  return TextStyle(
    fontFamily: 'SF Pro Display',
    fontFamilyFallback: kDevFestDisplayFontFallback,
    fontSize: fontSize,
    fontWeight: fontWeight,
    color: color,
    height: height,
    letterSpacing: letterSpacing ?? (fontSize >= 46 ? -1.3 : -0.8),
  );
}

TextStyle devFestMonoStyle({
  double fontSize = 15,
  FontWeight fontWeight = FontWeight.w600,
  Color? color,
  double height = 1.45,
  double letterSpacing = 0.1,
}) {
  return TextStyle(
    fontFamily: 'SF Mono',
    fontFamilyFallback: kDevFestMonoFontFallback,
    fontSize: fontSize,
    fontWeight: fontWeight,
    color: color,
    height: height,
    letterSpacing: letterSpacing,
  );
}

FlutterDeckThemeData buildDevFestLightTheme() {
  final material = ThemeData(
    useMaterial3: true,
    brightness: Brightness.light,
    scaffoldBackgroundColor: DevFestColors.offWhite,
    colorScheme: const ColorScheme.light(
      primary: DevFestColors.blue,
      secondary: DevFestColors.green,
      tertiary: DevFestColors.yellow,
      error: DevFestColors.red,
      surface: DevFestColors.offWhite,
      onSurface: DevFestColors.black02,
      onPrimary: DevFestColors.pureWhite,
    ),
    fontFamily: 'SF Pro Display',
    fontFamilyFallback: kDevFestDisplayFontFallback,
  );

  final textTheme = FlutterDeckTextTheme(
    display: devFestDisplayStyle(fontSize: 56, color: DevFestColors.black02),
    header: devFestDisplayStyle(fontSize: 40, color: DevFestColors.black02),
    title: devFestDisplayStyle(fontSize: 28, color: DevFestColors.black02),
    subtitle: devFestMonoStyle(
      fontSize: 18,
      fontWeight: FontWeight.w700,
      color: DevFestColors.black02,
    ),
    bodyLarge: devFestDisplayStyle(
      fontSize: 22,
      fontWeight: FontWeight.w600,
      color: DevFestColors.black02,
      height: 1.35,
      letterSpacing: -0.2,
    ),
    bodyMedium: devFestMonoStyle(
      fontSize: 16,
      color: DevFestColors.inkMuted,
    ),
    bodySmall: devFestMonoStyle(
      fontSize: 13,
      color: DevFestColors.inkMuted,
    ),
  );

  return FlutterDeckThemeData.fromThemeAndText(material, textTheme).copyWith(
    slideTheme: const FlutterDeckSlideThemeData(
      backgroundColor: DevFestColors.offWhite,
      color: DevFestColors.black02,
    ),
    codeHighlightTheme: FlutterDeckCodeHighlightThemeData(
      backgroundColor: DevFestColors.stageCard,
      textStyle: devFestMonoStyle(
        fontSize: 16,
        color: const Color(0xFFE6EDF3),
        height: 1.65,
      ),
    ),
  );
}

FlutterDeckThemeData buildDevFestDarkTheme() {
  final material = ThemeData(
    useMaterial3: true,
    brightness: Brightness.dark,
    scaffoldBackgroundColor: DevFestColors.black02,
    colorScheme: const ColorScheme.dark(
      primary: DevFestColors.halftoneBlue,
      secondary: DevFestColors.halftoneGreen,
      tertiary: DevFestColors.halftoneYellow,
      error: DevFestColors.red,
      surface: DevFestColors.black02,
      onSurface: DevFestColors.offWhite,
      onPrimary: DevFestColors.black02,
    ),
    fontFamily: 'SF Pro Display',
    fontFamilyFallback: kDevFestDisplayFontFallback,
  );

  final textTheme = FlutterDeckTextTheme(
    display: devFestDisplayStyle(fontSize: 56, color: DevFestColors.offWhite),
    header: devFestDisplayStyle(fontSize: 40, color: DevFestColors.offWhite),
    title: devFestDisplayStyle(fontSize: 28, color: DevFestColors.offWhite),
    subtitle: devFestMonoStyle(
      fontSize: 18,
      fontWeight: FontWeight.w700,
      color: DevFestColors.offWhite,
    ),
    bodyLarge: devFestDisplayStyle(
      fontSize: 22,
      fontWeight: FontWeight.w600,
      color: DevFestColors.offWhite,
      height: 1.35,
      letterSpacing: -0.2,
    ),
    bodyMedium: devFestMonoStyle(
      fontSize: 16,
      color: DevFestColors.darkInkMuted,
    ),
    bodySmall: devFestMonoStyle(
      fontSize: 13,
      color: DevFestColors.darkInkMuted,
    ),
  );

  return FlutterDeckThemeData.fromThemeAndText(material, textTheme).copyWith(
    slideTheme: const FlutterDeckSlideThemeData(
      backgroundColor: DevFestColors.black02,
      color: DevFestColors.offWhite,
    ),
    codeHighlightTheme: FlutterDeckCodeHighlightThemeData(
      backgroundColor: DevFestColors.stageCard,
      textStyle: devFestMonoStyle(
        fontSize: 16,
        color: const Color(0xFFE6EDF3),
        height: 1.65,
      ),
    ),
  );
}
