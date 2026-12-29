import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../games/catalog.dart';
import '../../theme/looks.dart';

/// Forest-green felt inside a thick walnut rail. Plaques sit in the wood.
class TableStage extends StatelessWidget {
  const TableStage({
    super.key,
    required this.child,
    this.plaques = const [],
    this.foot,
    this.crownLeft,
    this.crownRight,
    this.round = true,
    this.topHeavy = false,
    this.emboss = false,
    this.cupHolders = true,
    this.compact = false,
  });

  final Widget child;
  final List<Widget> plaques;

  /// Primary BANK / ROLL row — sits in the walnut rail, not on the felt.
  final Widget? foot;

  /// LEAVE / HELP / HOUSE — carved into the walnut crown, not the felt bite.
  final Widget? crownLeft;
  final Widget? crownRight;
  final bool round;
  final bool topHeavy;
  final bool emboss;
  final bool cupHolders;

  /// Portrait-phone insets: more rail for thumbs, more crown for Leave/Score.
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final crown = crownLeft != null || crownRight != null;
    final side = compact ? 26.0 : 32.0;
    final top = crown
        ? (compact ? (topHeavy ? 64.0 : 48.0) : (topHeavy ? 58.0 : 46.0))
        : (compact ? (topHeavy ? 46.0 : 28.0) : (topHeavy ? 40.0 : 30.0));
    final bottom = foot != null
        ? (compact ? 118.0 : 102.0)
        : (plaques.isEmpty ? 30.0 : 80.0);
    return Stack(
      children: [
        Positioned.fill(
          child: Image.asset(
            MediaQuery.sizeOf(context).width > MediaQuery.sizeOf(context).height
                ? 'assets/scenes/table_landscape.webp'
                : 'assets/scenes/table_portrait.webp',
            fit: BoxFit.cover,
            filterQuality: FilterQuality.medium,
            errorBuilder: (context, error, stack) => CustomPaint(
              painter: _StagePainter(
                round: round,
                topHeavy: topHeavy,
                emboss: emboss,
                cupHolders: cupHolders && plaques.isNotEmpty && foot == null,
                deepCrown: crown,
              ),
            ),
          ),
        ),
        if (crown)
          Positioned(
            left: compact ? 4 : 10,
            right: compact ? 4 : 10,
            top: compact ? 8 : 10,
            child: Row(
              children: [
                if (crownLeft != null)
                  Flexible(
                    child: Align(
                      alignment: Alignment.centerLeft,
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        alignment: Alignment.centerLeft,
                        child: crownLeft,
                      ),
                    ),
                  ),
                if (crownRight != null)
                  Flexible(
                    child: Align(
                      alignment: Alignment.centerRight,
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        alignment: Alignment.centerRight,
                        child: crownRight,
                      ),
                    ),
                  ),
              ],
            ),
          ),
        Padding(
          padding: EdgeInsets.fromLTRB(side, top, side, bottom),
          child: child,
        ),
        if (foot != null)
          Positioned(
            left: compact ? 14 : 24,
            right: compact ? 14 : 24,
            bottom: compact ? 12 : 14,
            child: foot!,
          )
        else if (plaques.isNotEmpty)
          Positioned(
            left: 36,
            right: 36,
            bottom: 18,
            child: Row(
              children: [
                for (var i = 0; i < plaques.length; i++) ...[
                  if (i > 0) const SizedBox(width: 10),
                  Expanded(child: plaques[i]),
                ],
              ],
            ),
          ),
      ],
    );
  }
}

class _StagePainter extends CustomPainter {
  _StagePainter({
    required this.round,
    required this.topHeavy,
    required this.emboss,
    required this.cupHolders,
    this.deepCrown = false,
  });

  final bool round;
  final bool topHeavy;
  final bool emboss;
  final bool cupHolders;
  final bool deepCrown;

