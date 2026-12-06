import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:lamp_table/engine/ai.dart';
import 'package:lamp_table/engine/dice_rng.dart';
import 'package:lamp_table/engine/house_rules.dart';
import 'package:lamp_table/engine/match.dart';
import 'package:lamp_table/engine/scoring.dart';

FarkleMatch _selecting({
  required List<(int face, bool locked, bool selected)> dice,
  int turnScore = 0,
  HouseRules? rules,
}) {
  final pad = rules ?? HouseRules.ourHouse;
  final m = FarkleMatch(
    rules: pad,
    players: [
      FarklePlayer(id: 'p0', name: 'You', isAi: false, onBoard: true),
      FarklePlayer(id: 'p1', name: 'Lamp', isAi: true, onBoard: true),
    ],
    scoring: FarkleScoring(pad),
    phase: TurnPhase.selecting,
    turnScore: turnScore,
    rulesLocked: true,
  );
  for (var i = 0; i < dice.length; i++) {
    m.dice[i].face = dice[i].$1;
    m.dice[i].locked = dice[i].$2;
    m.dice[i].selected = dice[i].$3;
  }
  return m;
}

void main() {
  test('old house-rules JSON without aiTemper sits on Steady', () {
    final json = Map<String, Object?>.from(HouseRules.official.toJson())
      ..remove('aiTemper');
    final rules = HouseRules.fromJson(json.cast<String, dynamic>());
    expect(rules.aiTemper, AiTemper.steady);
    expect(rules.sameScoring(HouseRules.official), isTrue);
  });

  test('old house-rules JSON without runLayout sits on Official picture', () {
    final json = Map<String, Object?>.from(HouseRules.official.toJson())
      ..remove('runLayout')
      ..remove('runLayoutCodes');
    final rules = HouseRules.fromJson(json.cast<String, dynamic>());
    expect(rules.runLayout, isEmpty);
    expect(rules.runLayoutCodes, isEmpty);
    expect(classifyRunPreset(rules, null), RulesPreset.official);
  });

  test('old house-rules JSON without aiSeats stays You + Lamp / all-human', () {
    final solo = Map<String, Object?>.from(HouseRules.official.toJson())
      ..remove('aiSeats');
    expect(
      HouseRules.fromJson(solo.cast<String, dynamic>()).resolvedAiSeats,
      [1],
    );
    final pass = HouseRules.official.copyWith(
      mode: PlayMode.passAndPlay,
      humanCount: 4,
    );
    final passJson = Map<String, Object?>.from(pass.toJson())..remove('aiSeats');
    final restored = HouseRules.fromJson(passJson.cast<String, dynamic>());
    expect(restored.resolvedAiSeats, isEmpty);
    expect(restored.lampCount, 0);
  });

  test('Official / Kids presets keep Lamp mood', () {
    final sharp = HouseRules.official.copyWith(aiTemper: AiTemper.sharp);
    expect(sharp.withScoringFrom(HouseRules.kids).aiTemper, AiTemper.sharp);
    expect(sharp.withScoringFrom(HouseRules.official).aiTemper, AiTemper.sharp);
    expect(sharp.sameScoring(HouseRules.official), isTrue);
  });

  test('Cozy banks a modest 250 on two leftover; Sharp keeps rolling', () {
    final m = _selecting(
      turnScore: 150,
      dice: const [
        (1, true, false),
        (5, true, false),
        (5, true, false),
        (1, false, true),
        (2, false, false),
        (3, false, false),
      ],
    );
    expect(m.pendingTurnTotal, 250);
    expect(m.remainingAfterHold, 2);
    expect(m.canBank, isTrue);

    expect(const FarkleAi(temper: AiTemper.cozy).shouldBank(m), isTrue);
    expect(const FarkleAi(temper: AiTemper.steady).shouldBank(m), isFalse);
    expect(const FarkleAi(temper: AiTemper.sharp).shouldBank(m), isFalse);
  });

  test('Steady banks 400 on two leftover; Sharp still presses', () {
    final m = _selecting(
      turnScore: 300,
      dice: const [
        (1, true, false),
        (5, true, false),
        (5, true, false),
        (1, false, true),
        (2, false, false),
        (3, false, false),
      ],
    );
    expect(m.pendingTurnTotal, 400);
    expect(m.remainingAfterHold, 2);

    expect(const FarkleAi(temper: AiTemper.cozy).shouldBank(m), isTrue);
    expect(const FarkleAi(temper: AiTemper.steady).shouldBank(m), isTrue);
    expect(const FarkleAi(temper: AiTemper.sharp).shouldBank(m), isFalse);
  });

  test('Sharp keeps a hot five; Cozy holds the scorers', () {
    final m = _selecting(
      dice: const [
        (1, false, false),
        (5, false, false),
        (5, false, false),
        (2, false, false),
        (3, false, false),
        (4, false, false),
      ],
    );
    final cozy = const FarkleAi(temper: AiTemper.cozy).chooseHold(m);
    final sharp = const FarkleAi(temper: AiTemper.sharp).chooseHold(m);
    expect(cozy.length, greaterThanOrEqualTo(2));
    expect(sharp.length, 1);
    expect(m.liveDice[sharp.single].face, 1);
  });

  test('Cozy and Sharp still finish Official You vs Lamp', () {
    for (final temper in [AiTemper.cozy, AiTemper.sharp]) {
      final ai = FarkleAi(temper: temper);
      for (var seed = 1; seed <= 4; seed++) {
        final m = FarkleMatch.newGame(
          HouseRules.official.copyWith(aiTemper: temper),
          rng: RandomDiceRng(Random(seed + temper.index * 10)),
        );
        final steps = ai.driveToEnd(m);
        expect(m.isOver, isTrue, reason: '$temper seed $seed after $steps');
        expect(m.canRoll, isFalse);
      }
    }
  });
}
