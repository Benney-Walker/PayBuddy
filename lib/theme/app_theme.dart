import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'page_transitions.dart';

/// Brand yellow. Always used as a fill with dark text on it.
const Color kYellow = Color(0xFFFFCB05);
const Color kOnYellow = Color(0xFF1A1A1A);

/// Colours from the approved mockups that Material's [ColorScheme] has no slot
/// for (status colours, transaction-type tints and so on).
@immutable
class AppColors extends ThemeExtension<AppColors> {
  const AppColors({
    required this.surface,
    required this.sheet,
    required this.text,
    required this.muted,
    required this.tint,
    required this.accentText,
    required this.outline,
    required this.line,
    required this.ok,
    required this.okBg,
    required this.err,
    required this.errBg,
    required this.warn,
    required this.warnBg,
    required this.inBg,
    required this.inFg,
    required this.outBg,
    required this.outFg,
    required this.airBg,
    required this.airFg,
    required this.agBg,
    required this.agFg,
    required this.mashFg,
    required this.dataBg,
    required this.dataFg,
    required this.balBg,
    required this.balFg,
    required this.selBorder,
    required this.disabledBg,
    required this.disabledText,
    required this.chartIn,
    required this.chartOut,
  });

  final Color surface;
  final Color sheet;
  final Color text;
  final Color muted;
  final Color tint;
  final Color accentText;
  final Color outline;
  final Color line;
  final Color ok;
  final Color okBg;
  final Color err;
  final Color errBg;
  final Color warn;
  final Color warnBg;
  final Color inBg;
  final Color inFg;
  final Color outBg;
  final Color outFg;
  final Color airBg;
  final Color airFg;
  final Color agBg;
  final Color agFg;
  final Color mashFg;
  final Color dataBg;
  final Color dataFg;
  final Color balBg;
  final Color balFg;
  final Color selBorder;
  final Color disabledBg;
  final Color disabledText;

  /// Report chart bars (checked for contrast against the surface).
  final Color chartIn;
  final Color chartOut;

  static const light = AppColors(
    surface: Color(0xFFF5F5F2),
    sheet: Color(0xFFFFFFFF),
    text: Color(0xFF1A1A1A),
    muted: Color(0xFF5C5C5C),
    tint: Color(0xFFFFF3C2),
    accentText: Color(0xFF7A5C00),
    outline: Color(0xFF8C8C8C),
    line: Color(0xFFE6E6E1),
    ok: Color(0xFF1B7A3A),
    okBg: Color(0xFFDDF3E3),
    err: Color(0xFFB3261E),
    errBg: Color(0xFFFCE8E6),
    warn: Color(0xFF7A3E00),
    warnBg: Color(0xFFFFF0DC),
    inBg: Color(0xFFDDF3E3),
    inFg: Color(0xFF1B7A3A),
    outBg: Color(0xFFFFE9D1),
    outFg: Color(0xFFA04E00),
    airBg: Color(0xFFE2E8FF),
    airFg: Color(0xFF2849C7),
    agBg: Color(0xFFDDF3EF),
    agFg: Color(0xFF0F7466),
    mashFg: Color(0xFFB3266B),
    dataBg: Color(0xFFEEE6FA),
    dataFg: Color(0xFF6B3FB5),
    balBg: Color(0xFFECECE8),
    balFg: Color(0xFF444444),
    selBorder: Color(0xFFC99A00),
    disabledBg: Color(0xFFE6E6E1),
    disabledText: Color(0xFF6E6E6E),
    chartIn: Color(0xFF1E7F45),
    chartOut: Color(0xFFC2410C),
  );

  static const dark = AppColors(
    surface: Color(0xFF1E1E1E),
    sheet: Color(0xFF242424),
    text: Color(0xFFF2F2F2),
    muted: Color(0xFFB5B5B5),
    tint: Color(0xFF3A3000),
    accentText: Color(0xFFFFCB05),
    outline: Color(0xFF5A5A5A),
    line: Color(0xFF2E2E2E),
    ok: Color(0xFF6FD08C),
    okBg: Color(0xFF173A22),
    err: Color(0xFFFF9A8A),
    errBg: Color(0xFF3D1C18),
    warn: Color(0xFFFFC58A),
    warnBg: Color(0xFF3A2A12),
    inBg: Color(0xFF173A22),
    inFg: Color(0xFF6FD08C),
    outBg: Color(0xFF3A2A12),
    outFg: Color(0xFFFFB45C),
    airBg: Color(0xFF1C2647),
    airFg: Color(0xFF9DB2FF),
    agBg: Color(0xFF133430),
    agFg: Color(0xFF7FD6C8),
    mashFg: Color(0xFFFF9CC8),
    dataBg: Color(0xFF2C2142),
    dataFg: Color(0xFFC6A8FF),
    balBg: Color(0xFF2E2E2E),
    balFg: Color(0xFFD0D0D0),
    selBorder: Color(0xFFFFCB05),
    disabledBg: Color(0xFF2A2A2A),
    disabledText: Color(0xFF8A8A8A),
    chartIn: Color(0xFF3FA865),
    chartOut: Color(0xFFC2620C),
  );

  @override
  AppColors copyWith() => this;

  @override
  AppColors lerp(ThemeExtension<AppColors>? other, double t) => t < 0.5 ? this : (other as AppColors? ?? this);
}

extension AppColorsX on BuildContext {
  AppColors get c => Theme.of(this).extension<AppColors>()!;
}

