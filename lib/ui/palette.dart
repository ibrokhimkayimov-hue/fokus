import 'package:flutter/material.dart';

/// Brand colours, sampled from logo.png.
const indigo = Color(0xFF6058FE);
const mint = Color(0xFF4AF3B7);
const navy = Color(0xFF031244);
const amber = Color(0xFFFFB020);

/// Indigo marks actions and choices, mint marks what is on or done.
@immutable
class Palette extends ThemeExtension<Palette> {
  const Palette({
    required this.dark,
    required this.top,
    required this.bottom,
    required this.card,
    required this.line,
    required this.text,
    required this.muted,
    required this.accent,
    required this.good,
    required this.danger,
  });

  static const night = Palette(
    dark: true,
    top: Color(0xFF17153F),
    bottom: Color(0xFF0A0D24),
    card: Color(0xFF181B3C),
    line: Color(0xFF2B2F5A),
    text: Colors.white,
    muted: Color(0xFFAEB4D8),
    accent: Color(0xFFA39DFF),
    good: mint,
    danger: Color(0xFFFF7A8A),
  );

  static const day = Palette(
    dark: false,
    top: Color(0xFFE7E6FF),
    bottom: Color(0xFFF6F7FD),
    card: Colors.white,
    line: Color(0xFFDFE1F1),
    text: navy,
    muted: Color(0xFF565D85),
    accent: Color(0xFF4A41E0),
    good: Color(0xFF087A54),
    danger: Color(0xFFC22740),
  );

  final bool dark;

  /// The page background, top to bottom.
  final Color top;
  final Color bottom;
  final Color card;
  final Color line;
  final Color text;
  final Color muted;

  /// Indigo that is readable as text on [card].
  final Color accent;

  /// Mint that is readable as text on [card].
  final Color good;
  final Color danger;

  @override
  Palette copyWith() => this;

  @override
  Palette lerp(Palette? other, double t) => t < 0.5 ? this : other ?? this;
}

extension PaletteOf on BuildContext {
  Palette get pal => Theme.of(this).extension<Palette>()!;
}

ThemeData themeOf(Palette p) {
  final scheme = ColorScheme.fromSeed(
    seedColor: indigo,
    brightness: p.dark ? Brightness.dark : Brightness.light,
    primary: indigo,
    onPrimary: Colors.white,
    surface: p.card,
    onSurface: p.text,
    error: p.danger,
  );
  final base = ThemeData(colorScheme: scheme, fontFamily: 'Inter', scaffoldBackgroundColor: p.bottom, extensions: [p]);
  return base.copyWith(
    textTheme: base.textTheme.apply(bodyColor: p.text, displayColor: p.text),
    splashFactory: InkSparkle.splashFactory,
    textButtonTheme: TextButtonThemeData(style: TextButton.styleFrom(foregroundColor: p.accent)),
    switchTheme: SwitchThemeData(
      trackColor: WidgetStateProperty.resolveWith(
        (s) => s.contains(WidgetState.selected) ? const Color(0xFF12B881) : p.line,
      ),
      thumbColor: const WidgetStatePropertyAll(Colors.white),
      trackOutlineColor: const WidgetStatePropertyAll(Colors.transparent),
    ),
    bottomSheetTheme: BottomSheetThemeData(
      backgroundColor: p.card,
      showDragHandle: true,
      dragHandleColor: p.muted,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(28))),
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: p.card,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
    ),
    snackBarTheme: SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      backgroundColor: p.dark ? const Color(0xFF2B2F5A) : navy,
      contentTextStyle: const TextStyle(fontFamily: 'Inter', color: Colors.white, fontSize: 15),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: p.card,
      hintStyle: TextStyle(color: p.muted),
      labelStyle: TextStyle(color: p.muted),
      contentPadding: const EdgeInsets.symmetric(horizontal: 18, vertical: 16),
      enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(16), borderSide: BorderSide(color: p.line)),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(16),
        borderSide: BorderSide(color: p.accent, width: 2),
      ),
    ),
  );
}
