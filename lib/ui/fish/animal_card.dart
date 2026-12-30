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
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 140),
        width: width,
        height: height,
        transform: Matrix4.translationValues(0, selected ? -10 : 0, 0),
        decoration: BoxDecoration(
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
        clipBehavior: Clip.antiAlias,
        child: faceDown
            ? Image.asset(
                'assets/props/card_back.webp',
                fit: BoxFit.cover,
                filterQuality: FilterQuality.medium,
              )
            : Stack(
                fit: StackFit.expand,
                children: [
                  Image.asset(
                    'assets/props/card_face.webp',
                    fit: BoxFit.cover,
                    filterQuality: FilterQuality.medium,
                  ),
                  Padding(
                    padding: EdgeInsets.fromLTRB(
                      width < 24 ? 1 : 4,
                      width < 24 ? 1 : 4,
                      width < 24 ? 1 : 4,
                      width < 24 ? 1 : 4,
                    ),
                    child: Column(
                      children: [
                    Expanded(
                      child: Align(
                        alignment: Alignment.centerLeft,
                        child: SizedBox(
                          width: (nameBand ?? width).clamp(18, width),
                          child: Image.asset(
                            'assets/props/animal_${animal.one.toLowerCase()}.webp',
                            fit: BoxFit.contain,
                            filterQuality: FilterQuality.medium,
                          ),
                        ),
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
                ],
              ),
      ),
    );
  }
}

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
