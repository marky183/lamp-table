import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

/// Photoreal materials. Falls back to flat color if a decode fails (tests).
class Looks {
  Looks._();

  static ui.Image? felt;
  static ui.Image? walnut;
  static ui.Image? linen;
  static ui.Image? brass;

  static Future<void> preload() async {
    felt = await _decode('assets/textures/felt.jpg');
    walnut = await _decode('assets/textures/walnut.jpg');
    linen = await _decode('assets/textures/linen.jpg');
    brass = await _decode('assets/textures/brass_glass.jpg');
  }

  static Future<ui.Image?> _decode(String asset) async {
    try {
      final data = await rootBundle.load(asset);
      final codec = await ui.instantiateImageCodec(data.buffer.asUint8List());
      final frame = await codec.getNextFrame();
      return frame.image;
    } catch (_) {
      return null;
    }
  }

  static Paint imageFill(
    ui.Image? image,
    Rect rect, {
    BoxFit fit = BoxFit.cover,
    Color? fallback,
  }) {
    if (image == null) {
      return Paint()..color = fallback ?? const Color(0xFF163D2E);
    }
    final ix = image.width.toDouble();
    final iy = image.height.toDouble();
    final scale = fit == BoxFit.cover
        ? (rect.width / ix > rect.height / iy
              ? rect.width / ix
              : rect.height / iy)
        : (rect.width / ix < rect.height / iy
              ? rect.width / ix
              : rect.height / iy);
    final dx = rect.left + (rect.width - ix * scale) / 2;
    final dy = rect.top + (rect.height - iy * scale) / 2;
    final matrix = Matrix4.identity()
      ..translateByDouble(dx, dy, 0, 1)
      ..scaleByDouble(scale, scale, 1, 1);
    return Paint()
      ..isAntiAlias = true
      ..filterQuality = FilterQuality.high
      ..shader = ImageShader(
        image,
        TileMode.clamp,
        TileMode.clamp,
        matrix.storage,
      );
  }

  static Paint imageTile(
    ui.Image? image, {
    double scale = 0.45,
    Color? fallback,
  }) {
    if (image == null) {
      return Paint()..color = fallback ?? const Color(0xFF3A2414);
    }
    final matrix = Matrix4.identity()..scaleByDouble(scale, scale, 1, 1);
    return Paint()
      ..isAntiAlias = true
      ..filterQuality = FilterQuality.high
      ..shader = ImageShader(
        image,
        TileMode.repeated,
        TileMode.repeated,
        matrix.storage,
      );
  }

  /// dart:ui gradients require 2+ colors and matching stops. A 3-stop
  /// gradient without stops crashes Ivory dice on web.
  static ui.Gradient linear(Offset a, Offset b, List<Color> colors) {
    final c = colors.length >= 2 ? colors : [colors.first, colors.first];
    final stops = [for (var i = 0; i < c.length; i++) i / (c.length - 1)];
    return ui.Gradient.linear(a, b, c, stops);
  }

  static ui.Gradient radial(Offset center, double radius, List<Color> colors) {
    final c = colors.length >= 2 ? colors : [colors.first, colors.first];
    final stops = [for (var i = 0; i < c.length; i++) i / (c.length - 1)];
    return ui.Gradient.radial(center, radius, c, stops);
  }
}

class NightPalette {
  static const felt = Color(0xFF0F3D2E);
  static const feltDeep = Color(0xFF071C16);
  static const walnut = Color(0xFF2C1810);
  static const walnutEdge = Color(0xFF4A2E1C);
  static const ivory = Color(0xFFF3E6D0);
  static const paper = Color(0xFFF7EFD9);
  static const gold = Color(0xFFD7B56A);
  static const brass = Color(0xFFC9A24A);
  static const ink = Color(0xFF1A1208);
  static const glow = Color(0xFFFFC56A);

  static TextStyle serif({
    double size = 22,
    FontWeight weight = FontWeight.w600,
    Color color = ink,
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

  /// Light gold on *dark* walnut or felt only. Never on tan, linen, or brass.
  static TextStyle goldEngraved({
    double size = 13,
    double letterSpacing = 2.4,
  }) {
    return TextStyle(
      fontFamily: 'Playfair',
      fontSize: size,
      fontWeight: FontWeight.w600,
      letterSpacing: letterSpacing,
      color: const Color(0xFFE8D5A3),
      shadows: const [
        Shadow(color: Color(0xAA2A1608), offset: Offset(0, 1), blurRadius: 0),
        Shadow(
          color: Color(0x55FFFFFF),
          offset: Offset(0, -0.6),
          blurRadius: 0.4,
        ),
      ],
    );
  }

  /// Ivory type on dark walnut / felt slips. Readable on the rail and chips.
  static TextStyle ivoryOnWalnut({
    double size = 13,
    double letterSpacing = 2.4,
    FontWeight weight = FontWeight.w600,
  }) {
    return TextStyle(
      fontFamily: 'Playfair',
      fontSize: size,
      fontWeight: weight,
      letterSpacing: letterSpacing,
      color: ivory,
      shadows: const [
        Shadow(color: Color(0xCC1A0C06), offset: Offset(0, 1), blurRadius: 0),
      ],
    );
  }

  /// Dark ink on cream / linen. Use on race lines and any tan strip.
  static TextStyle inkOnCream({
    double size = 13,
    double letterSpacing = 1.2,
    FontWeight weight = FontWeight.w600,
    FontStyle style = FontStyle.normal,
  }) {
    return serif(
      size: size,
      letterSpacing: letterSpacing,
      weight: weight,
      style: style,
      color: ink,
    );
  }
}
