import 'package:flutter/material.dart';

import '../../engine/match.dart';
import '../../engine/score_copy.dart';
import '../../theme/looks.dart';
import '../widgets/dice_sprites.dart';
import '../widgets/plaques.dart';

/// Dice the current chair is keeping this turn: live holds plus locked dice
/// from earlier tosses. Faces must still be on the table.
List<TableDie> keptDiceOf(FarkleMatch match) {
  if (match.phase == TurnPhase.farkled ||
      match.phase == TurnPhase.handingOff ||
      match.phase == TurnPhase.gameOver) {
    return const [];
  }
  return [
    for (final d in match.dice)
      if ((d.selected || d.locked) && d.face != null) d,
  ];
}

Set<int> keptDieIds(FarkleMatch match) => {
  for (final d in keptDiceOf(match)) d.id,
};

/// Running turn total beside the kept row. Sitting plus this toss, never
/// banked pad points.
int keptTurnScore(FarkleMatch match) {
  if (match.phase == TurnPhase.selecting) return match.pendingTurnTotal;
  return match.turnScore;
}

/// Partition kept dice into scoring sets when the hold (or locked faces)
/// can be read that way. Leftover non-scoring dice stay in their own cluster
/// so a bad tap can still be returned to the tray.
List<List<TableDie>> groupKeptDice(List<TableDie> kept, FarkleMatch match) {
  if (kept.isEmpty) return const [];
  final faces = [for (final d in kept) d.face ?? 0];
  final scored = match.scoring.scoreHold(faces);

  if (scored.valid && scored.straight) {
    final ordered = List<TableDie>.of(kept)
      ..sort((a, b) => (a.face ?? 0).compareTo(b.face ?? 0));
    return [ordered];
  }
  if (scored.valid && scored.threePairs) {
    return _groupsByFace(kept, minCount: 2);
  }
  if (scored.valid && scored.twoTriples) {
    return _groupsByFace(kept, minCount: 3);
  }

  final remaining = List<TableDie>.of(kept);
  final groups = <List<TableDie>>[];

  void takeFace(int face, {int min = 1}) {
    final hit = remaining.where((d) => d.face == face).toList();
    if (hit.length < min) return;
    groups.add(hit);
    remaining.removeWhere((d) => d.face == face);
  }

  for (var face = 1; face <= 6; face++) {
    takeFace(face, min: 3);
  }
  takeFace(1);
  takeFace(5);
  if (remaining.isNotEmpty) {
    groups.add(List<TableDie>.of(remaining));
  }
  return groups;
}

List<List<TableDie>> _groupsByFace(
  List<TableDie> kept, {
  required int minCount,
}) {
  final groups = <List<TableDie>>[];
  for (var face = 1; face <= 6; face++) {
    final hit = kept.where((d) => d.face == face).toList();
    if (hit.length >= minCount) groups.add(hit);
  }
  final leftover = [
    for (final d in kept)
      if (!groups.any((g) => g.any((x) => x.id == d.id))) d,
  ];
  if (leftover.isNotEmpty) groups.add(leftover);
  return groups;
}

/// Walnut/felt kept row. No Material pills — ivory dice on the felt, grouped,
/// with the running turn score in ivory type.
class KeptDiceRow extends StatelessWidget {
  const KeptDiceRow({
    super.key,
    required this.match,
    required this.canReturn,
    required this.onReturn,
    this.compact = false,
    this.dense = false,
  });

  final FarkleMatch match;
  final bool canReturn;
  final void Function(int id) onReturn;
  final bool compact;
  final bool dense;

