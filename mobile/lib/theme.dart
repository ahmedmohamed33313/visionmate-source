import 'package:flutter/material.dart';

/// One palette, three looks: dark (default), light, and the black/yellow
/// high-contrast mode from the accessibility settings. Widgets read colours
/// from [VmColors]; the app rebuilds when the mode changes.
enum VmMode { dark, light, highContrast }

class VmColors {
  static VmMode mode = VmMode.dark;

  static bool get isLight => mode == VmMode.light;
  static bool get isHc => mode == VmMode.highContrast;

  static Color _pick(Color dark, Color light, Color hc) =>
      isHc ? hc : (isLight ? light : dark);

  static Color get bg => _pick(const Color(0xFF0A111F), const Color(0xFFF3F6FB), Colors.black);
  static Color get surface => _pick(const Color(0xFF121C2E), Colors.white, Colors.black);
  static Color get surfaceAlt => _pick(const Color(0xFF1A2842), const Color(0xFFE8EFF9), const Color(0xFF111111));
  static Color get border => _pick(const Color(0xFF263754), const Color(0xFFD3DDEB), const Color(0xFFFFE066));
  static Color get text => _pick(const Color(0xFFF3F6FB), const Color(0xFF0B1424), const Color(0xFFFFE066));
  static Color get textDim => _pick(const Color(0xFFAAB8CF), const Color(0xFF45546B), const Color(0xFFFFE066));
  static Color get accent => _pick(const Color(0xFF5BB0FF), const Color(0xFF1559C7), const Color(0xFFFFE066));
  static Color get onAccent => _pick(const Color(0xFF06101F), Colors.white, Colors.black);
  static Color get success => _pick(const Color(0xFF4ADE9C), const Color(0xFF0B7A4E), const Color(0xFFFFE066));
  static Color get warning => _pick(const Color(0xFFFBBF24), const Color(0xFF8A5600), const Color(0xFFFFE066));
  static Color get danger => _pick(const Color(0xFFFF8080), const Color(0xFFB3261E), const Color(0xFFFF6B6B));
}

class VmTheme {
  static const fontFamily = 'IBMPlexSansArabic';

