import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../engine/go_fish.dart';
import '../../theme/looks.dart';

/// Storybook animal card. Painted here — no borrowed art.
class AnimalCard extends StatelessWidget {
  const AnimalCard({
    super.key,
    required this.rank,
    this.width = 76,
    this.height = 108,
    this.selected = false,
    this.faceDown = false,
    this.nameBand,
    this.onTap,
  });

  final int rank;
  final double width;
  final double height;
  final bool selected;
  final bool faceDown;

  /// Width of the uncovered strip. Names stay inside it when cards overlap.
  final double? nameBand;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final animal = fishAnimal(rank);
    final wash = Color(animal.tint);
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 140),
        width: width,
        height: height,
        transform: Matrix4.translationValues(0, selected ? -10 : 0, 0),
        decoration: BoxDecoration(
          color: faceDown
              ? const Color(0xFF1E3A2C)
              : Color.lerp(wash, Colors.white, 0.72),
          borderRadius: BorderRadius.circular(8),
          border: Border.all(
            color: selected ? NightPalette.brass : const Color(0xFFC4A25A),
            width: selected ? 2.4 : 1.2,
          ),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.22),
              blurRadius: 6,
              offset: const Offset(0, 3),
            ),
          ],
        ),
        child: faceDown
            ? Center(
                child: Container(
                  width: width * 0.46,
                  height: height * 0.42,
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(4),
                    border: Border.all(color: const Color(0xFFC9A25A)),
                  ),
                ),
              )
            : Padding(
                padding: EdgeInsets.fromLTRB(
                  width < 24 ? 1 : 4,
                  width < 24 ? 1 : 4,
                  width < 24 ? 1 : 4,
                  width < 24 ? 1 : 4,
                ),
                child: Column(
                  children: [
                    Expanded(
                      child: CustomPaint(
                        painter: _AnimalPainter(
                          rank,
                          Color.lerp(wash, const Color(0xFF2A1A10), 0.35)!,
                        ),
                        child: const SizedBox.expand(),
                      ),
                    ),
                    if (width >= 24)
                      Align(
                        alignment: Alignment.centerLeft,
                        child: SizedBox(
                          width: (nameBand ?? width).clamp(18, width),
                          child: FittedBox(
                            fit: BoxFit.scaleDown,
                            alignment: Alignment.centerLeft,
                            child: Text(
                              animal.one,
                              maxLines: 1,
                              style: NightPalette.inkOnCream(
                                size: width < 60 ? 11 : 13,
                                weight: FontWeight.w700,
                              ),
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
      ),
    );
  }
}

class _AnimalPainter extends CustomPainter {
  _AnimalPainter(this.rank, this.ink);

  final int rank;
  final Color ink;

  @override
  void paint(Canvas canvas, Size size) {
    final p = Paint()..color = ink;
    final cx = size.width / 2;
    final cy = size.height / 2;
    switch (rank) {
      case 1:
        final body = Path()
          ..moveTo(cx - 16, cy)
          ..quadraticBezierTo(cx, cy - 12, cx + 10, cy)
          ..quadraticBezierTo(cx, cy + 12, cx - 16, cy);
        canvas.drawPath(body, p);
        canvas.drawCircle(
          Offset(cx - 4, cy - 2),
          1.4,
          Paint()..color = Colors.white,
        );
        break;
      case 2:
        canvas.drawCircle(Offset(cx, cy + 2), 12, p);
        canvas.drawPath(
          Path()
            ..moveTo(cx - 8, cy - 6)
            ..lineTo(cx - 14, cy - 18)
            ..lineTo(cx - 2, cy - 8)
            ..moveTo(cx + 8, cy - 6)
            ..lineTo(cx + 14, cy - 18)
            ..lineTo(cx + 2, cy - 8),
          p,
        );
        break;
      case 3:
        canvas.drawCircle(Offset(cx, cy + 2), 13, p);
        canvas.drawCircle(
          Offset(cx - 5, cy),
          4,
          Paint()..color = const Color(0xFFF6EAD0),
        );
        canvas.drawCircle(
          Offset(cx + 5, cy),
          4,
          Paint()..color = const Color(0xFFF6EAD0),
        );
        canvas.drawCircle(Offset(cx - 5, cy), 1.6, Paint()..color = ink);
        canvas.drawCircle(Offset(cx + 5, cy), 1.6, Paint()..color = ink);
        break;
      case 4:
        canvas.drawCircle(Offset(cx, cy + 4), 13, p);
        canvas.drawCircle(Offset(cx - 10, cy - 8), 5, p);
        canvas.drawCircle(Offset(cx + 10, cy - 8), 5, p);
        break;
      case 5:
        canvas.drawOval(
          Rect.fromCenter(center: Offset(cx, cy + 4), width: 28, height: 16),
          p,
        );
        canvas.drawCircle(Offset(cx - 8, cy - 6), 4, p);
        canvas.drawCircle(Offset(cx + 8, cy - 6), 4, p);
        break;
      case 6:
        canvas.drawCircle(Offset(cx, cy + 2), 11, p);
        canvas.drawPath(
          Path()
            ..moveTo(cx - 8, cy - 4)
            ..lineTo(cx - 12, cy - 16)
            ..lineTo(cx - 2, cy - 6)
            ..moveTo(cx + 8, cy - 4)
            ..lineTo(cx + 12, cy - 16)
            ..lineTo(cx + 2, cy - 6),
          p,
        );
        break;
      case 7:
        canvas.drawCircle(Offset(cx, cy + 2), 11, p);
        canvas.drawOval(
          Rect.fromCenter(
            center: Offset(cx - 12, cy - 2),
            width: 8,
            height: 14,
          ),
          p,
        );
        canvas.drawCircle(Offset(cx + 6, cy + 6), 4, p);
        break;
      case 8:
        canvas.drawCircle(Offset(cx, cy + 4), 10, p);
        canvas.drawOval(
          Rect.fromCenter(
            center: Offset(cx - 5, cy - 10),
            width: 6,
            height: 16,
          ),
          p,
        );
        canvas.drawOval(
          Rect.fromCenter(
            center: Offset(cx + 5, cy - 10),
            width: 6,
            height: 16,
          ),
          p,
        );
        break;
      case 9:
        canvas.drawOval(
          Rect.fromCenter(
            center: Offset(cx - 2, cy + 2),
            width: 22,
            height: 16,
          ),
          p,
        );
        canvas.drawPath(
          Path()
            ..moveTo(cx + 6, cy)
            ..lineTo(cx + 16, cy + 2)
            ..lineTo(cx + 6, cy + 6)
            ..close(),
          Paint()..color = const Color(0xFFE07A32),
        );
        break;
      case 10:
        canvas.drawOval(
          Rect.fromCenter(center: Offset(cx, cy + 2), width: 26, height: 18),
          p,
        );
        canvas.drawCircle(Offset(cx + 12, cy + 2), 5, p);
        canvas.drawLine(
          Offset(cx - 6, cy - 4),
          Offset(cx + 4, cy + 8),
          Paint()
            ..color = const Color(0xFFF6EAD0)
            ..strokeWidth = 1.2,
        );
        break;
      case 11:
        canvas.drawCircle(
          Offset(cx, cy),
          14,
          Paint()..color = const Color(0xFFC9892E),
        );
        canvas.drawCircle(Offset(cx, cy + 2), 8, p);
        break;
      case 12:
        canvas.drawCircle(Offset(cx - 2, cy + 2), 11, p);
        canvas.drawOval(
          Rect.fromCenter(center: Offset(cx - 12, cy), width: 12, height: 16),
          p,
        );
        canvas.drawPath(
          Path()
            ..moveTo(cx + 4, cy + 6)
            ..quadraticBezierTo(cx + 14, cy + 14, cx + 6, cy + 16),
          Paint()
            ..color = ink
            ..style = PaintingStyle.stroke
            ..strokeWidth = 2,
        );
        break;
      default:
        canvas.drawOval(
          Rect.fromCenter(center: Offset(cx, cy + 2), width: 24, height: 16),
          p,
        );
        canvas.drawOval(
          Rect.fromCenter(center: Offset(cx + 4, cy + 4), width: 8, height: 6),
          Paint()..color = const Color(0xFFE07A8A),
        );
    }
    canvas.drawCircle(Offset(cx, cy), 0, Paint());
  }

  @override
  bool shouldRepaint(covariant _AnimalPainter oldDelegate) =>
      oldDelegate.rank != rank;
}

/// Three backs, slightly fanned, for a hidden hand.
class FaceDownFan extends StatelessWidget {
  const FaceDownFan({super.key, this.count = 0});

  final int count;

  @override
  Widget build(BuildContext context) {
    final n = math.min(3, math.max(count, 1));
    return SizedBox(
      width: 54,
      height: 36,
      child: Stack(
        children: [
          for (var i = 0; i < n; i++)
            Positioned(
              left: i * 8.0,
              child: Transform.rotate(
                angle: (i - 1) * 0.12,
                child: const AnimalCard(
                  rank: 1,
                  width: 28,
                  height: 36,
                  faceDown: true,
                ),
              ),
            ),
        ],
      ),
    );
  }
}
