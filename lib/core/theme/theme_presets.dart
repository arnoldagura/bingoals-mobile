import 'package:flutter/material.dart';

/// Available theme presets matching the web app
enum ThemePreset {
  light('Light', 'Clean and minimal'),
  dark('Dark', 'Easy on the eyes'),
  olive('Olive', 'Natural and calm'),
  midnight('Midnight', 'Deep and focused'),
  rose('Rose', 'Warm and elegant'),
  ocean('Ocean', 'Cool and refreshing');

  final String displayName;
  final String description;

  const ThemePreset(this.displayName, this.description);
}

/// Theme colours that Material's colour scheme has no place for.
class BoardColors extends ThemeExtension<BoardColors> {
  final Color ink;
  final Color border;
  final Color muted;

  const BoardColors({
    required this.ink,
    required this.border,
    required this.muted,
  });

  static BoardColors of(BuildContext context) =>
      Theme.of(context).extension<BoardColors>()!;

  @override
  BoardColors copyWith({Color? ink, Color? border, Color? muted}) =>
      BoardColors(
        ink: ink ?? this.ink,
        border: border ?? this.border,
        muted: muted ?? this.muted,
      );

  @override
  BoardColors lerp(BoardColors? other, double t) => other == null
      ? this
      : BoardColors(
          ink: Color.lerp(ink, other.ink, t)!,
          border: Color.lerp(border, other.border, t)!,
          muted: Color.lerp(muted, other.muted, t)!,
        );
}

/// Theme preset colors
class ThemePresetColors {
  final Color primary;
  final Color accent;
  final Color background;
  final Color foreground;
  final Color card;
  final Color border;
  final Color muted;

  /// The bingo-dauber colour used to mark completed goals.
  final Color ink;
  final Brightness brightness;

  const ThemePresetColors({
    required this.primary,
    required this.accent,
    required this.background,
    required this.foreground,
    required this.card,
    required this.border,
    required this.muted,
    required this.ink,
    required this.brightness,
  });

  /// Get colors for a preset
  static ThemePresetColors forPreset(ThemePreset preset) {
    switch (preset) {
      case ThemePreset.light:
        return const ThemePresetColors(
          primary: Color(0xFF1C1917),   // warm near-black
          accent: Color(0xFF786B5E),    // warm brown
          background: Color(0xFFFAF8F3), // warm parchment
          foreground: Color(0xFF1C1917),
          card: Color(0xFFF0EBE1),      // warm cream card
          border: Color(0xFFD3C7B8),    // warm border
          muted: Color(0xFF75665A),     // warm gray-brown, readable on parchment
          ink: Color(0xFFC2255C),
          brightness: Brightness.light,
        );

      case ThemePreset.dark:
        return const ThemePresetColors(
          primary: Color(0xFFFAFAFA),
          accent: Color(0xFFA3A3A3),
          background: Color(0xFF0A0A0A),
          foreground: Color(0xFFFAFAFA),
          card: Color(0xFF171717),
          border: Color(0xFF3D3D3D),
          muted: Color(0xFFA3A3A3),
          ink: Color(0xFFF06595),
          brightness: Brightness.dark,
        );

      case ThemePreset.olive:
        return const ThemePresetColors(
          primary: Color(0xFFFAF8F5),
          accent: Color(0xFFD0CCC8),
          background: Color(0xFF3D4A3A),
          foreground: Color(0xFFFAF8F5),
          card: Color(0xFF2F3A2D),
          border: Color(0xFF5F715B),
          muted: Color(0xFF9A9590),
          ink: Color(0xFFF2B84B),
          brightness: Brightness.dark,
        );

      case ThemePreset.midnight:
        return const ThemePresetColors(
          primary: Color(0xFF818CF8),
          accent: Color(0xFFA78BFA),
          background: Color(0xFF0F172A),
          foreground: Color(0xFFF1F5F9),
          card: Color(0xFF1E293B),
          border: Color(0xFF475972),
          muted: Color(0xFF94A3B8),
          ink: Color(0xFFF472B6),
          brightness: Brightness.dark,
        );

      case ThemePreset.rose:
        return const ThemePresetColors(
          primary: Color(0xFFC4918E),
          accent: Color(0xFFD4A5A2),
          background: Color(0xFFFAF8F5),
          foreground: Color(0xFF1A1814),
          card: Color(0xFFFFFFFF),
          border: Color(0xFFD9D2CB),
          muted: Color(0xFF6B6560),
          ink: Color(0xFF8E4585),
          brightness: Brightness.light,
        );

      case ThemePreset.ocean:
        return const ThemePresetColors(
          primary: Color(0xFF0EA5E9),
          accent: Color(0xFF38BDF8),
          background: Color(0xFF0C4A6E),
          foreground: Color(0xFFF0F9FF),
          card: Color(0xFF075985),
          border: Color(0xFF1C80BA),
          muted: Color(0xFF7DD3FC),
          ink: Color(0xFFFFC857),
          brightness: Brightness.dark,
        );
    }
  }
}
