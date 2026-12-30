import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'shelf_model.dart';

class ShelfColors {
  const ShelfColors._();

  static const feltTop = Color(0xFF22402F);
  static const feltMid = Color(0xFF1C3628);
  static const feltDeep = Color(0xFF16291F);
  static const feltCard = Color(0xFF1F3D2D);
  static const feltLite = Color(0xFF386A4F);
  static const ink = Color(0xFF2A1A10);
  static const inkSoft = Color(0xFF5A4532);
  static const ivory = Color(0xFFF8ECD2);
  static const greet = Color(0xFFE9D9B6);
  static const greetDim = Color(0xFFBFAE8A);
  static const brass = Color(0xFFC9A25A);
  static const brassLite = Color(0xFFF0D08C);
  static const brassDeep = Color(0xFF8F6A2C);
  static const cream = Color(0xFFF6EAD0);
  static const creamDeep = Color(0xFFE4D0A8);
  static const paper = Color(0xFFFFFAF0);
  static const section = Color(0xFFD9BF86);
  static const link = Color(0xFFE8C27A);
  static const walnut = Color(0xFF6B4226);
  static const walnutDeep = Color(0xFF4A2C18);
  static const railInk = Color(0xFFD8C4A0);
  static const railOn = Color(0xFFF6E2B0);
  static const pip = Color(0xFF2A1A10);
  static const heart = Color(0xFF9B2F26);
  static const rule = Color(0xFF7A3A22);
  static const kicker = Color(0xFF7A5A2A);
  static const liveDot = Color(0xFF3C8A54);
}

class LampMark extends StatelessWidget {
  const LampMark({super.key, this.size = 28});

  final double size;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: size,
      height: size * 1.15,
      child: CustomPaint(painter: _LampPainter()),
    );
  }
}

class _LampPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final glow = Paint()..color = const Color(0x40FFCF7A);
    canvas.drawOval(
      Rect.fromCenter(
        center: Offset(w * 0.5, h * 0.48),
        width: w,
        height: h * 0.34,
      ),
      glow,
    );
    final shade = Paint()
      ..shader = const LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [Color(0xFFFFD98A), Color(0xFFE09A3E)],
      ).createShader(Rect.fromLTWH(0, 0, w, h));
    final shadePath = Path()
      ..moveTo(w * 0.2, h * 0.42)
      ..lineTo(w * 0.32, h * 0.06)
      ..lineTo(w * 0.68, h * 0.06)
      ..lineTo(w * 0.8, h * 0.42)
      ..close();
    canvas.drawPath(shadePath, shade);
    final brass = Paint()..color = ShelfColors.brass;
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(w * 0.46, h * 0.4, w * 0.08, h * 0.38),
        const Radius.circular(1),
      ),
      brass,
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(w * 0.26, h * 0.78, w * 0.48, h * 0.1),
        const Radius.circular(3),
      ),
      brass,
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

class IvoryDie extends StatelessWidget {
  const IvoryDie({
    super.key,
    required this.face,
    this.size = 36,
    this.angle = 0,
  });

  final int face;
  final double size;
  final double angle;

  @override
  Widget build(BuildContext context) {
    return Transform.rotate(
      angle: angle,
      child: Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(size * 0.22),
          gradient: const LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [Color(0xFFFBF4E4), Color(0xFFDCCBAA)],
          ),
          boxShadow: const [
            BoxShadow(
              color: Color(0x59000000),
              blurRadius: 3,
              offset: Offset(1.2, 2.4),
            ),
          ],
        ),
        child: CustomPaint(painter: _PipPainter(face.clamp(1, 6))),
      ),
    );
  }
}

class _PipPainter extends CustomPainter {
  _PipPainter(this.face);

  final int face;

