import 'package:flutter/material.dart';

class LampPalette {
  static const cream = Color(0xFFF3E6D0);
  static const plaster = Color(0xFFE8D5B5);
  static const floor = Color(0xFFC4A574);
  static const walnut = Color(0xFF4A2E18);
  static const walnutDeep = Color(0xFF2A1810);
  static const walnutLight = Color(0xFF7A522C);
  static const walnutGrain = Color(0xFF8B6914);
  static const felt = Color(0xFF1A4A3A);
  static const feltDeep = Color(0xFF0C2E24);
  static const feltNap = Color(0xFF24604C);
  static const lampGlow = Color(0xFFFFD27A);
  static const lampAmber = Color(0xFFF5C16C);
  static const ivory = Color(0xFFF7F0E4);
  static const paper = Color(0xFFFBF6EC);
  static const ink = Color(0xFF1A1208);
  static const inkSoft = Color(0xFF4A3A28);
  static const gold = Color(0xFFC9A24A);
  static const goldHeld = Color(0xFFE0B85A);
  static const bone = Color(0xFFEDE4D4);
  static const railTan = Color(0xFFD8C4A4);
  static const noteBlue = Color(0xFF3A6A88);

  static ThemeData theme() {
    const text = TextTheme(
      displayLarge: TextStyle(
        fontFamily: 'Playfair',
        fontWeight: FontWeight.w700,
        color: ink,
        height: 1.05,
      ),
      headlineMedium: TextStyle(
        fontFamily: 'Playfair',
        fontWeight: FontWeight.w600,
        color: ink,
      ),
      titleLarge: TextStyle(
        fontFamily: 'Playfair',
        fontWeight: FontWeight.w600,
        color: ink,
      ),
      bodyLarge: TextStyle(fontFamily: 'Outfit', color: inkSoft, height: 1.35),
      bodyMedium: TextStyle(fontFamily: 'Outfit', color: inkSoft, height: 1.4),
      labelLarge: TextStyle(
        fontFamily: 'Outfit',
        fontWeight: FontWeight.w600,
        letterSpacing: 0.6,
        color: ink,
      ),
    );

    return ThemeData(
      useMaterial3: true,
      brightness: Brightness.light,
      scaffoldBackgroundColor: cream,
      colorScheme: ColorScheme.fromSeed(
        seedColor: walnut,
        brightness: Brightness.light,
        primary: walnut,
        secondary: gold,
        tertiary: walnutLight,
        surface: cream,
      ),
      textTheme: text,
      splashFactory: InkRipple.splashFactory,
    );
  }
}

class LampType {
  static TextStyle serif({
    double size = 22,
    FontWeight weight = FontWeight.w600,
    Color color = LampPalette.ink,
    FontStyle style = FontStyle.normal,
    double? letterSpacing,
    double? height,
  }) {
    return TextStyle(
      fontFamily: 'Playfair',
      fontSize: size,
      fontWeight: weight,
      fontStyle: style,
      color: color,
      letterSpacing: letterSpacing,
      height: height,
    );
  }

  static TextStyle sans({
    double size = 14,
    FontWeight weight = FontWeight.w500,
    Color color = LampPalette.inkSoft,
    double? letterSpacing,
    double? height,
  }) {
    return TextStyle(
      fontFamily: 'Outfit',
      fontSize: size,
      fontWeight: weight,
      color: color,
      letterSpacing: letterSpacing,
      height: height,
    );
  }
}
