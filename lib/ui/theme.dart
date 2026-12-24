/// Sonara design system: true-black AMOLED flagship theme, vibrant
/// accents, and the motion tokens every transition uses.
///
/// Motion rules (see docs/DESIGN.md): nothing cuts abruptly. Page
/// changes slide/fade with emphasized easing, the mini-player morphs
/// into the full player through a Hero artwork flight, sheets spring
/// up, list items stagger in once, and play/pause morphs its icon.
library;

import 'package:flutter/cupertino.dart' show CupertinoPageTransitionsBuilder;
import 'package:flutter/material.dart';

import '../state/store.dart';

/// Accent palette the user can pick from in Settings.
const List<({String name, Color color})> accentPalette = [
  (name: 'Violet', color: Color(0xFF8B6CFF)),
  (name: 'Coral', color: Color(0xFFFF6B6B)),
  (name: 'Mint', color: Color(0xFF34D399)),
  (name: 'Sky', color: Color(0xFF38BDF8)),
  (name: 'Amber', color: Color(0xFFF5B544)),
  (name: 'Pink', color: Color(0xFFF472B6)),
];

/// Motion tokens: one duration/curve language across the app.
abstract final class Motion {
  // Fast, YouTube-like: UI answers instantly, nothing drags.
  static const Duration micro = Duration(milliseconds: 150);
  static const Duration standard = Duration(milliseconds: 240);
  static const Duration emphasized = Duration(milliseconds: 380);
  static const Duration hero = Duration(milliseconds: 440);

  static const Curve easeOut = Curves.easeOutCubic;
  static const Curve emphasizedCurve = Cubic(0.2, 0.0, 0.0, 1.0);
  static const Curve spring = Curves.easeOutBack;
}