  static const _spots = <int, List<int>>{
    1: [4],
    2: [0, 8],
    3: [0, 4, 8],
    4: [0, 2, 6, 8],
    5: [0, 2, 4, 6, 8],
    6: [0, 2, 3, 5, 6, 8],
  };

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()..color = ShelfColors.pip;
    final r = size.width * 0.085;
    final spots = _spots[face] ?? const [4];
    for (final index in spots) {
      final col = index % 3;
      final row = index ~/ 3;
      final dx = size.width * (0.24 + col * 0.26);
      final dy = size.height * (0.24 + row * 0.26);
      canvas.drawCircle(Offset(dx, dy), r, paint);
    }
  }

  @override
  bool shouldRepaint(covariant _PipPainter oldDelegate) =>
      oldDelegate.face != face;
}

class FarkleArt extends StatelessWidget {
  const FarkleArt({super.key, this.compact = false});

  final bool compact;

  @override
  Widget build(BuildContext context) {
    final die = compact ? 22.0 : 34.0;
    final held = die * 0.92;
    return SizedBox(
      width: compact ? 120 : 168,
      height: compact ? 78 : 130,
      child: Stack(
        children: [
          Positioned.fill(
            child: Transform.rotate(
              angle: -0.06,
              child: Container(
                margin: EdgeInsets.fromLTRB(
                  compact ? 10 : 16,
                  compact ? 8 : 14,
                  compact ? 22 : 28,
                  compact ? 6 : 10,
                ),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(12),
                  gradient: const LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [Color(0xFF8A5A35), Color(0xFF4A2C18)],
                  ),
                ),
                padding: const EdgeInsets.all(5),
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(8),
                    gradient: const RadialGradient(
                      center: Alignment(-0.2, 0.1),
                      radius: 0.9,
                      colors: [Color(0xFF3A6A4C), Color(0xFF173225)],
                    ),
                  ),
                ),
              ),
            ),
          ),
          Positioned(
            left: compact ? 22 : 34,
            top: compact ? 18 : 32,
            child: IvoryDie(face: 5, size: die, angle: -0.2),
          ),
          Positioned(
            left: compact ? 40 : 58,
            top: compact ? 12 : 22,
            child: IvoryDie(face: 3, size: die * 0.94, angle: 0.18),
          ),
          Positioned(
            left: compact ? 34 : 50,
            top: compact ? 34 : 54,
            child: IvoryDie(face: 6, size: die * 0.9, angle: 0.08),
          ),
          Positioned(
            left: compact ? 54 : 78,
            top: compact ? 30 : 48,
            child: IvoryDie(face: 2, size: die * 0.86, angle: -0.28),
          ),
          Positioned(
            right: compact ? 2 : 4,
            top: compact ? 8 : 16,
            child: Container(
              padding: const EdgeInsets.all(3),
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                border: Border.all(color: ShelfColors.brass, width: 2),
                color: const Color(0x33240F08),
              ),
              child: IvoryDie(face: 1, size: held, angle: 0.12),
            ),
          ),
        ],
      ),
    );
  }
}

class MiniCard extends StatelessWidget {
  const MiniCard({
    super.key,
    required this.rank,
    this.red = false,
    this.width = 28,
    this.height = 36,
    this.back = false,
  });

  final String rank;
  final bool red;
  final double width;
  final double height;
  final bool back;

  @override
  Widget build(BuildContext context) {
    final ink = red ? ShelfColors.heart : ShelfColors.ink;
    return Container(
      width: width,
      height: height,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: back ? const Color(0xFF7A2F22) : const Color(0xFFF8EFDC),
        borderRadius: BorderRadius.circular(4),
        border: Border.all(
          color: back ? const Color(0xFFF3E7CF) : const Color(0xFFD6C39B),
        ),
        boxShadow: const [
          BoxShadow(
            color: Color(0x40000000),
            blurRadius: 2,
            offset: Offset(1, 2),
          ),
        ],
      ),
      child: back
          ? null
          : Text(
              rank,
              style: TextStyle(
                fontFamily: 'Playfair',
                fontWeight: FontWeight.w700,
                fontSize: width * 0.42,
                color: ink,
                height: 1,
              ),
            ),
    );
  }
}

class RunArt extends StatelessWidget {
  const RunArt({super.key, this.compact = false});

  final bool compact;

