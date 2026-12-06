import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:lamp_table/engine/card_rng.dart';
import 'package:lamp_table/engine/house_rules.dart';
import 'package:lamp_table/engine/run_ai.dart';
import 'package:lamp_table/engine/run_board.dart';
import 'package:lamp_table/engine/run_card.dart';
import 'package:lamp_table/engine/run_match.dart';
import 'package:lamp_table/engine/run_rules.dart';

void main() {
  const ai = RunAi();

  test('places a natural card on a matching open square', () {
    final card = OfficialBoard.at(1, 1).card!;
    final match = _two(
      hand: [card],
      deck: [const RunCard(RunSuit.diamonds, RunRank.three)],
    );
    expect(ai.step(match), RunAiAct.placed);
    expect(match.chipAt(const BoardCoord(1, 1)), 0);
    expect(match.actor.id, 'p1');
  });

  test('completes a run rather than a lonely dump', () {
    final occ = List<int?>.filled(100, null);
    occ[const BoardCoord(5, 1).index] = 0;
    occ[const BoardCoord(5, 2).index] = 0;
    occ[const BoardCoord(5, 3).index] = 0;
    occ[const BoardCoord(5, 4).index] = 0;
    final close = OfficialBoard.at(5, 5).card!;
    final lonely = OfficialBoard.at(2, 2).card!;
    final match = _two(
      hand: [lonely, close],
      occupancy: occ,
      deck: [const RunCard(RunSuit.diamonds, RunRank.three)],
    );
    expect(ai.step(match), RunAiAct.placed);
    expect(match.chipAt(const BoardCoord(5, 5)), 0);
    expect(match.runsForTeam(0), 1);
  });

  test('blocks an opponent four with a two-eyed jack', () {
    final occ = List<int?>.filled(100, null);
    occ[const BoardCoord(5, 1).index] = 1;
    occ[const BoardCoord(5, 2).index] = 1;
    occ[const BoardCoord(5, 3).index] = 1;
    occ[const BoardCoord(5, 4).index] = 1;
    final jack = const RunCard(RunSuit.clubs, RunRank.jack);
    final match = _two(
      hand: [jack],
      occupancy: occ,
      deck: [const RunCard(RunSuit.diamonds, RunRank.three)],
    );
    expect(ai.step(match), RunAiAct.placed);
    expect(
      match.chipAt(const BoardCoord(5, 0)) == 0 ||
          match.chipAt(const BoardCoord(5, 5)) == 0,
      isTrue,
    );
  });

  test('one-eyed jack lifts an unlocked threat, not a locked chip', () {
    final occ = List<int?>.filled(100, null);
    final locked = List<bool>.filled(100, false);
    occ[const BoardCoord(1, 1).index] = 1;
    locked[const BoardCoord(1, 1).index] = true;
    occ[const BoardCoord(5, 1).index] = 1;
    occ[const BoardCoord(5, 2).index] = 1;
    occ[const BoardCoord(5, 3).index] = 1;
    occ[const BoardCoord(5, 4).index] = 1;
    final match = _two(
      hand: [const RunCard(RunSuit.spades, RunRank.jack)],
      occupancy: occ,
      locked: locked,
      deck: [const RunCard(RunSuit.diamonds, RunRank.three)],
    );
    expect(ai.step(match), RunAiAct.removed);
    expect(
      [1, 2, 3, 4].any((c) => match.chipAt(BoardCoord(5, c)) == null),
      isTrue,
    );
    expect(match.chipAt(const BoardCoord(1, 1)), 1);
  });

  test('exchanges a dead card before playing', () {
    final occ = List<int?>.filled(100, null);
    for (final at in OfficialBoard.squaresFor(
      const RunCard(RunSuit.clubs, RunRank.two),
    )) {
      occ[at.index] = 1;
    }
    final match = _two(
      hand: [
        const RunCard(RunSuit.clubs, RunRank.two),
        const RunCard(RunSuit.clubs, RunRank.jack),
      ],
      occupancy: occ,
      deck: [const RunCard(RunSuit.diamonds, RunRank.ace)],
    );
    expect(match.isDead(const RunCard(RunSuit.clubs, RunRank.two)), isTrue);
    expect(ai.step(match), RunAiAct.exchanged);
    expect(
      match.actor.hand.contains(const RunCard(RunSuit.clubs, RunRank.two)),
      isFalse,
    );
    expect(ai.step(match), RunAiAct.placed);
  });

  test('teammates share a color — a partner chip counts toward the run', () {
    final occ = List<int?>.filled(100, null);
    occ[const BoardCoord(5, 1).index] = 0;
    occ[const BoardCoord(5, 2).index] = 0;
    occ[const BoardCoord(5, 3).index] = 0;
    occ[const BoardCoord(5, 4).index] = 0;
    final card = OfficialBoard.at(5, 5).card!;
    final match = RunMatch.scripted(
      rules: RunRules.official4,
      players: [
        RunPlayer(id: 'p0', name: 'You', teamId: 0, isAi: true, hand: [card]),
        RunPlayer(id: 'p1', name: 'Lamp', teamId: 1, isAi: true),
        RunPlayer(id: 'p2', name: 'Sam', teamId: 0, isAi: true),
        RunPlayer(id: 'p3', name: 'Alex', teamId: 1, isAi: true),
      ],
      occupancy: occ,
      deck: [const RunCard(RunSuit.diamonds, RunRank.three)],
    );
    expect(ai.step(match), RunAiAct.placed);
    expect(match.chipAt(const BoardCoord(5, 5)), 0);
    expect(match.runsForTeam(0), 1);
  });

  test('You vs Lamp 1v1 finishes without hanging', () {
    for (var seed = 1; seed <= 4; seed++) {
      final match = RunMatch.newGame(
        RunRules.official2,
        rng: RandomCardRng(Random(seed)),
        aiSeats: const [0, 1],
      );
      final steps = ai.driveToEnd(match);
      expect(match.isOver, isTrue, reason: 'seed $seed after $steps');
      expect(match.winnerTeam, isNotNull);
      expect(match.phase, RunPhase.gameOver);
    }
  });

  test('2v2 with Lamp on three chairs finishes without hanging', () {
    for (var seed = 3; seed <= 5; seed++) {
      final match = RunMatch.newGame(
        RunRules.official4,
        rng: RandomCardRng(Random(seed)),
        aiSeats: const [0, 1, 2, 3],
      );
      final steps = const RunAi(temper: AiTemper.sharp).driveToEnd(match);
      expect(match.isOver, isTrue, reason: '2v2 seed $seed after $steps');
      expect(match.winnerTeam, anyOf(0, 1));
    }
  });

  test('Cozy / Steady / Sharp each close a two-chair table', () {
    for (final temper in AiTemper.values) {
      final match = RunMatch.newGame(
        RunRules.official2,
        rng: RandomCardRng(Random(11 + temper.index)),
        aiSeats: const [0, 1],
      );
      RunAi(temper: temper).driveToEnd(match);
      expect(match.isOver, isTrue, reason: temper.name);
    }
  });
}

RunMatch _two({
  required List<RunCard> hand,
  List<int?>? occupancy,
  List<bool>? locked,
  List<RunCard>? deck,
}) {
  return RunMatch.scripted(
    rules: RunRules.official2,
    players: [
      RunPlayer(
        id: 'p0',
        name: 'You',
        teamId: 0,
        isAi: true,
        hand: List.of(hand),
      ),
      RunPlayer(id: 'p1', name: 'Lamp', teamId: 1, isAi: true),
    ],
    occupancy: occupancy,
    locked: locked,
    deck: deck ?? [const RunCard(RunSuit.diamonds, RunRank.three)],
  );
}