  static ThemeData build(VmMode mode) {
    VmColors.mode = mode;
    final light = mode == VmMode.light;
    final base = light ? ThemeData.light(useMaterial3: true) : ThemeData.dark(useMaterial3: true);
    final c = VmColors.text;
    final textTheme = base.textTheme
        .apply(fontFamily: fontFamily, bodyColor: c, displayColor: c)
        .copyWith(
          headlineSmall: TextStyle(fontFamily: fontFamily, fontSize: 26, fontWeight: FontWeight.w700, height: 1.3, color: c),
          titleLarge: TextStyle(fontFamily: fontFamily, fontSize: 22, fontWeight: FontWeight.w700, height: 1.3, color: c),
          titleMedium: TextStyle(fontFamily: fontFamily, fontSize: 18, fontWeight: FontWeight.w600, height: 1.4, color: c),
          bodyLarge: TextStyle(fontFamily: fontFamily, fontSize: 18, height: 1.6, color: c),
          bodyMedium: TextStyle(fontFamily: fontFamily, fontSize: 16, height: 1.55, color: c),
          labelLarge: TextStyle(fontFamily: fontFamily, fontSize: 17, fontWeight: FontWeight.w600, color: c),
        );
    final fieldBorder = OutlineInputBorder(
      borderRadius: BorderRadius.circular(16),
      borderSide: BorderSide(color: VmColors.border, width: 1.5),
    );
    return base.copyWith(
      scaffoldBackgroundColor: VmColors.bg,
      colorScheme: base.colorScheme.copyWith(
        primary: VmColors.accent,
        onPrimary: VmColors.onAccent,
        secondary: VmColors.success,
        surface: VmColors.surface,
        onSurface: VmColors.text,
        error: VmColors.danger,
      ),
      textTheme: textTheme,
      primaryTextTheme: textTheme,
      appBarTheme: AppBarTheme(
        backgroundColor: VmColors.bg,
        foregroundColor: VmColors.text,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: false,
        titleTextStyle: TextStyle(fontFamily: fontFamily, fontSize: 22, fontWeight: FontWeight.w700, color: VmColors.text),
      ),
      cardTheme: CardTheme(
        color: VmColors.surface,
        elevation: 0,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
          side: BorderSide(color: VmColors.border, width: mode == VmMode.highContrast ? 2 : 1),
        ),
      ),
      pageTransitionsTheme: const PageTransitionsTheme(builders: {
        TargetPlatform.android: FadeForwardsPageTransitionsBuilder2(),
        TargetPlatform.iOS: CupertinoPageTransitionsBuilder(),
      }),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: VmColors.surface,
        contentPadding: const EdgeInsets.symmetric(horizontal: 18, vertical: 18),
        border: fieldBorder,
        enabledBorder: fieldBorder,
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: BorderSide(color: VmColors.accent, width: 2.5),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: BorderSide(color: VmColors.danger, width: 1.5),
        ),
        focusedErrorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: BorderSide(color: VmColors.danger, width: 2.5),
        ),
        labelStyle: TextStyle(fontFamily: fontFamily, fontSize: 16, color: VmColors.textDim),
        hintStyle: TextStyle(fontFamily: fontFamily, fontSize: 16, color: VmColors.textDim),
        prefixIconColor: VmColors.textDim,
        suffixIconColor: VmColors.textDim,
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: VmColors.accent,
          foregroundColor: VmColors.onAccent,
          disabledBackgroundColor: VmColors.surfaceAlt,
          disabledForegroundColor: VmColors.textDim,
          minimumSize: const Size.fromHeight(58),
          textStyle: const TextStyle(fontFamily: fontFamily, fontSize: 18, fontWeight: FontWeight.w700),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: VmColors.text,
          minimumSize: const Size.fromHeight(58),
          side: BorderSide(color: VmColors.border, width: 1.5),
          textStyle: const TextStyle(fontFamily: fontFamily, fontSize: 17, fontWeight: FontWeight.w600),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: VmColors.accent,
          minimumSize: const Size(48, 48),
          textStyle: const TextStyle(fontFamily: fontFamily, fontSize: 16, fontWeight: FontWeight.w600),
        ),
      ),
      iconButtonTheme: IconButtonThemeData(
        style: IconButton.styleFrom(minimumSize: const Size(48, 48)),
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        backgroundColor: VmColors.surfaceAlt,
        contentTextStyle: TextStyle(fontFamily: fontFamily, fontSize: 16, color: VmColors.text),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      ),
      dividerColor: VmColors.border,
      switchTheme: SwitchThemeData(
        thumbColor: WidgetStateProperty.resolveWith((s) =>
            s.contains(WidgetState.selected) ? VmColors.onAccent : VmColors.textDim),
        trackColor: WidgetStateProperty.resolveWith((s) =>
            s.contains(WidgetState.selected) ? VmColors.accent : VmColors.surfaceAlt),
      ),
    );
  }
}

/// Short fade and rise between screens. Honours the system "remove animations".
class FadeForwardsPageTransitionsBuilder2 extends PageTransitionsBuilder {
  const FadeForwardsPageTransitionsBuilder2();

  @override
  Widget buildTransitions<T>(PageRoute<T> route, BuildContext context, Animation<double> animation,
      Animation<double> secondaryAnimation, Widget child) {
    if (MediaQuery.maybeDisableAnimationsOf(context) ?? false) return child;
    final curved = CurvedAnimation(parent: animation, curve: Curves.easeOutCubic);
    return FadeTransition(
      opacity: curved,
      child: SlideTransition(
        position: Tween<Offset>(begin: const Offset(0, 0.04), end: Offset.zero).animate(curved),
        child: child,
      ),
    );
  }
}