  @override
  Widget build(BuildContext context) {
    final w = compact ? 118.0 : 176.0;
    final h = compact ? 78.0 : 132.0;
    return SizedBox(
      width: w,
      height: h,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Positioned(
            right: 0,
            top: 0,
            child: Transform.rotate(angle: 0.08, child: _tinyBoard(compact)),
          ),
          Positioned(
            left: compact ? 0 : 8,
            bottom: 0,
            child: Transform.rotate(
              angle: -0.18,
              child: MiniCard(
                rank: 'J',
                width: compact ? 28 : 40,
                height: compact ? 40 : 56,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _tinyBoard(bool compact) {
    const ranks = ['A', 'K', 'Q', '10', '9', '8', '7', '6', '5', '4', '3', '2'];
    const chips = <int, Color>{
      5: Color(0xFFF3E6C8),
      6: Color(0xFFC9A25A),
      7: Color(0xFFA8452F),
      8: Color(0xFF2F6B45),
      2: Color(0xFF2F6B45),
      14: Color(0xFFC9A25A),
    };
    final cell = compact ? 13.0 : 18.0;
    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: const Color(0xFF5A3520),
        borderRadius: BorderRadius.circular(6),
      ),
      child: Container(
        color: const Color(0xFF1B3A2A),
        padding: const EdgeInsets.all(3),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (var row = 0; row < 4; row++)
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  for (var col = 0; col < 5; col++)
                    _Stamp(
                      size: cell,
                      rank: ranks[(row * 5 + col) % ranks.length],
                      red: (row + col).isOdd,
                      chip: chips[row * 5 + col],
                    ),
                ],
              ),
          ],
        ),
      ),
    );
  }
}

class _Stamp extends StatelessWidget {
  const _Stamp({
    required this.size,
    required this.rank,
    required this.red,
    this.chip,
  });

  final double size;
  final String rank;
  final bool red;
  final Color? chip;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size * 0.86,
      margin: const EdgeInsets.all(0.7),
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: const Color(0xFFF8EFDC),
        borderRadius: BorderRadius.circular(2),
      ),
      child: chip == null
          ? Text(
              rank,
              style: TextStyle(
                fontFamily: 'Playfair',
                fontSize: size * 0.42,
                fontWeight: FontWeight.w700,
                height: 1,
                color: red ? const Color(0xFFA33B32) : const Color(0xFF2A1A10),
              ),
            )
          : Container(
              width: size * 0.62,
              height: size * 0.62,
              decoration: BoxDecoration(
                color: chip,
                shape: BoxShape.circle,
                border: Border.all(color: const Color(0xFF2A1A10), width: 0.6),
              ),
            ),
    );
  }
}