/// Builds the app theme. [AppThemeMode.black] is the flagship:
/// pure #000000 base for AMOLED battery savings, surfaces lifted
/// just enough to read as elevation, white text at full contrast.
ThemeData sonaraTheme({
  required AppThemeMode mode,
  required int accentIndex,
  Brightness? systemBrightness,
}) {
  final accent = accentPalette[accentIndex % accentPalette.length].color;
  final dark = switch (mode) {
    AppThemeMode.black || AppThemeMode.dark => true,
    AppThemeMode.light => false,
    AppThemeMode.system => systemBrightness != Brightness.light,
  };
  final pureBlack =
      mode == AppThemeMode.black || (mode == AppThemeMode.system && dark);

  final scheme =
      ColorScheme.fromSeed(
        seedColor: accent,
        brightness: dark ? Brightness.dark : Brightness.light,
      ).copyWith(
        primary: accent,
        surface: dark
            ? (pureBlack ? const Color(0xFF000000) : const Color(0xFF0B0B0D))
            : const Color(0xFFF6F5FA),
        surfaceContainerLowest: dark
            ? const Color(0xFF000000)
            : const Color(0xFFFFFFFF),
        surfaceContainerLow: dark
            ? const Color(0xFF0D0D13)
            : const Color(0xFFEFEDF5),
        surfaceContainer: dark
            ? const Color(0xFF14141D)
            : const Color(0xFFE9E6F2),
        surfaceContainerHigh: dark
            ? const Color(0xFF1C1C28)
            : const Color(0xFFDFDAEE),
        surfaceContainerHighest: dark
            ? const Color(0xFF262635)
            : const Color(0xFFD3CCE6),
        onSurface: dark ? const Color(0xFFFFFFFF) : const Color(0xFF14121F),
        onSurfaceVariant: dark
            ? const Color(0xFFB9B9CC)
            : const Color(0xFF4A4763),
        outlineVariant: dark
            ? const Color(0xFF2A2A3A)
            : const Color(0xFFCFC9E2),
      );

  final base = ThemeData(
    useMaterial3: true,
    fontFamily: 'PlusJakartaSans',
    colorScheme: scheme,
    scaffoldBackgroundColor: scheme.surface,
    visualDensity: VisualDensity.standard,
  );

  return base.copyWith(
    textTheme: base.textTheme.copyWith(
      displaySmall: TextStyle(
        fontSize: 34,
        fontWeight: FontWeight.w900,
        letterSpacing: -0.8,
        color: scheme.onSurface,
      ),
      headlineSmall: TextStyle(
        fontSize: 24,
        fontWeight: FontWeight.w900,
        letterSpacing: -0.5,
        color: scheme.onSurface,
      ),
      titleLarge: TextStyle(
        fontSize: 20,
        fontWeight: FontWeight.w800,
        letterSpacing: -0.4,
        color: scheme.onSurface,
      ),
      titleMedium: TextStyle(
        fontSize: 16,
        fontWeight: FontWeight.w700,
        letterSpacing: -0.2,
        color: scheme.onSurface,
      ),
      bodyMedium: TextStyle(
        fontSize: 14.5,
        height: 1.45,
        color: scheme.onSurface,
      ),
      bodySmall: TextStyle(
        fontSize: 13,
        height: 1.4,
        color: scheme.onSurfaceVariant,
      ),
    ),
    appBarTheme: AppBarTheme(
      backgroundColor: scheme.surface,
      foregroundColor: scheme.onSurface,
      elevation: 0,
      scrolledUnderElevation: 0,
      centerTitle: false,
      titleTextStyle: TextStyle(
        color: scheme.onSurface,
        fontSize: 22,
        fontWeight: FontWeight.w800,
        letterSpacing: -0.4,
      ),
    ),
    navigationBarTheme: NavigationBarThemeData(
      // Transparent: the shell draws a floating glass pill behind it.
      backgroundColor: Colors.transparent,
      surfaceTintColor: Colors.transparent,
      indicatorColor: accent.withValues(alpha: 0.26),
      elevation: 0,
      height: 72,
      labelTextStyle: WidgetStateProperty.resolveWith(
        (states) => TextStyle(
          fontSize: 12,
          fontWeight: states.contains(WidgetState.selected)
              ? FontWeight.w700
              : FontWeight.w500,
          color: states.contains(WidgetState.selected)
              ? scheme.onSurface
              : scheme.onSurfaceVariant,
        ),
      ),
    ),
    cardTheme: CardThemeData(
      color: scheme.surfaceContainer,
      elevation: 0,
      margin: EdgeInsets.zero,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
    ),
    chipTheme: base.chipTheme.copyWith(
      backgroundColor: dark
          ? Colors.white.withValues(alpha: 0.07)
          : scheme.surfaceContainer,
      selectedColor: accent,
      checkmarkColor: scheme.onPrimary,
      showCheckmark: false,
      labelStyle: TextStyle(
        fontSize: 13.5,
        fontWeight: FontWeight.w700,
        color: scheme.onSurface,
      ),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(999),
        side: BorderSide(
          color: dark
              ? Colors.white.withValues(alpha: 0.10)
              : Colors.black.withValues(alpha: 0.06),
        ),
      ),
      side: BorderSide.none,
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        minimumSize: const Size(48, 52),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        textStyle: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
      ),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: scheme.surfaceContainer,
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(16),
        borderSide: BorderSide.none,
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(16),
        borderSide: BorderSide.none,
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(16),
        borderSide: BorderSide(color: accent, width: 1.6),
      ),
    ),
    sliderTheme: SliderThemeData(
      activeTrackColor: accent,
      thumbColor: accent,
      inactiveTrackColor: scheme.surfaceContainerHighest,
      trackHeight: 4,
      thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 7),
      overlayShape: const RoundSliderOverlayShape(overlayRadius: 18),
    ),
    bottomSheetTheme: BottomSheetThemeData(
      backgroundColor: dark
          ? const Color(0xFF101018)
          : scheme.surfaceContainerLow,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      showDragHandle: true,
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: scheme.surfaceContainerLow,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(28)),
    ),
    listTileTheme: ListTileThemeData(
      iconColor: scheme.onSurfaceVariant,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
    ),
    snackBarTheme: SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      backgroundColor: dark
          ? const Color(0xFF1E1E2A)
          : scheme.surfaceContainerHighest,
      contentTextStyle: TextStyle(
        color: scheme.onSurface,
        fontSize: 14,
        fontWeight: FontWeight.w600,
      ),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(
          color: dark
              ? Colors.white.withValues(alpha: 0.12)
              : Colors.black.withValues(alpha: 0.06),
        ),
      ),
    ),
    segmentedButtonTheme: SegmentedButtonThemeData(
      style: ButtonStyle(
        backgroundColor: WidgetStateProperty.resolveWith(
          (states) => states.contains(WidgetState.selected)
              ? accent
              : (dark
                    ? Colors.white.withValues(alpha: 0.06)
                    : scheme.surfaceContainer),
        ),
        foregroundColor: WidgetStateProperty.resolveWith(
          (states) => states.contains(WidgetState.selected)
              ? scheme.onPrimary
              : scheme.onSurfaceVariant,
        ),
        side: WidgetStatePropertyAll(
          BorderSide(
            color: dark
                ? Colors.white.withValues(alpha: 0.10)
                : Colors.black.withValues(alpha: 0.08),
          ),
        ),
        shape: WidgetStatePropertyAll(
          RoundedRectangleBorder(borderRadius: BorderRadius.circular(999)),
        ),
        textStyle: const WidgetStatePropertyAll(
          TextStyle(fontSize: 13.5, fontWeight: FontWeight.w700),
        ),
      ),
    ),
    switchTheme: SwitchThemeData(
      thumbColor: WidgetStateProperty.resolveWith(
        (states) => states.contains(WidgetState.selected)
            ? scheme.onPrimary
            : scheme.onSurfaceVariant,
      ),
      trackColor: WidgetStateProperty.resolveWith(
        (states) => states.contains(WidgetState.selected)
            ? accent
            : scheme.surfaceContainerHighest,
      ),
      trackOutlineColor: const WidgetStatePropertyAll(Colors.transparent),
    ),
    pageTransitionsTheme: const PageTransitionsTheme(
      builders: {
        TargetPlatform.android: FadeUpwardsPageTransitionsBuilder(),
        TargetPlatform.iOS: CupertinoPageTransitionsBuilder(),
        TargetPlatform.linux: FadeUpwardsPageTransitionsBuilder(),
        TargetPlatform.macOS: FadeUpwardsPageTransitionsBuilder(),
        TargetPlatform.windows: FadeUpwardsPageTransitionsBuilder(),
      },
    ),
  );
}

/// Deterministic artwork fallback colors per title, so missing covers
/// still look designed instead of blank.
Color artworkColor(String seed, Brightness brightness) {
  const palette = [
    Color(0xFF8B6CFF),
    Color(0xFFFF6B6B),
    Color(0xFF34D399),
    Color(0xFF38BDF8),
    Color(0xFFF5B544),
    Color(0xFFF472B6),
    Color(0xFF2DD4BF),
    Color(0xFFA3E635),
  ];
  var hash = 0;
  for (final unit in seed.codeUnits) {
    hash = (hash * 31 + unit) & 0x7fffffff;
  }
  return palette[hash % palette.length];
}