  @override
  void paint(Canvas canvas, Size size) {
    final rail = Path();
    if (round) {
      rail.addRRect(
        RRect.fromRectAndCorners(
          Offset.zero & size,
          topLeft: Radius.circular(size.width * (topHeavy ? 0.46 : 0.30)),
          topRight: Radius.circular(size.width * (topHeavy ? 0.46 : 0.30)),
          bottomLeft: const Radius.circular(34),
          bottomRight: const Radius.circular(34),
        ),
      );
    } else {
      rail.addRRect(
        RRect.fromRectAndRadius(Offset.zero & size, const Radius.circular(26)),
      );
    }

    canvas.drawShadow(rail, Colors.black.withValues(alpha: 0.82), 36, true);
    canvas.drawPath(
      rail,
      Looks.imageTile(Looks.walnut, scale: 0.62, fallback: NightPalette.walnut),
    );

    // Satin bevel on the outer rail
    canvas.drawPath(
      rail,
      Paint()
        ..shader = Looks.linear(Offset.zero, Offset(0, size.height), [
          const Color(0x55E8C989),
          const Color(0x00000000),
          const Color(0x66000000),
        ]),
    );
    canvas.drawPath(
      rail,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3
        ..color = const Color(0x88F0D7A0),
    );

    final inset = 30.0;
    final feltTop = deepCrown ? (topHeavy ? 56.0 : 38.0) : inset * 0.72;
    final feltRect = Rect.fromLTWH(
      inset,
      feltTop,
      size.width - inset * 2,
      size.height - feltTop - inset * 0.70,
    );
    final felt = Path()
      ..addRRect(
        RRect.fromRectAndCorners(
          feltRect,
          topLeft: Radius.circular(round ? feltRect.width * 0.42 : 18),
          topRight: Radius.circular(round ? feltRect.width * 0.42 : 18),
          bottomLeft: const Radius.circular(18),
          bottomRight: const Radius.circular(18),
        ),
      );

    canvas.drawPath(
      felt,
      Looks.imageFill(Looks.felt, feltRect, fallback: NightPalette.felt),
    );
    // Flatten the photo turf into a quiet forest cloth.
    canvas.drawPath(felt, Paint()..color = const Color(0xB0122418));
    canvas.drawPath(
      felt,
      Paint()
        ..color = const Color(0x66101814)
        ..blendMode = BlendMode.multiply,
    );

    // Inner rail shadow onto the felt
    canvas.save();
    canvas.clipPath(felt);
    canvas.drawPath(
      felt,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 18
        ..color = const Color(0x66000000)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 8),
    );

    // Warm lamp falloff
    canvas.drawRect(
      feltRect,
      Paint()
        ..shader = Looks.radial(
          Offset(feltRect.left + feltRect.width * 0.22, feltRect.top + 24),
          feltRect.longestSide * 0.95,
          [
            const Color(0x18C8A060),
            const Color(0x00000000),
            const Color(0xAA050C09),
          ],
        ),
    );

    _nap(canvas, felt, feltRect);

    if (emboss) {
      _feltMark(canvas, feltRect);
    }
    canvas.restore();

    canvas.drawPath(
      felt,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.4
        ..color = const Color(0x33E8C989),
    );

