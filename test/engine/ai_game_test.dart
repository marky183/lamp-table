import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:lamp_table/engine/ai.dart';
import 'package:lamp_table/engine/dice_rng.dart';
import 'package:lamp_table/engine/house_rules.dart';
import 'package:lamp_table/engine/match.dart';

void main() {
  const ai = FarkleAi();

  test('Official You vs Lamp finishes without hanging', () {
    for (var seed = 1; seed <= 12; seed++) {
      final m = FarkleMatch.newGame(
        HouseRules.official,
        rng: RandomDiceRng(Random(seed)),
      );
      final steps = ai.driveToEnd(m);
      expect(m.isOver, isTrue, reason: 'seed $seed after $steps steps');
      expect(m.phase, TurnPhase.gameOver);
      expect(m.winnerId, isNotNull);
      expect(
        m.players.any((p) => p.score >= HouseRules.official.playTo),
        isTrue,
      );
      expect(m.canRoll, isFalse);
    }
  });

  test('Official pass-and-play finishes and uses a full handoff beat', () {
    var sawHandoff = false;
    for (var seed = 2; seed <= 7; seed++) {
      final rules = HouseRules.official.copyWith(
        mode: PlayMode.passAndPlay,
        humanCount: 2,
      );
      final m = FarkleMatch.newGame(rules, rng: RandomDiceRng(Random(seed)));
      var n = 0;
      while (!m.isOver && n < 20000) {
        n++;
        if (m.phase == TurnPhase.handingOff) sawHandoff = true;
        final act = ai.step(m);
        if (act == AiAct.none) {
          fail('seed $seed stuck in ${m.phase} after $n steps');
        }
      }
      expect(m.isOver, isTrue, reason: 'seed $seed');
      expect(m.players.any((p) => p.score >= 10000), isTrue);
    }
    expect(sawHandoff, isTrue);
  });

  test('Lamp finishSeat never leaves the AI sitting on a live ROLL', () {
    final m = FarkleMatch.newGame(
      HouseRules.official,
      rng: RandomDiceRng(Random(19)),
    );
    m.currentPlayer = 1;
    expect(m.actor.isAi, isTrue);
    ai.finishSeat(m);
    expect(m.actor.isAi && !m.isOver && m.canRoll, isFalse);
    expect(m.isOver || !m.actor.isAi || m.phase == TurnPhase.farkled, isTrue);
  });

  test('Kids You vs Lamp finishes without hanging', () {
    for (var seed = 3; seed <= 8; seed++) {
      final m = FarkleMatch.newGame(
        HouseRules.kids,
        rng: RandomDiceRng(Random(seed)),
      );
      final steps = ai.driveToEnd(m);
      expect(m.isOver, isTrue, reason: 'kids seed $seed after $steps');
      expect(m.players.any((p) => p.score >= 5000), isTrue);
      expect(m.canRoll, isFalse);
    }
  });

  test('hot-dice-off and minus-500 house games still close', () {
    final rules = HouseRules.official.copyWith(
      hotDiceEnabled: false,
      farklePenalty: FarklePenalty.minus500,
    );
    for (var seed = 4; seed <= 7; seed++) {
      final m = FarkleMatch.newGame(rules, rng: RandomDiceRng(Random(seed)));
      ai.driveToEnd(m);
      expect(m.isOver, isTrue, reason: 'seed $seed');
      expect(m.liveTossIsDead, isFalse);
    }
  });

  test('driveToEnd never sits on a dead leftover toss', () {
    for (var seed = 11; seed <= 16; seed++) {
      final m = FarkleMatch.newGame(
        HouseRules.official,
        rng: RandomDiceRng(Random(seed)),
      );
      var n = 0;
      while (!m.isOver && n < 20000) {
        n++;
        expect(
          m.liveTossIsDead,
          isFalse,
          reason: 'seed $seed step $n ${m.phase}',
        );
        expect(
          m.phase != TurnPhase.farkled || !m.canRoll,
          isTrue,
          reason: 'seed $seed farkle still had ROLL',
        );
        final act = ai.step(m);
        if (act == AiAct.none) {
          fail('seed $seed stuck in ${m.phase} after $n steps');
        }
      }
      expect(m.isOver, isTrue, reason: 'seed $seed');
    }
  });
}