class ScorePadArt extends StatelessWidget {
  const ScorePadArt({super.key});

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 96,
      height: 86,
      child: Stack(
        children: [
          Transform.rotate(
            angle: -0.1,
            child: Container(
              width: 78,
              height: 80,
              margin: const EdgeInsets.only(left: 4, top: 2),
              decoration: BoxDecoration(
                color: const Color(0xFFF8EFDC),
                borderRadius: BorderRadius.circular(3),
                boxShadow: const [
                  BoxShadow(
                    color: Color(0x55000000),
                    blurRadius: 4,
                    offset: Offset(2, 3),
                  ),
                ],
              ),
              child: Column(
                children: [
                  Container(
                    height: 12,
                    decoration: const BoxDecoration(
                      color: Color(0xFF7A2F22),
                      borderRadius: BorderRadius.vertical(
                        top: Radius.circular(3),
                      ),
                    ),
                  ),
                  const SizedBox(height: 6),
                  for (var i = 0; i < 4; i++)
                    Container(
                      margin: const EdgeInsets.symmetric(
                        horizontal: 6,
                        vertical: 3,
                      ),
                      height: 1,
                      color: const Color(0xFF9FB6C9),
                    ),
                ],
              ),
            ),
          ),
          Positioned(
            right: 0,
            bottom: 16,
            child: Transform.rotate(
              angle: 0.6,
              child: Container(
                width: 46,
                height: 6,
                decoration: BoxDecoration(
                  color: const Color(0xFFE2B13C),
                  borderRadius: BorderRadius.circular(1),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class OldMaidArt extends StatelessWidget {
  const OldMaidArt({super.key});

  @override
  Widget build(BuildContext context) {
    return const SizedBox(
      width: 120,
      height: 78,
      child: Stack(
        children: [
          Positioned(left: 22, top: 8, child: _MaidBack()),
          Positioned(
            left: 48,
            top: 4,
            child: MiniCard(rank: 'Q', width: 42, height: 62),
          ),
        ],
      ),
    );
  }
}

class _MaidBack extends StatelessWidget {
  const _MaidBack();

  @override
  Widget build(BuildContext context) {
    return Transform.rotate(
      angle: -0.12,
      child: Container(
        width: 40,
        height: 58,
        decoration: BoxDecoration(
          color: const Color(0xFF1E3A2C),
          borderRadius: BorderRadius.circular(4),
          border: Border.all(color: ShelfColors.brass, width: 1.4),
        ),
        alignment: Alignment.center,
        child: Container(
          width: 22,
          height: 32,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(2),
            border: Border.all(color: const Color(0xFFC9A25A)),
          ),
        ),
      ),
    );
  }
}

class GoFishArt extends StatelessWidget {
  const GoFishArt({super.key});

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 120,
      height: 78,
      child: Stack(
        children: [
          Positioned(
            left: 8,
            top: 6,
            child: Transform.rotate(
              angle: -0.2,
              child: const MiniCard(rank: '3', width: 40, height: 58),
            ),
          ),
          Positioned(
            left: 40,
            top: 2,
            child: Transform.rotate(angle: 0.16, child: const _FishCard()),
          ),
        ],
      ),
    );
  }
}

class _FishCard extends StatelessWidget {
  const _FishCard();

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 44,
      height: 62,
      decoration: BoxDecoration(
        color: const Color(0xFFF8EFDC),
        borderRadius: BorderRadius.circular(4),
        border: Border.all(color: const Color(0xFFD6C39B)),
        boxShadow: const [
          BoxShadow(
            color: Color(0x40000000),
            blurRadius: 2,
            offset: Offset(1, 2),
          ),
        ],
      ),
      child: const Column(
        children: [
          Align(
            alignment: Alignment.topLeft,
            child: Padding(
              padding: EdgeInsets.only(left: 4, top: 2),
              child: Text(
                '3',
                style: TextStyle(
                  fontFamily: 'Playfair',
                  fontWeight: FontWeight.w700,
                  fontSize: 12,
                  color: ShelfColors.heart,
                ),
              ),
            ),
          ),
          Expanded(child: CustomPaint(painter: _FishPainter())),
        ],
      ),
    );
  }
}

class _FishPainter extends CustomPainter {
  const _FishPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()..color = ShelfColors.heart;
    final path = Path();
    final cx = size.width * 0.45;
    final cy = size.height * 0.5;
    path.moveTo(cx - 12, cy);
    path.quadraticBezierTo(cx, cy - 10, cx + 10, cy);
    path.quadraticBezierTo(cx, cy + 10, cx - 12, cy);
    path.moveTo(cx + 10, cy);
    path.lineTo(cx + 18, cy - 6);
    path.lineTo(cx + 16, cy);
    path.lineTo(cx + 18, cy + 6);
    path.close();
    canvas.drawPath(path, paint);
    canvas.drawCircle(
      Offset(cx - 4, cy - 1),
      1.3,
      Paint()..color = const Color(0xFFF8EFDC),
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

class CardFanArt extends StatelessWidget {
  const CardFanArt({super.key, this.backs = false});

  final bool backs;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 120,
      height: 72,
      child: Stack(
        alignment: Alignment.center,
        children: [
          for (var i = 0; i < 3; i++)
            Transform.rotate(
              angle: (i - 1) * 0.18,
              child: MiniCard(
                rank: const ['A', 'K', 'Q'][i],
                red: i == 1,
                back: backs,
                width: 32,
                height: 46,
              ),
            ),
        ],
      ),
    );
  }
}

class SampleHatch extends StatelessWidget {
  const SampleHatch({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xFF36433B), Color(0xFF28322C)],
        ),
      ),
      child: CustomPaint(painter: const _HatchPainter(), child: child),
    );
  }
}