/// The phone's status bar and navigation buttons stay visible but see-through,
/// so PayBuddy's own background shows behind them and the app looks full
/// screen (Ben, 26 Dec, like the MTN app). Icons are dark in light mode and
/// light in dark mode. Used for the whole app and for every app bar.
SystemUiOverlayStyle systemBarsStyle(Brightness brightness) {
  final dark = brightness == Brightness.dark;
  final icons = dark ? Brightness.light : Brightness.dark;
  return SystemUiOverlayStyle(
    statusBarColor: Colors.transparent,
    statusBarIconBrightness: icons,
    statusBarBrightness: brightness, // iOS only
    systemStatusBarContrastEnforced: false,
    systemNavigationBarColor: Colors.transparent,
    systemNavigationBarDividerColor: Colors.transparent,
    systemNavigationBarIconBrightness: icons,
    systemNavigationBarContrastEnforced: false,
  );
}

ThemeData buildTheme(Brightness brightness) {
  final dark = brightness == Brightness.dark;
  final c = dark ? AppColors.dark : AppColors.light;
  final bg = dark ? const Color(0xFF121212) : Colors.white;
  final scheme = ColorScheme(
    brightness: brightness,
    primary: kYellow,
    onPrimary: kOnYellow,
    primaryContainer: c.tint,
    onPrimaryContainer: c.text,
    secondary: c.accentText,
    onSecondary: dark ? kOnYellow : Colors.white,
    error: c.err,
    onError: dark ? kOnYellow : Colors.white,
    errorContainer: c.errBg,
    onErrorContainer: c.err,
    surface: bg,
    onSurface: c.text,
    onSurfaceVariant: c.muted,
    surfaceContainerLowest: bg,
    surfaceContainerLow: c.surface,
    surfaceContainer: c.surface,
    surfaceContainerHigh: c.sheet,
    surfaceContainerHighest: c.surface,
    outline: c.outline,
    outlineVariant: c.line,
  );

  final base = ThemeData(
    useMaterial3: true,
    brightness: brightness,
    colorScheme: scheme,
    scaffoldBackgroundColor: bg,
    fontFamily: 'Inter',
    extensions: [c],
    // Ben, 1 Jan: pages slide in from the right; Back slides them away.
    pageTransitionsTheme: const PageTransitionsTheme(
      builders: {
        TargetPlatform.android: SlidePageTransitionsBuilder(),
        TargetPlatform.iOS: SlidePageTransitionsBuilder(),
        TargetPlatform.linux: SlidePageTransitionsBuilder(),
        TargetPlatform.macOS: SlidePageTransitionsBuilder(),
        TargetPlatform.windows: SlidePageTransitionsBuilder(),
        TargetPlatform.fuchsia: SlidePageTransitionsBuilder(),
      },
    ),
  );

  const shape = StadiumBorder();
  const minSize = Size(64, 56);

  return base.copyWith(
    textTheme: base.textTheme.apply(bodyColor: c.text, displayColor: c.text),
    appBarTheme: AppBarTheme(
      backgroundColor: bg,
      foregroundColor: c.text,
      elevation: 0,
      scrolledUnderElevation: 0,
      centerTitle: false,
      systemOverlayStyle: systemBarsStyle(brightness),
      titleTextStyle: TextStyle(fontFamily: 'Inter', fontSize: 22, fontWeight: FontWeight.w700, color: c.text),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        backgroundColor: kYellow,
        foregroundColor: kOnYellow,
        disabledBackgroundColor: c.disabledBg,
        disabledForegroundColor: c.disabledText,
        minimumSize: minSize,
        shape: shape,
        textStyle: const TextStyle(fontFamily: 'Inter', fontSize: 17, fontWeight: FontWeight.w700),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        foregroundColor: c.text,
        minimumSize: minSize,
        shape: shape,
        side: BorderSide(color: c.outline),
        textStyle: const TextStyle(fontFamily: 'Inter', fontSize: 16, fontWeight: FontWeight.w600),
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(
        foregroundColor: c.accentText,
        minimumSize: const Size(48, 48),
        textStyle: const TextStyle(fontFamily: 'Inter', fontSize: 15, fontWeight: FontWeight.w600),
      ),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: c.surface,
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 18),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: BorderSide(color: c.outline),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: BorderSide(color: c.outline),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: BorderSide(color: dark ? kYellow : c.selBorder, width: 2),
      ),
      labelStyle: TextStyle(color: c.muted),
    ),
    navigationBarTheme: NavigationBarThemeData(
      backgroundColor: bg,
      indicatorColor: c.tint,
      elevation: 0,
      // Selected icon dark on the pale pill (yellow in dark mode), so it
      // never turns white and vanishes (Ben, 27 Dec). Others use the text colour.
      iconTheme: WidgetStateProperty.resolveWith(
        (s) => IconThemeData(color: s.contains(WidgetState.selected) ? (dark ? kYellow : kOnYellow) : c.text),
      ),
      labelTextStyle: WidgetStatePropertyAll(
        TextStyle(fontFamily: 'Inter', fontSize: 12, fontWeight: FontWeight.w600, color: c.text),
      ),
    ),
    bottomSheetTheme: BottomSheetThemeData(
      backgroundColor: c.sheet,
      showDragHandle: true,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
    ),
    chipTheme: ChipThemeData(
      backgroundColor: Colors.transparent,
      selectedColor: c.tint,
      side: BorderSide(color: c.outline),
      labelStyle: TextStyle(fontFamily: 'Inter', fontSize: 14, fontWeight: FontWeight.w600, color: c.text),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
    ),
    dividerTheme: DividerThemeData(color: c.line, space: 1, thickness: 1),
    switchTheme: SwitchThemeData(
      thumbColor: WidgetStateProperty.resolveWith((s) => s.contains(WidgetState.selected) ? kOnYellow : c.outline),
      trackColor: WidgetStateProperty.resolveWith((s) => s.contains(WidgetState.selected) ? kYellow : c.line),
    ),
    snackBarTheme: const SnackBarThemeData(behavior: SnackBarBehavior.floating),
  );
}