    if (cupHolders) {
      _cup(canvas, Offset(26, size.height - 52));
      _cup(canvas, Offset(size.width - 26, size.height - 52));
    }
  }

  void _nap(Canvas canvas, Path felt, Rect rect) {
    final rng = math.Random(11);
    final paint = Paint()
      ..strokeWidth = 0.28
      ..strokeCap = StrokeCap.round;
    for (var i = 0; i < 28; i++) {
      final x = rect.left + rng.nextDouble() * rect.width;
      final y = rect.top + rng.nextDouble() * rect.height;
      final p = Offset(x, y);
      if (!felt.contains(p)) continue;
      paint.color = Color.fromARGB(
        5 + rng.nextInt(6),
        18 + rng.nextInt(10),
        42 + rng.nextInt(12),
        30 + rng.nextInt(10),
      );
      canvas.drawLine(
        p,
        Offset(
          x + rng.nextDouble() * 1.4 - 0.4,
          y + rng.nextDouble() * 0.7 - 0.15,
        ),
        paint,
      );
    }
  }

  void _feltMark(Canvas canvas, Rect felt) {
    final c = felt.center;
    final r = math.min(felt.width, felt.height) * 0.28;
    final oct = Path();
    for (var i = 0; i < 8; i++) {
      final a = -math.pi / 8 + i * math.pi / 4;
      final p = Offset(c.dx + math.cos(a) * r, c.dy + math.sin(a) * r);
      if (i == 0) {
        oct.moveTo(p.dx, p.dy);
      } else {
        oct.lineTo(p.dx, p.dy);
      }
    }
    oct.close();
    canvas.drawPath(
      oct,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.3
        ..color = const Color(0x2AE8C989),
    );
    canvas.drawCircle(
      c,
      r * 0.22,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1
        ..color = const Color(0x24E8C989),
    );
  }

  void _cup(Canvas canvas, Offset c) {
    canvas.drawCircle(c, 13, Paint()..color = const Color(0xFF1A120C));
    canvas.drawCircle(
      c,
      13,
      Paint()
        ..shader = Looks.radial(c.translate(-3, -3), 16, [
          const Color(0xFFE8E2D6),
          const Color(0xFF8A8680),
          const Color(0xFF2A2A28),
        ]),
    );
    canvas.drawCircle(c, 8.5, Paint()..color = const Color(0xFF14110E));
    canvas.drawCircle(
      c,
      8.5,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1
        ..color = const Color(0x66C9A24A),
    );
  }

  @override
  bool shouldRepaint(covariant _StagePainter oldDelegate) =>
      oldDelegate.round != round ||
      oldDelegate.topHeavy != topHeavy ||
      oldDelegate.emboss != emboss ||
      oldDelegate.cupHolders != cupHolders ||
      oldDelegate.deepCrown != deepCrown;
}

class RoomAtmosphere extends StatelessWidget {
  const RoomAtmosphere({
    super.key,
    required this.landscape,
    required this.dim,
    required this.child,
    this.sceneAsset,
  });

  final bool landscape;
  final bool dim;
  final Widget child;
  final String? sceneAsset;

  @override
  Widget build(BuildContext context) {
    return Stack(
      fit: StackFit.expand,
      children: [
        Image.asset(
          sceneAsset ??
              (landscape
                  ? 'assets/scenes/room_landscape.jpg'
                  : 'assets/scenes/room_portrait.jpg'),
          fit: BoxFit.cover,
          alignment: landscape
              ? const Alignment(0, -0.28)
              : const Alignment(0, -0.55),
          color: dim ? const Color(0xFF3A2A18) : null,
          colorBlendMode: dim ? BlendMode.multiply : BlendMode.dst,
        ),
        DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [
                Colors.black.withValues(alpha: dim ? 0.38 : 0.10),
                Colors.transparent,
                const Color(0xDD120A06),
              ],
              stops: const [0, 0.32, 1],
            ),
          ),
        ),
        IgnorePointer(
          child: DecoratedBox(
            decoration: BoxDecoration(
              gradient: RadialGradient(
                center: landscape
                    ? const Alignment(-0.74, -0.18)
                    : const Alignment(-0.72, -0.38),
                radius: dim ? 0.5 : 0.95,
                colors: [
                  NightPalette.glow.withValues(alpha: dim ? 0.18 : 0.40),
                  NightPalette.glow.withValues(alpha: 0),
                ],
              ),
            ),
          ),
        ),
        child,
      ],
    );
  }
}

