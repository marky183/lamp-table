import 'dart:math' as math;

import 'package:flutter/material.dart';

/// Precaches ivory die sprites once the table is on screen.
class DiceSpriteWarmup extends StatefulWidget {
  const DiceSpriteWarmup({super.key, required this.child});

  final Widget child;

  @override
  State<DiceSpriteWarmup> createState() => _DiceSpriteWarmupState();
}

class _DiceSpriteWarmupState extends State<DiceSpriteWarmup> {
  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    DiceSprites.precache(context);
  }

  @override
  Widget build(BuildContext context) => widget.child;
}

/// Blender-rendered walnut cup. Rest plus pour tilts in assets/props/.
class CupSprites {
  CupSprites._();

  static const rest = 'assets/props/cup_rest.webp';
  static const pourCount = 7;

  static String pour(int i) =>
      'assets/props/cup_pour_${i.clamp(0, pourCount - 1).toString().padLeft(2, '0')}.webp';

  static String forBeat(double t, {required bool pouring}) {
    if (!pouring || t <= 0) return rest;
    final i = (t.clamp(0.0, 1.0) * (pourCount - 1)).round();
    return pour(i);
  }
}

/// Blender-rendered ivory dice. Sprites live in assets/dice/.
class DiceSprites {
  DiceSprites._();

  static const tumbleCount = 32;

  static String rest(int face) => 'assets/dice/rest_${face.clamp(1, 6)}.webp';

  static String kept(int face) => 'assets/dice/kept_${face.clamp(1, 6)}.webp';

  static String tumble(int i) =>
      'assets/dice/tumble_${(i % tumbleCount).toString().padLeft(2, '0')}.webp';

  /// Combined Euler used when the atlas was baked. Keep in sync with
  /// tools/blender/dice.py.
  static ({double rx, double ry, double rz}) tumblePose(int i) {
    final t = (i % tumbleCount) / tumbleCount;
    return (
      rx: t * math.pi * 2 * 1.00,
      ry: t * math.pi * 2 * 0.62,
      rz: t * math.pi * 2 * 0.38,
    );
  }

  static int nearestTumble(double rx, double ry, double rz) {
    var best = 0;
    var bestD = double.infinity;
    for (var i = 0; i < tumbleCount; i++) {
      final p = tumblePose(i);
      final d = _ang(rx, p.rx) + _ang(ry, p.ry) * 0.85 + _ang(rz, p.rz) * 0.7;
      if (d < bestD) {
        bestD = d;
        best = i;
      }
    }
    return best;
  }

  static double _ang(double a, double b) {
    var d = (a - b) % (math.pi * 2);
    if (d > math.pi) d -= math.pi * 2;
    if (d < -math.pi) d += math.pi * 2;
    return d.abs();
  }

  static Future<void> precache(BuildContext context) async {
    final paths = <String>[
      for (var f = 1; f <= 6; f++) rest(f),
      for (var f = 1; f <= 6; f++) kept(f),
      for (var i = 0; i < tumbleCount; i++) tumble(i),
    ];
    for (final path in paths) {
      await precacheImage(AssetImage(path), context);
    }
  }
}

/// Soft contact shadow on the felt. Separate from the die sprite so lift
/// can grow and soften it without redrawing the cube.
class DieContactShadow extends StatelessWidget {
  const DieContactShadow({super.key, required this.size, this.lift = 0});

  final double size;
  final double lift;

  @override
  Widget build(BuildContext context) {
    final t = (lift / 140).clamp(0.0, 1.0);
    final alpha = (0.22 * (1 - t * 0.72)).clamp(0.05, 0.22);
    final w = size * (0.70 + t * 0.34);
    final h = w * 0.38;
    return IgnorePointer(
      child: Container(
        width: w,
        height: h,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(h),
          boxShadow: [
            BoxShadow(
              color: const Color(0xFF1A120C).withValues(alpha: alpha),
              blurRadius: 12 + t * 16,
              spreadRadius: 1.2 + t * 2.4,
            ),
          ],
        ),
      ),
    );
  }
}

class DieSprite extends StatelessWidget {
  const DieSprite({
    super.key,
    required this.asset,
    required this.size,
    this.held = false,
    this.hint = false,
    this.bad = false,
    this.glow = 1,
    this.angle = 0,
  });

  final String asset;
  final double size;
  final bool held;
  final bool hint;
  final bool bad;
  final double glow;
  final double angle;

  @override
  Widget build(BuildContext context) {
    Widget die = Image.asset(
      asset,
      width: size,
      height: size,
      fit: BoxFit.contain,
      filterQuality: FilterQuality.medium,
      gaplessPlayback: true,
      errorBuilder: (context, error, stack) =>
          SizedBox(width: size, height: size),
    );
    if (angle != 0) {
      die = Transform.rotate(angle: angle, child: die);
    }
    if (held || hint || bad) {
      die = DecoratedBox(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(size * 0.18),
          boxShadow: [
            if (hint && glow > 0.02)
              BoxShadow(
                color: Color.fromRGBO(
                  255,
                  192,
                  86,
                  (0.85 * glow).clamp(0.0, 1.0),
                ),
                blurRadius: 12 * glow,
                spreadRadius: 2.2 * glow,
              ),
            if (held)
              const BoxShadow(
                color: Color(0x55C9A24A),
                blurRadius: 4,
                spreadRadius: 0.2,
              ),
            if (bad)
              const BoxShadow(
                color: Color(0xBB8A3A28),
                blurRadius: 10,
                spreadRadius: 1.4,
              ),
          ],
        ),
        child: die,
      );
    }
    return die;
  }
}