class _HatchPainter extends CustomPainter {
  const _HatchPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = const Color(0x10F3E7CF)
      ..strokeWidth = 5;
    for (var x = -size.height; x < size.width; x += 11) {
      canvas.drawLine(
        Offset(x, size.height),
        Offset(x + size.height, 0),
        paint,
      );
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

Widget shelfArtFor(ShelfEntry entry, {bool compact = true}) {
  final art = _shelfArt(entry, compact: compact);
  final box = switch (entry.id) {
    'farkle' || 'five-dice' => 'assets/props/box_farkle.webp',
    'go-fish' => 'assets/props/box_fish.webp',
    'run' => 'assets/props/box_run.webp',
    'scorecard' => 'assets/props/box_score.webp',
    _ => null,
  };
  if (box == null) return art;
  return Image.asset(
    box,
    height: compact ? 72 : 96,
    filterQuality: FilterQuality.medium,
  );
}

Widget _shelfArt(ShelfEntry entry, {bool compact = true}) {
  switch (entry.id) {
    case 'farkle':
    case 'five-dice':
      return FarkleArt(compact: compact);
    case 'run':
      return RunArt(compact: compact);
    case 'go-fish':
      return const GoFishArt();
    case 'old-maid':
      return const OldMaidArt();
    case 'scorecard':
      return const ScorePadArt();
    case 'tricks':
    case 'gin':
    case 'crazy-eights':
    case 'war':
      return const CardFanArt();
    case 'crossroads':
      return const _CrossArt();
    default:
      return const CardFanArt(backs: true);
  }
}

class _CrossArt extends StatelessWidget {
  const _CrossArt();

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 110,
      height: 70,
      child: Transform.rotate(
        angle: -0.08,
        child: Container(
          decoration: BoxDecoration(
            color: const Color(0xFF5A3520),
            borderRadius: BorderRadius.circular(8),
          ),
          padding: const EdgeInsets.all(6),
          child: DecoratedBox(
            decoration: BoxDecoration(
              color: const Color(0xFF2A4D37),
              borderRadius: BorderRadius.circular(4),
            ),
            child: CustomPaint(painter: _CrossPainter()),
          ),
        ),
      ),
    );
  }
}

class _CrossPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = const Color(0xFFECE0C4)
      ..strokeWidth = 6
      ..strokeCap = StrokeCap.round;
    canvas.drawLine(
      Offset(4, size.height / 2),
      Offset(size.width - 4, size.height / 2),
      paint,
    );
    canvas.drawLine(
      Offset(size.width / 2, 4),
      Offset(size.width / 2, size.height - 4),
      paint,
    );
    final chip = Paint()..color = ShelfColors.brass;
    canvas.drawCircle(Offset(size.width * 0.3, size.height * 0.5), 5, chip);
    canvas.drawCircle(
      Offset(size.width * 0.7, size.height * 0.5),
      5,
      Paint()..color = const Color(0xFFA8452F),
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

class SampleRibbon extends StatelessWidget {
  const SampleRibbon({super.key});

  @override
  Widget build(BuildContext context) {
    return Positioned(
      top: 14,
      right: -36,
      child: Transform.rotate(
        angle: math.pi / 4,
        child: Container(
          width: 120,
          alignment: Alignment.center,
          color: const Color(0xFFD9CFB4),
          padding: const EdgeInsets.symmetric(vertical: 3),
          child: const Text(
            'SAMPLE',
            key: Key('shelf-sample-ribbon'),
            style: TextStyle(
              fontFamily: 'Outfit',
              fontWeight: FontWeight.w700,
              fontSize: 11,
              letterSpacing: 1.1,
              color: ShelfColors.ink,
            ),
          ),
        ),
      ),
    );
  }
}