/// Walnut rest the tray and box sit on — a shelf, not a settings row.
class ShelfPlank extends StatelessWidget {
  const ShelfPlank({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return CustomPaint(painter: const _ShelfPlankPainter(), child: child);
  }
}

class _ShelfPlankPainter extends CustomPainter {
  const _ShelfPlankPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final plank = RRect.fromRectAndRadius(
      Rect.fromLTWH(0, size.height * 0.42, size.width, size.height * 0.46),
      const Radius.circular(8),
    );
    canvas.drawShadow(
      Path()..addRRect(plank),
      Colors.black.withValues(alpha: 0.55),
      16,
      true,
    );
    canvas.drawRRect(
      plank,
      Looks.imageTile(
        Looks.walnut,
        scale: 0.7,
        fallback: const Color(0xFF3A2416),
      ),
    );
    canvas.drawRRect(
      plank,
      Paint()
        ..shader = Looks.linear(
          plank.outerRect.topCenter,
          plank.outerRect.bottomCenter,
          const [Color(0x33E8C989), Color(0x14000000), Color(0x66000000)],
        ),
    );
    canvas.drawRRect(
      plank,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.2
        ..color = const Color(0xAAC4A46A),
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

/// Press-lift so a tray or box reads as an object, not a menu chip.
class ShelfLift extends StatefulWidget {
  const ShelfLift({
    super.key,
    required this.child,
    required this.onTap,
    this.hitPadding = const EdgeInsets.all(12),
  });

  final Widget child;
  final VoidCallback onTap;
  final EdgeInsets hitPadding;

  @override
  State<ShelfLift> createState() => _ShelfLiftState();
}

class _ShelfLiftState extends State<ShelfLift> {
  var _down = false;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTapDown: (_) => setState(() => _down = true),
      onTapUp: (_) => setState(() => _down = false),
      onTapCancel: () => setState(() => _down = false),
      onTap: widget.onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 140),
        curve: Curves.easeOutCubic,
        padding: widget.hitPadding,
        transform: Matrix4.translationValues(0, _down ? 3 : -2, 0),
        transformAlignment: Alignment.center,
        child: AnimatedScale(
          scale: _down ? 0.97 : 1,
          duration: const Duration(milliseconds: 140),
          curve: Curves.easeOutCubic,
          child: widget.child,
        ),
      ),
    );
  }
}

class WalnutTrayRing extends StatelessWidget {
  const WalnutTrayRing({
    super.key,
    required this.child,
    this.diameter,
    this.onTap,
  });

  final Widget child;
  final double? diameter;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final tray = CustomPaint(
      painter: const _TrayPainter(),
      child: SizedBox(
        width: diameter,
        height: diameter,
        child: Padding(padding: const EdgeInsets.all(20), child: child),
      ),
    );
    if (onTap == null) return tray;
    return ShelfLift(onTap: onTap!, child: tray);
  }
}

class _TrayPainter extends CustomPainter {
  const _TrayPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final outer = Rect.fromCircle(
      center: size.center(Offset.zero),
      radius: size.shortestSide / 2,
    );
    final inner = outer.deflate(17);
    final ring = Path()
      ..addOval(outer)
      ..addOval(inner)
      ..fillType = PathFillType.evenOdd;