  @override
  Widget build(BuildContext context) {
    final kept = keptDiceOf(match);
    if (kept.isEmpty) return const SizedBox.shrink();
    final groups = groupKeptDice(kept, match);
    final dieSize = dense ? 36.0 : (compact ? 44.0 : 50.0);
    final score = keptTurnScore(match);
    final reduce = MediaQuery.disableAnimationsOf(context);

    return Padding(
      key: const Key('kept-dice-row'),
      padding: EdgeInsets.fromLTRB(compact ? 2 : 6, 2, compact ? 2 : 6, 4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Expanded(
            child: DecoratedBox(
              key: const Key('kept-strip'),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(12),
                gradient: const LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [
                    Color(0xFF5A3820),
                    Color(0xFF3A2214),
                    Color(0xFF2A160C),
                  ],
                ),
                border: Border.all(color: const Color(0x88C9A24A), width: 1),
                boxShadow: const [
                  BoxShadow(
                    color: Color(0x66000000),
                    blurRadius: 6,
                    offset: Offset(0, 2),
                  ),
                ],
              ),
              child: Padding(
                padding: const EdgeInsets.fromLTRB(8, 4, 8, 4),
                child: SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: [
                      for (var g = 0; g < groups.length; g++) ...[
                        if (g > 0) SizedBox(width: dense ? 8 : 12),
                        _KeptGroup(
                          dice: groups[g],
                          size: dieSize,
                          badIds: match.problemHoldIds,
                          canReturn: canReturn,
                          onReturn: onReturn,
                          reduceMotion: reduce,
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(width: 8),
          FeltSlip(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Text(
                  ScoreCopy.comma(score),
                  key: const Key('kept-turn-score'),
                  style: NightPalette.ivoryOnWalnut(
                    size: dense ? 13 : 15,
                    letterSpacing: 0.4,
                  ),
                ),
                Text(
                  'this turn',
                  style: NightPalette.ivoryOnWalnut(
                    size: dense ? 9 : 10,
                    letterSpacing: 0.6,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _KeptGroup extends StatelessWidget {
  const _KeptGroup({
    required this.dice,
    required this.size,
    required this.badIds,
    required this.canReturn,
    required this.onReturn,
    required this.reduceMotion,
  });

  final List<TableDie> dice;
  final double size;
  final Set<int> badIds;
  final bool canReturn;
  final void Function(int id) onReturn;
  final bool reduceMotion;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (var i = 0; i < dice.length; i++) ...[
          if (i > 0) const SizedBox(width: 3),
          _KeptDie(
            die: dice[i],
            size: size,
            bad: badIds.contains(dice[i].id),
            canReturn: canReturn && !dice[i].locked,
            onReturn: onReturn,
            reduceMotion: reduceMotion,
          ),
        ],
      ],
    );
  }
}

class _KeptDie extends StatelessWidget {
  const _KeptDie({
    required this.die,
    required this.size,
    required this.bad,
    required this.canReturn,
    required this.onReturn,
    required this.reduceMotion,
  });

  final TableDie die;
  final double size;
  final bool bad;
  final bool canReturn;
  final void Function(int id) onReturn;
  final bool reduceMotion;

  @override
  Widget build(BuildContext context) {
    final face = die.face ?? 1;
    final tap = size < 44 ? 44.0 : size;
    Widget child = SizedBox(
      width: tap,
      height: tap,
      child: Stack(
        clipBehavior: Clip.none,
        alignment: Alignment.center,
        children: [
          Align(
            alignment: Alignment.bottomCenter,
            child: Transform.translate(
              offset: Offset(0, size * 0.10),
              child: DieContactShadow(size: size, lift: 0),
            ),
          ),
          DieSprite(
            asset: DiceSprites.kept(face),
            size: size,
            held: false,
            bad: bad,
            angle: 0.04 * ((die.id % 5) - 2),
          ),
        ],
      ),
    );
    if (!reduceMotion) {
      child = TweenAnimationBuilder<double>(
        key: ValueKey('kept-fly-${die.id}-${die.locked}'),
        tween: Tween(begin: 0, end: 1),
        duration: const Duration(milliseconds: 280),
        curve: Curves.easeOutCubic,
        builder: (context, t, c) {
          return Opacity(
            opacity: t.clamp(0.0, 1.0),
            child: Transform.translate(
              offset: Offset(0, (1 - t) * -26),
              child: Transform.scale(scale: 0.86 + 0.14 * t, child: c),
            ),
          );
        },
        child: child,
      );
    }
    return GestureDetector(
      key: Key('kept-die-${die.id}'),
      onTap: canReturn ? () => onReturn(die.id) : null,
      behavior: HitTestBehavior.opaque,
      child: child,
    );
  }
}