    canvas.drawShadow(
      Path()..addOval(outer),
      Colors.black.withValues(alpha: 0.72),
      26,
      true,
    );
    canvas.drawPath(
      ring,
      Looks.imageTile(Looks.walnut, scale: 0.7, fallback: NightPalette.walnut),
    );
    canvas.drawOval(
      outer,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2
        ..color = const Color(0xAAE8C989),
    );
    canvas.drawOval(
      outer.deflate(6),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1
        ..color = const Color(0x55F0D7A0),
    );
    canvas.drawOval(
      inner,
      Looks.imageFill(Looks.felt, inner, fallback: const Color(0xFF2A5340)),
    );
    canvas.drawOval(
      inner,
      Paint()
        ..shader = Looks.radial(
          inner.center.translate(-10, -12),
          inner.width / 2,
          [const Color(0x22FFE2A8), const Color(0x33101814)],
        ),
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

class FeltBackdrop extends StatelessWidget {
  const FeltBackdrop({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final landscape =
        MediaQuery.sizeOf(context).width > MediaQuery.sizeOf(context).height;
    return Stack(
      fit: StackFit.expand,
      children: [
        Image.asset(
          landscape
              ? 'assets/scenes/table_landscape.webp'
              : 'assets/scenes/table_portrait.webp',
          fit: BoxFit.cover,
          filterQuality: FilterQuality.medium,
          errorBuilder: (context, error, stack) =>
              CustomPaint(painter: _FeltFillPainter()),
        ),
        child,
      ],
    );
  }
}

class _FeltFillPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    canvas.drawRect(
      rect,
      Looks.imageFill(Looks.felt, rect, fallback: NightPalette.felt),
    );
    canvas.drawRect(rect, Paint()..color = const Color(0xB0122418));
    canvas.drawRect(
      rect,
      Paint()
        ..color = const Color(0x66101814)
        ..blendMode = BlendMode.multiply,
    );
    canvas.drawRect(
      rect,
      Paint()
        ..shader = Looks.radial(
          Offset(size.width * 0.78, size.height * 0.08),
          size.longestSide * 0.85,
          [
            NightPalette.glow.withValues(alpha: 0.14),
            const Color(0x00000000),
            const Color(0x88000000),
          ],
        ),
    );
    final rng = math.Random(4);
    final paint = Paint()..strokeWidth = 0.25;
    for (var i = 0; i < 16; i++) {
      final x = rng.nextDouble() * size.width;
      final y = rng.nextDouble() * size.height;
      paint.color = Color.fromARGB(6 + rng.nextInt(5), 18, 40, 28);
      canvas.drawLine(Offset(x, y), Offset(x + 1.1, y + 0.4), paint);
    }

    // Walnut bowl, upper left — house-rules still
    canvas.drawOval(
      Rect.fromCenter(center: Offset(-10, 36), width: 120, height: 64),
      Looks.imageTile(Looks.walnut, scale: 0.8, fallback: NightPalette.walnut),
    );
    // Brass lamp base, upper right
    canvas.drawCircle(
      Offset(size.width - 18, 28),
      38,
      Paint()
        ..shader = Looks.radial(Offset(size.width - 28, 16), 40, [
          const Color(0xFFF0D7A0),
          const Color(0xFFC9A24A),
          const Color(0xFF6A4A18),
        ]),
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

/// Closed Run box on the shelf — lacquered lid, brass clasp, not a menu chip.
class RunBoardBox extends StatelessWidget {
  const RunBoardBox({
    super.key,
    required this.onTap,
    this.width = 132,
    this.height = 108,
  });

  final VoidCallback onTap;
  final double width;
  final double height;

  @override
  Widget build(BuildContext context) {
    return ShelfLift(
      onTap: onTap,
      child: CustomPaint(
        painter: const _RunBoxPainter(),
        child: SizedBox(
          width: width,
          height: height,
          child: Align(
            alignment: const Alignment(0, 0.42),
            child: Text(
              'RUN',
              style: NightPalette.ivoryOnWalnut(
                size: width > 120 ? 13 : 11,
                letterSpacing: 2.4,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _RunBoxPainter extends CustomPainter {
  const _RunBoxPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final body = RRect.fromRectAndRadius(
      Rect.fromLTWH(4, size.height * 0.18, size.width - 8, size.height * 0.74),
      const Radius.circular(7),
    );
    final lid = RRect.fromRectAndRadius(
      Rect.fromLTWH(2, 4, size.width - 4, size.height * 0.46),
      const Radius.circular(8),
    );
    canvas.drawShadow(
      Path()..addRRect(body),
      Colors.black.withValues(alpha: 0.7),
      22,
      true,
    );
    canvas.drawRRect(
      body,
      Looks.imageTile(Looks.walnut, scale: 0.7, fallback: NightPalette.walnut),
    );
    canvas.drawRRect(
      lid,
      Looks.imageTile(
        Looks.walnut,
        scale: 0.55,
        fallback: const Color(0xFF4A2E18),
      ),
    );
    canvas.drawRRect(
      lid,
      Paint()
        ..shader = Looks.linear(
          lid.outerRect.topCenter,
          lid.outerRect.bottomCenter,
          const [Color(0x44E8C989), Color(0x14000000), Color(0x55000000)],
        ),
    );
    final window = RRect.fromRectAndRadius(
      Rect.fromCenter(
        center: Offset(size.width / 2, size.height * 0.24),
        width: size.width * 0.62,
        height: size.height * 0.28,
      ),
      const Radius.circular(3),
    );
    canvas.drawRRect(window, Paint()..color = const Color(0xFFC4A06C));
    final cell = window.outerRect.width / 10;
    final grid = Paint()
      ..color = const Color(0x662A160C)
      ..strokeWidth = 0.5
      ..style = PaintingStyle.stroke;
    for (var i = 1; i < 10; i++) {
      canvas.drawLine(
        Offset(window.outerRect.left + cell * i, window.outerRect.top),
        Offset(window.outerRect.left + cell * i, window.outerRect.bottom),
        grid,
      );
    }
    for (var i = 1; i < 5; i++) {
      canvas.drawLine(
        Offset(
          window.outerRect.left,
          window.outerRect.top + (window.outerRect.height / 5) * i,
        ),
        Offset(
          window.outerRect.right,
          window.outerRect.top + (window.outerRect.height / 5) * i,
        ),
        grid,
      );
    }
    canvas.drawRRect(
      lid,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.6
        ..color = const Color(0xCCD4B36A),
    );
    final clasp = Rect.fromCenter(
      center: Offset(size.width / 2, size.height * 0.48),
      width: 18,
      height: 10,
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(clasp, const Radius.circular(2)),
      Paint()..color = const Color(0xFFC9A24A),
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

/// Physical scorecard — cream pad, brass clip, pencil. Not a menu chip.
class ScorecardPad extends StatelessWidget {
  const ScorecardPad({
    super.key,
    required this.onTap,
    this.width = 96,
    this.height = 118,
  });

  final VoidCallback onTap;
  final double width;
  final double height;

  @override
  Widget build(BuildContext context) {
    return ShelfLift(
      onTap: onTap,
      child: CustomPaint(
        painter: const _ScorecardPadPainter(),
        child: SizedBox(
          width: width,
          height: height,
          child: Align(
            alignment: const Alignment(0, 0.62),
            child: Text(
              'PAD',
              style: NightPalette.ivoryOnWalnut(
                size: width > 90 ? 12 : 11,
                letterSpacing: 2.2,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _ScorecardPadPainter extends CustomPainter {
  const _ScorecardPadPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final board = RRect.fromRectAndRadius(
      Rect.fromLTWH(2, 8, size.width - 4, size.height - 10),
      const Radius.circular(6),
    );
    canvas.drawShadow(
      Path()..addRRect(board),
      Colors.black.withValues(alpha: 0.68),
      20,
      true,
    );
    canvas.drawRRect(
      board,
      Looks.imageTile(Looks.walnut, scale: 0.65, fallback: NightPalette.walnut),
    );
    final paper = RRect.fromRectAndRadius(
      Rect.fromLTWH(10, 18, size.width - 20, size.height - 36),
      const Radius.circular(3),
    );
    canvas.drawRRect(paper, Paint()..color = const Color(0xFFF3E6C8));
    canvas.drawRRect(
      paper,
      Paint()
        ..shader = Looks.linear(
          paper.outerRect.topCenter,
          paper.outerRect.bottomCenter,
          const [Color(0x22FFFFFF), Color(0x14000000)],
        ),
    );
    final rule = Paint()
      ..color = const Color(0x552A1A10)
      ..strokeWidth = 0.7;
    final left = paper.outerRect.left + 6;
    final right = paper.outerRect.right - 6;
    for (var i = 1; i <= 6; i++) {
      final y = paper.outerRect.top + 10 + i * (paper.outerRect.height / 8);
      canvas.drawLine(Offset(left, y), Offset(right, y), rule);
    }
    final clip = RRect.fromRectAndRadius(
      Rect.fromCenter(
        center: Offset(size.width / 2, 14),
        width: size.width * 0.42,
        height: 12,
      ),
      const Radius.circular(2),
    );
    canvas.drawRRect(clip, Paint()..color = const Color(0xFFC9A24A));
    canvas.drawRRect(
      board,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.4
        ..color = const Color(0xAAD4B36A),
    );
    final pencil = Path()
      ..moveTo(size.width * 0.22, size.height * 0.78)
      ..lineTo(size.width * 0.78, size.height * 0.36)
      ..lineTo(size.width * 0.81, size.height * 0.40)
      ..lineTo(size.width * 0.25, size.height * 0.82)
      ..close();
    canvas.drawPath(pencil, Paint()..color = const Color(0xFFC9A24A));
    canvas.drawCircle(
      Offset(size.width * 0.80, size.height * 0.37),
      2.2,
      Paint()..color = const Color(0xFF3A2A18),
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

/// Lower kids drawer — labeled coming boxes, same table, no cartoon.
class KidsDrawer extends StatelessWidget {
  const KidsDrawer({super.key, required this.onTap, this.compact = false});

  final ValueChanged<String> onTap;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    return CustomPaint(
      painter: const _KidsDrawerPainter(),
      child: Padding(
        padding: EdgeInsets.fromLTRB(
          compact ? 8 : 12,
          16,
          compact ? 8 : 12,
          10,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              'Kids drawer',
              style: NightPalette.ivoryOnWalnut(size: 11, letterSpacing: 0.8),
            ),
            const SizedBox(height: 6),
            Row(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                for (var i = 0; i < GameCatalog.kidsShelf.length; i++) ...[
                  if (i > 0) SizedBox(width: compact ? 5 : 8),
                  _KidsBox(
                    game: GameCatalog.kidsShelf[i],
                    compact: compact,
                    onTap: () => onTap(GameCatalog.kidsShelf[i].id),
                  ),
                ],
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _KidsBox extends StatelessWidget {
  const _KidsBox({
    required this.game,
    required this.onTap,
    required this.compact,
  });

  final DrawerGame game;
  final VoidCallback onTap;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final w = compact ? 58.0 : 68.0;
    final h = compact ? 50.0 : 56.0;
    return ShelfLift(
      key: Key('kids-box-${game.id}'),
      hitPadding: const EdgeInsets.fromLTRB(8, 10, 8, 10),
      onTap: onTap,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          CustomPaint(
            painter: const _KidsBoxPainter(),
            child: SizedBox(width: w, height: h),
          ),
          const SizedBox(height: 3),
          SizedBox(
            width: w + 8,
            child: Text(
              game.displayName,
              textAlign: TextAlign.center,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: NightPalette.ivoryOnWalnut(size: 9, letterSpacing: 0.15),
            ),
          ),
        ],
      ),
    );
  }
}

class _KidsDrawerPainter extends CustomPainter {
  const _KidsDrawerPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final face = RRect.fromRectAndRadius(
      Rect.fromLTWH(0, size.height * 0.18, size.width, size.height * 0.72),
      const Radius.circular(8),
    );
    canvas.drawShadow(
      Path()..addRRect(face),
      Colors.black.withValues(alpha: 0.5),
      14,
      true,
    );
    canvas.drawRRect(
      face,
      Looks.imageTile(
        Looks.walnut,
        scale: 0.75,
        fallback: const Color(0xFF3A2416),
      ),
    );
    canvas.drawRRect(
      face,
      Paint()
        ..shader = Looks.linear(
          face.outerRect.topCenter,
          face.outerRect.bottomCenter,
          const [Color(0x33E8C989), Color(0x14000000), Color(0x66000000)],
        ),
    );
    final pull = RRect.fromRectAndRadius(
      Rect.fromCenter(
        center: Offset(size.width / 2, size.height * 0.22),
        width: 36,
        height: 6,
      ),
      const Radius.circular(3),
    );
    canvas.drawRRect(pull, Paint()..color = const Color(0xFFC9A24A));
    canvas.drawRRect(
      face,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.1
        ..color = const Color(0xAAC4A46A),
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

class _KidsBoxPainter extends CustomPainter {
  const _KidsBoxPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final body = RRect.fromRectAndRadius(
      Rect.fromLTWH(2, size.height * 0.22, size.width - 4, size.height * 0.7),
      const Radius.circular(4),
    );
    final lid = RRect.fromRectAndRadius(
      Rect.fromLTWH(1, 2, size.width - 2, size.height * 0.46),
      const Radius.circular(4),
    );
    canvas.drawShadow(
      Path()..addRRect(body),
      Colors.black.withValues(alpha: 0.55),
      10,
      true,
    );
    canvas.drawRRect(
      body,
      Looks.imageTile(Looks.walnut, scale: 0.8, fallback: NightPalette.walnut),
    );
    canvas.drawRRect(
      lid,
      Looks.imageTile(
        Looks.walnut,
        scale: 0.55,
        fallback: const Color(0xFF4A2E18),
      ),
    );
    canvas.drawRRect(
      lid,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1
        ..color = const Color(0xBBC4A46A),
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
